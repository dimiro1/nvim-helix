;; Start servers and connect hover, completion and reference highlights.
(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)
(local servers {})
(local disabled {:completion false :document_highlight false})
(var settings {:languages [] :completion true :document_highlight true :hover true})
(var active nil)

(fn select-languages [languages]
  "Resolve the full selection before changing any running servers."
  (assert (vim.islist languages) "Expected a list of LSP languages")
  (local selected {})
  (each [_ key (ipairs languages)]
    (local language (require (.. "config.languages." key)))
    (local name (assert language.name (.. "Missing server name for " key)))
    (assert language.server (.. "Missing server config for " key))
    (assert (not (. selected name)) (.. "Duplicate LSP server " name))
    (tset selected name language))
  selected)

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
  (when (and settings.hover (= buf (api.nvim_get_current_buf)))
    (arm-dismiss buf)))

(fn configure-buffer [client buf previous]
  "Apply only the integrations that changed, starting from none on LspAttach."
  (when (and (not= settings.completion previous.completion)
             (client:supports_method :textDocument/completion buf))
    (vim.lsp.completion.enable settings.completion client.id buf))
  (when (and (not= settings.document_highlight previous.document_highlight)
             (client:supports_method :textDocument/documentHighlight buf))
    (local references (require :config.document_highlight))
    (if settings.document_highlight (references.attach buf) (references.detach buf))))

(fn setup-hooks [previous]
  "Replace shared hooks and apply changed preferences to attached clients."
  (augroup :config.lsp
    (autocmd :WinEnter {:when settings.hover} []
      (when (not= vim.w.lsp_floating_bufnr nil)
        (vim.keymap.set :n "<Esc>" "<Cmd>bdelete<CR>"
                        {:buffer 0 :nowait true :silent true :desc "Close docs"})))
    (autocmd :LspAttach {:when (or settings.completion settings.document_highlight)} [ev]
      (local client (assert (vim.lsp.get_client_by_id ev.data.client_id)))
      (configure-buffer client ev.buf disabled)))
  (each [_ client (ipairs (vim.lsp.get_clients))]
    (each [buf (pairs client.attached_buffers)]
      (configure-buffer client buf previous))))

(fn legacy-helper [_ key]
  "Resolve old Lua helper names from selected languages without importing another module."
  (accumulate [found nil _ language (pairs (or active {}))]
    (or found (and language.legacy (. language.legacy key)))))

(fn setup [opts]
  "Register the requested languages and retain omitted choices on reload."
  (local options (vim.tbl_extend :force settings (or opts {})))
  (local selected (select-languages options.languages))
  (local previous (if active settings disabled))
  (each [name language (pairs (or active {}))]
    (when (not (. selected name))
      (vim.lsp.enable name false)
      (when language.teardown (language.teardown))
      (tset servers name nil)))
  (set settings options)
  (set active selected)
  (setup-hooks previous)
  (local names [])
  (each [name language (vim.spairs selected)]
    (table.insert names name)
    (tset servers name language.server)
    (vim.lsp.config name language.server)
    (when language.setup (language.setup)))
  (when (next names) (vim.lsp.enable names)))

(setmetatable {: servers : setup : hover :dismiss_float dismiss-float}
              {:__index legacy-helper})
