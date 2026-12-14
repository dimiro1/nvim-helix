;; Configure gopls and manage formatting and source/test navigation per buffer.
(import-macros {: augroup : command!} :fnl.config.macros)
(local api vim.api)
(local name :gopls)

(local server
  {:cmd [name]
   :filetypes [:go :gomod :gowork :gotmpl]
   :root_markers ["go.work" "go.mod" ".git"]})

(fn organize-imports [client buf]
  "Request and apply gopls import edits synchronously."
  (local params (vim.tbl_extend :force
                  (vim.lsp.util.make_range_params 0 client.offset_encoding)
                  {:context {:only [:source.organizeImports] :diagnostics []}}))
  (local reply (client:request_sync :textDocument/codeAction params 2000 buf))
  (each [_ action (ipairs (or (and reply reply.result) []))]
    (when action.edit
      (vim.lsp.util.apply_workspace_edit action.edit client.offset_encoding))))

(fn format [target]
  "Organize imports before formatting the target buffer, defaulting to the current buffer."
  (local buf (or target (api.nvim_get_current_buf)))
  (each [_ client (ipairs (vim.lsp.get_clients {:bufnr buf : name}))]
    (organize-imports client buf))
  (when (next (vim.lsp.get_clients {:bufnr buf :method :textDocument/formatting}))
    (vim.lsp.buf.format {:bufnr buf :timeout_ms 2000})))

(fn format-group [buf]
  "Name the augroup that owns one Go buffer's save hook."
  (.. "config.go.format." buf))

(fn clear-format [buf]
  "Remove the save hook if it is still installed."
  (local group (format-group buf))
  (when (= 1 (vim.fn.exists (.. "#" group)))
    (api.nvim_del_augroup_by_name group)))

(fn setup-format [buf]
  "Apply this buffer's format-on-save preference."
  (if (. vim.b buf :config_go_format_disabled)
      (clear-format buf)
      (augroup (format-group buf)
        (autocmd :BufWritePre {: buf} [] (format buf)))))

(fn toggle-format [buf]
  "Enable or disable import organization and formatting on save for this buffer."
  (local vars (. vim.b buf))
  (set vars.config_go_format_disabled (not vars.config_go_format_disabled))
  (setup-format buf))

(fn toggle-current []
  "Toggle formatting in the buffer where the command was invoked."
  (toggle-format (api.nvim_get_current_buf)))

(fn alternate-path [path]
  "Return the matching Go source or test path, or nil for other extensions."
  (let [stem (path:match "^(.*)%.go$")]
    (when stem
      (.. (or (stem:match "^(.*)_test$") (.. stem "_test")) ".go"))))

(fn alternate []
  "Open the current Go file's counterpart if it exists."
  (local target (alternate-path (api.nvim_buf_get_name 0)))
  (if (not target)
      (vim.notify "Open a named Go file first" vim.log.levels.WARN)
      (= 0 (vim.fn.filereadable target))
      (vim.notify (.. "No matching Go file: " target) vim.log.levels.WARN)
      (vim.cmd.edit (vim.fn.fnameescape target))))

(local alternate-key "<LocalLeader>t")

(fn undo [buf]
  "Remove only Go's own callbacks. Keep the formatting preference for a later reload."
  (local vars (. vim.b buf))
  (when vars.config_go_cleanup
    (api.nvim_del_autocmd vars.config_go_cleanup)
    (set vars.config_go_cleanup nil)
    (clear-format buf)
    (local commands (api.nvim_buf_get_commands buf {}))
    (when (= (?. commands.GoFormatOnSaveToggle :callback) toggle-current)
      (api.nvim_buf_del_user_command buf :GoFormatOnSaveToggle))
    (when (= (?. commands.GoAlternate :callback) alternate)
      (api.nvim_buf_del_user_command buf :GoAlternate))
    (local lhs (vim.keycode alternate-key))
    (each [_ map (ipairs (api.nvim_buf_get_keymap buf :n))]
      (when (and (= map.lhsraw lhs) (= map.callback alternate))
        (vim.keymap.del :n alternate-key {:buffer buf})))))

(fn attach [buf]
  "Install Go commands, the alternate-file mapping and save hook for one buffer."
  (local vars (. vim.b buf))
  (when (not vars.config_go_cleanup)
    (local desc "Switch between the Go source and its test")
    (command! :GoFormatOnSaveToggle "Toggle organizing imports and formatting on save in this Go buffer"
              toggle-current {:buffer buf})
    (api.nvim_buf_create_user_command buf :GoAlternate alternate {: desc})
    (vim.keymap.set :n alternate-key alternate {:buffer buf : desc})
    (setup-format buf)
    (set vars.config_go_cleanup
         (api.nvim_create_autocmd :BufUnload {: buf :callback (fn [] (undo buf))}))))

{: name : server :legacy {:go_format format}
 : format :setup_format setup-format :toggle_format toggle-format :alternate_path alternate-path
 : alternate : attach : undo}
