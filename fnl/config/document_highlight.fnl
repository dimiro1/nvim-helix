;; Highlight symbol references while an LSP provider is attached.
(import-macros {: augroup : command!} :fnl.config.macros)

(fn group-name [buf]
  "Name the augroup that owns one buffer's reference highlights."
  (.. "config.lsp.highlight." buf))

(fn enabled [buf]
  "Return whether reference highlights are active for this buffer."
  (= true (. vim.b buf :config_document_highlight)))

(fn enable [buf]
  "Highlight references while the cursor rests and clear them on movement."
  (augroup (group-name buf)
    (autocmd [:CursorHold :CursorHoldI] {: buf} []
      (vim.lsp.buf.document_highlight))
    (autocmd [:CursorMoved :CursorMovedI :BufLeave] {: buf} []
      (vim.lsp.buf.clear_references)))
  (tset vim.b buf :config_document_highlight true))

(fn disable [buf choice]
  "Clear highlights and store false for an opt-out or nil for a lost provider."
  (vim.api.nvim_del_augroup_by_name (group-name buf))
  (vim.lsp.util.buf_clear_references buf)
  (tset vim.b buf :config_document_highlight choice))

(fn toggle [buf]
  "Change the current buffer's preference for reference highlighting."
  (if (enabled buf) (disable buf false) (enable buf)))

(fn another-provider? [buf departing]
  "Look for a provider other than the client still listed during LspDetach."
  (accumulate [found false _ client
               (ipairs (vim.lsp.get_clients {:bufnr buf :method :textDocument/documentHighlight}))]
    (or found (not= client.id departing))))

(fn detach [buf]
  "Remove provider hooks and the toggle while preserving a buffer's opt-out."
  (local group (.. "config.lsp.providers." buf))
  (when (= 1 (vim.fn.exists (.. "#" group)))
    (when (enabled buf) (disable buf nil))
    (vim.api.nvim_buf_del_user_command buf :DocumentHighlightToggle)
    (vim.api.nvim_del_augroup_by_name group)))

(fn attach [buf]
  "Keep a local toggle until the last provider leaves and respect a previous opt-out."
  (command! :DocumentHighlightToggle "Toggle LSP reference highlights in this buffer"
            #(toggle buf) {:buffer buf})
  (when (= nil (. vim.b buf :config_document_highlight)) (enable buf))
  (augroup (.. "config.lsp.providers." buf)
    ;; :bdelete can discard buffer variables and commands before BufWipeout.
    (autocmd [:LspDetach :BufUnload :BufWipeout] {: buf} [ev]
      (when (or (not= ev.event :LspDetach) (not (another-provider? buf ev.data.client_id)))
        (detach buf)))))

(fn for-buffer [action]
  "Resolve the current buffer before a hook captures its ID."
  (fn [buf]
    (action (if (or (= buf nil) (= buf 0)) (vim.api.nvim_get_current_buf) buf))))

{:attach (for-buffer attach)
 :detach (for-buffer detach)
 :enabled (for-buffer enabled)
 :toggle (for-buffer toggle)}
