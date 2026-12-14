(import-macros {: augroup} :fnl.config.macros)

(local server
  {:cmd [:gopls]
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
  (local buf (or target (vim.api.nvim_get_current_buf)))
  (each [_ client (ipairs (vim.lsp.get_clients {:bufnr buf :name :gopls}))]
    (organize-imports client buf))
  (when (next (vim.lsp.get_clients {:bufnr buf :method :textDocument/formatting}))
    (vim.lsp.buf.format {:bufnr buf :timeout_ms 2000})))

(fn format-group [buf]
  "Name the augroup that owns one Go buffer's save hook."
  (.. "config.go.format." buf))

(fn setup-format [buf]
  "Install the save hook unless the user disabled it in this buffer."
  (let [vars (. vim.b buf)]
    (when (not vars.config_go_format_disabled)
      (augroup (format-group buf)
        (autocmd :BufWritePre {: buf} [] (format buf))))))

(fn toggle-format [buf]
  "Enable or disable import organization and formatting on save for this buffer."
  (local vars (. vim.b buf))
  (set vars.config_go_format_disabled (not vars.config_go_format_disabled))
  (if vars.config_go_format_disabled
      (vim.api.nvim_del_augroup_by_name (format-group buf))
      (setup-format buf)))

(fn alternate-path [path]
  "Return the matching Go source or test path, or nil for other extensions."
  (let [stem (path:match "^(.*)%.go$")]
    (when stem
      (.. (or (stem:match "^(.*)_test$") (.. stem "_test")) ".go"))))

(fn alternate []
  "Open the current Go file's counterpart if it exists."
  (local target (alternate-path (vim.api.nvim_buf_get_name 0)))
  (if (not target)
      (vim.notify "Open a named Go file first" vim.log.levels.WARN)
      (= 0 (vim.fn.filereadable target))
      (vim.notify (.. "No matching Go file: " target) vim.log.levels.WARN)
      (vim.cmd.edit (vim.fn.fnameescape target))))

(fn undo [buf]
  "Remove Go commands, mappings and hooks once on unload or filetype change."
  (local vars (. vim.b buf))
  (when vars.config_go_cleanup
    (vim.api.nvim_del_autocmd vars.config_go_cleanup)
    (set vars.config_go_cleanup nil)
    (when (not vars.config_go_format_disabled)
      (vim.api.nvim_del_augroup_by_name (format-group buf)))
    (vim.api.nvim_buf_del_user_command buf :GoFormatOnSaveToggle)
    (vim.api.nvim_buf_del_user_command buf :GoAlternate)
    (vim.keymap.del :n "<LocalLeader>t" {:buffer buf})))

{: server : format :setup_format setup-format :toggle_format toggle-format :alternate_path alternate-path
 : alternate : undo}
