;; Check directory navigation, ignored files and preview cleanup.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))
(local explorer (require :config.explorer))

(fn tree [dirs files ignore]
  "Create a temporary directory tree, optionally with a local Git ignore rule."
  (local root (vim.fn.tempname))
  (vim.fn.mkdir root :p)
  (each [_ dir (ipairs dirs)] (vim.fn.mkdir (vim.fs.joinpath root dir) :p))
  (each [_ file (ipairs files)] (vim.fn.writefile [] (vim.fs.joinpath root file)))
  (when ignore
    (vim.fn.writefile [ignore] (.. root "/.gitignore"))
    (eq (. (: (vim.system [:git "-C" root :init "-q"]) :wait) :code) 0))
  (assert (vim.uv.fs_realpath root)))

(fn current-path []
  "Read the literal file or directory path shown in the child."
  (vim.fs.normalize (child.api.nvim_buf_get_name 0) {:plain true}))

(tset T "the explorer is wired"
  (fn []
    (each [_ name (ipairs [:dir_entries :explorer :directories :explorer_buffer_dir :browse_workspace])]
      (eq (type (. explorer name)) :function name))))

(tset T "Space E opens the project root in the built-in directory browser"
  (fn []
    (local base (tree [:elsewhere "project #1 | notes/src"] []))
    (local root (.. base "/project #1 | notes"))
    (local file (.. root "/src/main.txt"))
    (local cwd (.. base "/elsewhere"))
    (eq (. (: (vim.system [:git "-C" root :init "-q"]) :wait) :code) 0)
    (child.fn.writefile [:file] file)
    (child.fn.chdir cwd)
    (child.cmd (.. "edit " (child.fn.fnameescape file)))
    (child.type_keys "<Space>E")
    (eq child.bo.filetype :directory)
    (eq child.bo.modifiable false)
    (eq (current-path) root)
    (eq (child.fn.getcwd) root)
    (eq (child.fn.getcwd 0) cwd)
    (assert (> (child.fn.search "^src/$" :cw) 0))
    (child.type_keys "<CR>")
    (eq (current-path) (.. root "/src"))
    (eq (child.api.nvim_buf_get_lines 0 0 -1 false) ["main.txt"])
    (child.type_keys "-")
    (eq (current-path) root)
    (eq (child.api.nvim_get_current_line) "src/")
    (child.type_keys "<C-^>")
    (eq (child.api.nvim_buf_get_name 0) file)))

(tset T "dir_entries lists parent, then dirs, then files, sorted"
  (fn []
    (local root (tree [:zeta :alpha] ["b.txt" "a.txt"]))
    (eq (explorer.dir_entries root) ["../" "alpha/" "zeta/" "a.txt" "b.txt"])))

(tset T "dir_entries of an empty directory offers only the parent"
  (fn []
    (eq (explorer.dir_entries (tree [] [])) ["../"])))

(tset T "dir_entries hides .git and gitignored entries"
  (fn []
    (local root (tree [:node_modules :src] [] :node_modules))
    (eq (explorer.dir_entries root) ["../" "src/" ".gitignore"])))

(tset T "directory_entries finds directories recursively, minus .git and ignored"
  (fn []
    (local root (tree [:a "b/c" :vendor] ["z.txt" "a/x.txt" "b/c/y.txt" "vendor/v.txt"] :vendor))
    (eq (: (explorer.directory_entries root) :wait 5000) ["." :a "b/c"])))

(fn defer-scan []
  "Delay each scan by one event loop turn and count menus opened in the child."
  (local browser (require :config.explorer))
  (set vim.g.menus 0)
  (set vim.ui.select (fn [] (set vim.g.menus (+ vim.g.menus 1))))
  (set browser.directory_entries
    (fn [] (vim.async.run (fn [] (vim.async.await vim.schedule) [:src])))))

(tset T "a new directory scan supersedes the pending picker"
  (fn []
    (child.lua_func defer-scan)
    (child.lua_func
      (fn []
        (local browser (require :config.explorer))
        (local first (browser.directories))
        (local second (browser.directories))
        (assert (= vim.g.menus 0))
        (local (ok err) (first:pwait 5000))
        (assert (and (not ok) (= err :closed)))
        (second:wait 5000)
        nil))
    (eq child.g.menus 1)))

