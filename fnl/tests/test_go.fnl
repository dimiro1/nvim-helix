;; Check Go navigation and save hooks without starting a real language server.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local eq test.expect.equality)

(fn restart []
  "Disable gopls in the child so the formatting test controls the client."
  (child.restart ["-u" "init.lua"])
  (child.lua_func #(vim.lsp.enable :gopls false)))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))

(deftest T "source and test names differ only by a final _test suffix"
  (local alternate (. (require :config.go) :alternate_path))
  (eq (alternate "/a_test/one.go") "/a_test/one_test.go")
  (eq (alternate "/a_test/one_test.go") "/a_test/one.go")
  (eq (alternate "one_test_linux.go") "one_test_linux_test.go")
  (eq (alternate "one.go.bak") nil)
  (eq (alternate "") nil))

(deftest T "Space t and GoAlternate switch between existing files without losing edits"
  (local dir (.. (child.fn.tempname) " go #1"))
  (child.fn.mkdir dir :p)
  (each [_ name (ipairs ["main.go" "main_test.go"])]
    (child.fn.writefile ["package main"] (vim.fs.joinpath dir name)))
  (child.cmd (.. "edit " (child.fn.fnameescape (.. dir "/main.go"))))
  (child.api.nvim_buf_set_lines 0 -1 -1 false ["// unsaved"])
  (child.lua_func
    (fn []
      (local mapping (vim.fn.maparg "<LocalLeader>t" :n false true))
      (assert (and (= mapping.buffer 1) mapping.desc))))
  (child.type_keys " " "t")
  (eq (child.fn.expand "%:t") "main_test.go")
  (child.cmd "GoAlternate")
  (eq (child.fn.expand "%:t") "main.go")
  (eq (child.api.nvim_buf_get_lines 0 1 2 false) ["// unsaved"])
  (eq child.bo.modified true))

(deftest T "a missing counterpart or unnamed buffer never opens an empty file"
  (child.lua_func
    (fn []
      (local warnings [])
      (set vim.notify (fn [msg level]
                        (assert (= level vim.log.levels.WARN))
                        (table.insert warnings msg)))
      (local buf (vim.api.nvim_get_current_buf))
      (set vim.bo.filetype :go)
      (vim.cmd.GoAlternate)
      (assert (and (= (vim.api.nvim_get_current_buf) buf) (= (length warnings) 1)))
      (local name (vim.fn.tempname))
      (vim.api.nvim_buf_set_name buf (.. name ".go"))
      (vim.cmd.GoAlternate)
      (assert (and (= (vim.api.nvim_get_current_buf) buf) (= (length warnings) 2)))
      (assert (string.find (. warnings 2) "_test.go" 1 true))
      (assert (= (vim.fn.bufnr (.. name "_test.go")) -1)))))

(deftest T "filetype changes undo the Go features alongside native settings"
  (local group (.. "config.go.format." (child.api.nvim_get_current_buf)))
  (eq (length (child.api.nvim_get_runtime_file "ftplugin/go.lua" true)) 1)
  (set child.bo.filetype :go)
  (set child.bo.filetype :go)
  (eq child.bo.expandtab false)
  (eq child.bo.tabstop 4)
  (eq (child.fn.shiftwidth) 4)
  (eq (length (child.api.nvim_get_autocmds {: group :event :BufWritePre})) 1)
  (eq child.bo.commentstring "// %s")
  (child.cmd "GoFormatOnSaveToggle")
  (set child.bo.filetype :go)
  (eq (child.fn.exists (.. "#" group)) 0)
  (set child.bo.filetype :text)
  (eq (not= child.bo.commentstring "// %s") true)
  (eq (child.fn.exists ":GoAlternate") 0)
  (eq (child.fn.exists ":GoFormatOnSaveToggle") 0)
  (eq (child.fn.maparg "<LocalLeader>t" :n) "")
  (eq (child.lua_func #(not (. (vim.api.nvim_get_commands {}) :GoAlternate))) true))

(deftest T "changing filetype leaves replacement Go mappings and commands alone"
  (set child.bo.filetype :go)
  (child.cmd "nnoremap <buffer> <LocalLeader>t <Cmd>echo 2<CR>")
  (child.cmd "command! -buffer GoAlternate let b:replaced = v:true")
  (set child.bo.filetype :text)
  (eq (child.fn.maparg "<LocalLeader>t" :n) "<Cmd>echo 2<CR>")
  (child.cmd "GoAlternate")
  (eq child.b.replaced true)
  (eq (child.fn.exists ":GoFormatOnSaveToggle") 0))

(deftest T "a missing local mapping or command does not interrupt filetype cleanup"
  (set child.bo.filetype :go)
  (child.cmd "nunmap <buffer> <LocalLeader>t")
  (child.cmd "delcommand -buffer GoFormatOnSaveToggle")
  (set child.v.errmsg "")
  (set child.bo.filetype :text)
  (eq child.v.errmsg "")
  (eq (child.fn.exists ":GoAlternate") 0)
  (eq (child.fn.maparg "<LocalLeader>t" :n) ""))

(deftest T "unloading and reopening a Go buffer preserves its opt-out and restores one save hook on request"
  (local file (.. (child.fn.tempname) ".go"))
  (child.fn.writefile ["package main"] file)
  (child.cmd (.. "edit " (child.fn.fnameescape file)))
  (local buf (child.api.nvim_get_current_buf))
  (local group (.. "config.go.format." buf))
  (child.cmd "GoFormatOnSaveToggle")
  (child.cmd "enew")
  (child.cmd (.. "bunload " buf))
  (eq (child.api.nvim_buf_is_loaded buf) false)
  (eq (child.fn.exists (.. "#" group)) 0)
  (child.cmd (.. "buffer " buf))
  (eq (child.fn.exists ":GoAlternate") 2)
  (eq (child.fn.exists (.. "#" group)) 0)
  (child.cmd "GoFormatOnSaveToggle")
  (eq (length (child.api.nvim_get_autocmds {: group :event :BufWritePre})) 1))

(fn save-order []
  "Trace import edits and formatting while toggling one of two Go buffers."
  (local api vim.api)
  (local first (api.nvim_get_current_buf))
  (set vim.bo.filetype :go)
  (local other (api.nvim_create_buf true false))
  (api.nvim_set_current_buf other)
  (set vim.bo.filetype :go)
  (local calls [])
  (fn request [_ method params timeout buf]
    "Validate the code action and return a workspace edit."
    (assert (and (= buf other) (= method "textDocument/codeAction") (= timeout 2000)))
    (assert (vim.deep_equal params.context {:only [:source.organizeImports] :diagnostics []}))
    (table.insert calls :imports)
    {:result [{:edit {:changes {}}}]})
  (local client {:offset_encoding "utf-8" :request_sync request})
  (set vim.lsp.util.make_range_params (fn [] {}))
  (set vim.lsp.util.apply_workspace_edit
    (fn [edit encoding]
      (assert (and edit.changes (= encoding "utf-8")))
      (table.insert calls :edit)))
  (local original vim.lsp.get_clients)
  (set vim.lsp.get_clients
    (fn [opts]
      (assert (and (= opts.bufnr other)
                   (or (= opts.name :gopls) (= opts.method "textDocument/formatting"))))
      [client]))
  (set vim.lsp.buf.format
    (fn [opts]
      (assert (and (= opts.bufnr other) (= opts.timeout_ms 2000)))
      (table.insert calls :format)))
  (fn save []
    "Fire the write hook in the second buffer."
    (api.nvim_exec_autocmds :BufWritePre {:buf other}))
  (save)
  (vim.cmd.GoFormatOnSaveToggle)
  (save)
  (assert (vim.deep_equal calls [:imports :edit :format]))
  (assert (= (vim.fn.exists (.. "#config.go.format." first)) 1))
  (vim.cmd.GoFormatOnSaveToggle)
  (save)
  (set vim.lsp.get_clients original)
  (api.nvim_buf_delete first {:force true})
  (assert (= (vim.fn.exists (.. "#config.go.format." first)) 0))
  (assert (= (vim.fn.exists (.. "#config.go.format." other)) 1))
  (assert (= (vim.fn.exists ":GoAlternate") 2))
  calls)

(deftest T "save runs imports before formatting and the toggle affects only its own buffer"
  (eq (child.lua_func save-order) [:imports :edit :format :imports :edit :format]))

(deftest T "the Go ftplugin works without the LSP configuration"
  (child.restart ["-u" "NONE" "-n"])
  (child.lua_func
    (fn []
      (vim.opt.runtimepath:prepend (vim.fn.getcwd))
      (vim.opt.runtimepath:append (vim.fs.joinpath (vim.fn.getcwd) :after))
      (vim.cmd "filetype plugin on")
      (set vim.bo.filetype :go)
      (assert (= 2 (vim.fn.exists ":GoAlternate")))
      (vim.api.nvim_exec_autocmds :BufWritePre {:buffer 0})
      (vim.cmd.GoFormatOnSaveToggle)
      (set vim.bo.filetype :gomod)
      (assert (= 0 (vim.fn.exists ":GoFormatOnSaveToggle")))
      (assert (= 0 (vim.fn.exists ":GoAlternate")))
      (assert (not (or (. package.loaded :config.lsp) (. package.loaded :config.languages.go)))))))

T
