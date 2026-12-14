;; Check initialization order and startup from outside the config directory.
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local eq test.expect.equality)
(local T (test.new_set {:hooks {:post_case child.stop}}))

(fn trace-startup []
  "Load init.lua with stand-in modules that record the order of require and setup."
  (local loaded [])
  (local configured [])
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
          {:setup #(table.insert configured name)})))
  (table.insert (rawget package :loaders) 1
    (fn [name] (when (name:match "^config%.") feature)))
  (dofile "init.lua")
  {: leaders : loaded : configured})

(tset T "leaders and options precede plugins, then features load and set up one at a time"
  (fn []
    (child.start ["-u" "NONE"])
    (local result (child.lua_func trace-startup))
    (eq result.leaders [" " " "])
    (eq (. result.loaded 1) :config.plugins)
    (eq result.configured result.loaded)))

(tset T "an absolute -u finds the checkout, plugins, parsers and after files from another directory"
  (fn []
    (local cwd (.. (vim.fn.tempname) " other directory"))
    (vim.fn.mkdir cwd :p)
    (local init (vim.fn.fnamemodify "init.lua" ":p"))
    (child.start ["--cmd" (.. "cd " (vim.fn.fnameescape cwd)) "-u" init])
    (eq (child.lua_func #(vim.uv.cwd)) (vim.uv.fs_realpath cwd))
    (eq child.g.colors_name :redshift-midnight)
    (eq (child.fn.exists ":TermBackgroundToggle") 2)
    (eq (child.lua_func #(vim.treesitter.language.add :go)) true)
    (child.cmd "setfiletype go")
    (eq (child.fn.exists ":GoAlternate") 2)
    (eq (child.lua_func #(. (vim.fn.maparg " t" :n false true) :buffer)) 1)))

T
