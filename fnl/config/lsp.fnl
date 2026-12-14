(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)
(local references (require :config.document_highlight))

(local servers
  {:gopls {:cmd [:gopls]
           :filetypes [:go :gomod :gowork :gotmpl]
           :root_markers ["go.work" "go.mod" ".git"]}
   :ts_ls {:cmd [:typescript-language-server "--stdio"]
           :filetypes [:javascript :javascriptreact :typescript :typescriptreact]
           :root_markers ["tsconfig.json" "jsconfig.json" "package.json" ".git"]}
   :pyright {:cmd [:pyright-langserver "--stdio"]
             :filetypes [:python]
             :root_markers ["pyproject.toml" "pyrightconfig.json" "setup.py" "requirements.txt" ".git"]}
   :jdtls {:cmd [:jdtls]
           :filetypes [:java]
           :root_markers ["settings.gradle" "settings.gradle.kts" "build.gradle" "build.gradle.kts"
                          "pom.xml" "mvnw" "gradlew" ".git"]
           ;; Advertise the jdt:// reader so definitions inside jars are reachable.
           :init_options {:extendedClientCapabilities {:classFileContentsSupport true}}}
   :fennel_ls {:cmd [:fennel-ls]
               :filetypes [:fennel]
               :root_markers ["flsproject.fnl" ".git"]}
   :lua_ls {:cmd [:lua-language-server]
            :filetypes [:lua]
            :root_markers [".luarc.json" ".luarc.jsonc" ".git"]
            :settings {:Lua {:runtime {:version :LuaJIT}
                             :workspace {:checkThirdParty false
                                         :library [vim.env.VIMRUNTIME "${3rd}/luv/library"]}
                             :diagnostics {:globals [:MiniTest]}}}}})

(fn venv-python [root]
  "Find the project's executable .venv interpreter, if present."
  (when root
    (local python (vim.fs.joinpath root ".venv" :bin :python))
    (when (= 1 (vim.fn.executable python)) python)))

(fn use-project-venv [client]
  "Send Pyright the project interpreter while preserving its existing analysis settings."
  (local python (venv-python client.root_dir))
  (when python
    (set client.settings
         (vim.tbl_deep_extend :force client.settings {:python {:pythonPath python}}))
    (client:notify :workspace/didChangeConfiguration {:settings client.settings}))
  nil)

(fn go-format [buf]
  "Delegate formatting to the Go module for callers outside the filetype plugin."
  ((. (require :config.languages.go) :format) (or buf (api.nvim_get_current_buf))))

(fn class-contents [client uri buf]
  "Ask the Java server for source or decompiled text using its class-file extension."
  (local reply (client:request_sync :java/classFileContents {: uri} 5000 buf))
  (or (and reply reply.result) ""))

(fn open-jdt-class [buf uri]
  "Fill a read-only jdt:// buffer and attach the server for further navigation."
  (local client (. (vim.lsp.get_clients {:name :jdtls}) 1))
  (when client
    (local lines (vim.split (class-contents client uri buf) "\n" {:plain true}))
    (local opts (. vim.bo buf))
    (set opts.modifiable true)
    (api.nvim_buf_set_lines buf 0 -1 false lines)
    (set opts.filetype :java)
    (set opts.modifiable false)
    (set opts.modified false)
    (vim.lsp.buf_attach_client buf client.id)))

(fn dismiss-float [buf]
  "Close the source buffer's documentation preview and report whether it was open."
  (local win (. vim.b (or buf (api.nvim_get_current_buf)) :lsp_floating_preview))
  (if (and win (api.nvim_win_is_valid win))
      (do (api.nvim_win_close win true) true)
      false))

(fn arm-dismiss [buf]
  "Temporarily bind Escape in the source buffer until dismissal, movement or departure."
  (local group (.. "config.lsp.hover." buf))
  (fn clear [owner]
    "Retire all hover hooks together and leave a replacement mapping untouched."
    (api.nvim_del_augroup_by_name group)
    (when (= owner (. (vim.fn.maparg "<Esc>" :n false true) :callback))
      (vim.keymap.del :n "<Esc>" {:buffer buf})))
  (fn dismiss []
    "Close the float or pass Escape through if the server provided no preview."
    (clear dismiss)
    (when (not (dismiss-float buf))
      (api.nvim_feedkeys (vim.keycode "<Esc>") :n false)))
  (vim.keymap.set :n "<Esc>" dismiss {:buffer buf :nowait true :desc "Dismiss hover docs"})
  (augroup group
    (autocmd [:CursorMoved :CursorMovedI :BufLeave :BufWipeout] {: buf} [] (clear dismiss))))

(fn hover []
  "Show documentation and let Escape dismiss it without first focusing the float."
  (local buf (api.nvim_get_current_buf))
  (vim.lsp.buf.hover)
  ;; A second request can focus the float, which has its own Escape mapping.
  (when (= buf (api.nvim_get_current_buf)) (arm-dismiss buf)))

(fn setup []
  "Enable servers from PATH and install the editor's LSP integration hooks."
  (each [name config (pairs servers)] (vim.lsp.config name config))
  ;; The client copies settings before before_init, so update the live client on init.
  (vim.lsp.config :pyright {:on_init use-project-venv})
  (vim.lsp.enable (vim.tbl_keys servers))
  (augroup :config.lsp
    (autocmd :WinEnter {} []
      (when (not= vim.w.lsp_floating_bufnr nil)
        (vim.keymap.set :n "<Esc>" "<Cmd>bdelete<CR>"
                        {:buffer 0 :nowait true :silent true :desc "Close docs"})))
    (autocmd :LspAttach {} [ev]
      (local client (assert (vim.lsp.get_client_by_id ev.data.client_id)))
      (when (client:supports_method :textDocument/completion)
        (vim.lsp.completion.enable true client.id ev.buf))
      (when (client:supports_method :textDocument/documentHighlight ev.buf)
        (references.attach ev.buf)))
    (autocmd :BufReadCmd {:pattern "jdt://*"} [ev]
      (open-jdt-class ev.buf ev.match))))

{: servers : setup : hover :dismiss_float dismiss-float :go_format go-format
 :venv_python venv-python :use_project_venv use-project-venv :open_jdt_class open-jdt-class}