(tset T "a scan from another project cannot open a picker"
  (fn []
    (child.lua_func defer-scan)
    (child.lua_func
      (fn []
        (local project (require :config.project))
        (var root :original)
        (set project.root (fn [] root))
        (local task ((. (require :config.explorer) :directories)))
        (set root :elsewhere)
        (task:wait 5000)
        nil))
    (eq child.g.menus 0)))

(tset T "a scan from another window cannot take focus even in the same project"
  (fn []
    (child.lua_func defer-scan)
    (child.lua_func
      (fn []
        (local browser (require :config.explorer))
        (local task (browser.directories))
        (vim.cmd.vsplit)
        (local win (vim.api.nvim_get_current_win))
        (task:wait 5000)
        (assert (and (= vim.g.menus 0) (= win (vim.api.nvim_get_current_win))))
        (: (browser.directories) :wait 5000)
        nil))
    (eq child.g.menus 1)))

(tset T "a failed scan reports its error and an empty retry stays quiet"
  (fn []
    (fn retry []
      "Fail once, then return an empty result without offering a choice."
      (local browser (require :config.explorer))
      (local logs [])
      (var attempt 0)
      (set vim.notify (fn [msg level] (table.insert logs [msg level])))
      (set vim.ui.select #(error "unexpected picker"))
      (set browser.directory_entries
        (fn []
          (set attempt (+ attempt 1))
          (vim.async.run (fn [] (when (= attempt 1) (error "scan failed" 0)) []))))
      (assert (not (: (browser.directories) :pwait 5000)))
      (: (browser.directories) :wait 5000)
      logs)
    (eq (child.lua_func retry) [["scan failed" vim.log.levels.ERROR]])))

(tset T "Space e opens the selected directory and previews and opens a literal path"
  (fn []
    (local root (tree [:nested] []))
    (local file (.. root "/nested/note #2 | draft.txt"))
    (child.fn.writefile ["directory fixture"] file)
    (child.fn.chdir root)
    (child.lua_func
      (fn []
        (local choices [])
        (set vim.ui.select
          (fn [items opts choose]
            (local item (. items (length items)))
            (table.insert choices [opts.kind item])
            (local buf (and opts.preview_item (. (opts.preview_item item) :buf)))
            (when buf (set vim.g.preview (vim.api.nvim_buf_get_lines buf 0 -1 false)))
            (choose item)
            (when buf
              (set vim.g.disposed (not (vim.api.nvim_buf_is_valid buf)))
              (set vim.g.choices choices))))))
    (child.type_keys "<Space>e")
    (eq (vim.wait 5000 #(= :table (type child.g.choices)) 10) true)
    (eq child.g.choices [[:directories :nested] [:explorer "note #2 | draft.txt"]])
    (eq child.g.preview ["directory fixture"])
    (eq child.g.disposed true)
    (eq (current-path) file)))

(fn preview-buffer [line]
  "Wait for a loaded scratch buffer with the given first line and return its handle."
  (var found nil)
  (assert (vim.wait 5000
            (fn []
              (set found
                (: (vim.iter (vim.api.nvim_list_bufs)) :find
                   (fn [buf]
                     (and (vim.api.nvim_buf_is_loaded buf) (= (. vim.bo buf :buftype) :nofile)
                          (= (. (vim.api.nvim_buf_get_lines buf 0 1 false) 1) line)))))
              (not= found nil)) 20))
  found)

(tset T "terminal previews reuse a scratch buffer and release it on cancel"
  (fn []
    (set child.o.columns 120)
    (set child.o.lines 35)
    (local dir (tree [] []))
    (each [_ suffix (ipairs [:first :second])]
      (child.fn.writefile [(.. "preview fixture " suffix)] (.. dir "/target-" suffix ".txt")))
    (child.lua_func
      (fn [path]
        (local fzf (require :fzf-lua))
        (fzf.deregister_ui_select)
        (fzf.register_ui_select {:preview_type :native})
        ((. (require :config.explorer) :explorer) path)) dir)
    (eq (vim.wait 5000 #(= child.bo.filetype :fzf) 20) true)
    (child.type_keys "target")
    (local buf (child.lua_func preview-buffer "preview fixture first"))
    (child.type_keys "<Down>")
    (eq (child.lua_func preview-buffer "preview fixture second") buf)
    (child.type_keys "<C-c>")
    (eq (vim.wait 5000 #(not (child.api.nvim_buf_is_valid buf)) 20) true)))

T
