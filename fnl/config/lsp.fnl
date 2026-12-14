;; Start servers and connect hover, completion and reference highlights.
(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)
(local references (require :config.document_highlight))

(local languages
  {:gopls (require :config.languages.go)
   :ts_ls (require :config.languages.typescript)
   :pyright (require :config.languages.python)
   :jdtls (require :config.languages.java)
   :fennel_ls (require :config.languages.fennel)
   :lua_ls (require :config.languages.lua)})

(local servers (collect [name language (pairs languages)] (values name language.server)))
(local names (icollect [name (vim.spairs languages)] name))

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
  (each [_ name (ipairs names)]
    (local language (. languages name))
    (vim.lsp.config name language.server)
    (when language.setup (language.setup name)))
  (vim.lsp.enable names)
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
        (references.attach ev.buf)))))

{: servers : setup : hover :dismiss_float dismiss-float
 ;; Keep the original Lua entry points for callers outside the language modules.
 :go_format languages.gopls.format :open_jdt_class languages.jdtls.open_jdt_class
 :venv_python languages.pyright.venv_python :use_project_venv languages.pyright.use_project_venv}
