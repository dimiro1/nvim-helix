;; Check initialization order and startup from outside the config directory.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local eq test.expect.equality)
(local T (test.new_set {:hooks {:post_case child.stop}}))

(fn trace-startup []
  "Load init.lua with stand-in modules that record the order of require and setup."
  (local loaded [])
  (local configured [])
  (local themes [])
  (local visits {})
  (var leaders [])
  (fn feature [name]
    "Record leaders at options load and require setup before the next feature."
    (if (= name :config.options)
        (do
          (set leaders [vim.g.mapleader vim.g.maplocalleader])
          {})
        (do
          (assert (= (length leaders) 2) (.. "options must run before " name))
          (assert (= (length loaded) (length configured))
                  (.. "loaded " name " before previous setup"))
          (table.insert loaded name)
          {:setup (fn [opts]
                    (table.insert configured name)
                    (when (?. opts :on_first_visit)
                      (tset visits name opts.on_first_visit)))})))
  (table.insert (rawget package :loaders) 1
    (fn [name]
      (when (and (name:match "^config%.") (not (name:match "^config%.themes%."))) feature)))
  (vim.api.nvim_create_autocmd :ColorScheme
    {:callback (fn [ev] (table.insert themes [ev.match (. configured (length configured))]))})
  (dofile "init.lua")
  (assert (not (. package.loaded :config.pickers)) "Startup loaded the picker registry")
  (local calls [])
  (tset package.loaded :config.pickers
        {:files #(table.insert calls :files) :changed_files #(table.insert calls :changed_files)})
  ((. visits :config.worktrees))
  ((. visits :config.review))
  {: leaders : loaded : configured : themes : calls})

(deftest T "leaders and options precede plugins, then features load and set up one at a time"
  (child.start ["-u" "NONE"])
  (local result (child.lua_func trace-startup))
  (eq result.leaders [" " " "])
  (eq (. result.loaded 1) :config.plugins)
  (eq result.configured result.loaded)
  (eq result.themes [[:redshift-midnight :config.plugins]])
  (eq result.calls [:files :changed_files]))

(deftest T "an absolute -u finds the checkout, plugins, parsers and after files from another directory"
  (local cwd (.. (vim.fn.tempname) " other directory"))
  (vim.fn.mkdir cwd :p)
  (local init (vim.fn.fnamemodify "init.lua" ":p"))
  (child.start ["--cmd" (.. "cd " (vim.fn.fnameescape cwd)) "-u" init])
  (eq (child.lua_func #(vim.uv.cwd)) (vim.uv.fs_realpath cwd))
  (eq child.g.colors_name :redshift-midnight)
  (each [_ name (ipairs [:config.go :config.pickers :config.worktree_picker :config.picker_ui :config.project])]
    (eq (child.lua_func (fn [module] (not (. package.loaded module))) name) true name))
  (eq (child.fn.exists ":TermBackgroundToggle") 2)
  (eq (child.lua_func #(vim.treesitter.language.add :go)) true)
  (child.cmd "setfiletype go")
  (eq (child.lua_func #(not= nil (. package.loaded :config.go))) true)
  (eq (child.fn.exists ":GoAlternate") 2)
  (eq (child.lua_func #(. (vim.fn.maparg " t" :n false true) :buffer)) 1))

T
