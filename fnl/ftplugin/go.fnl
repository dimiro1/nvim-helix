;; Neovim's Go ftplugin already sets real tabs and follows 'tabstop'.
(import-macros {: command!} :fnl.config.macros)
(local go (require :config.languages.go))
(local buf (vim.api.nvim_get_current_buf))
(local desc "Switch between the Go source and its test")

(go.setup_format buf)
(command! :GoFormatOnSaveToggle "Toggle organizing imports and formatting on save in this Go buffer"
          #(go.toggle_format buf) {:buffer buf})
(vim.api.nvim_buf_create_user_command buf :GoAlternate go.alternate {: desc})
(vim.keymap.set :n "<LocalLeader>t" go.alternate {:buffer buf : desc})

(set vim.b.config_go_cleanup
     (vim.api.nvim_create_autocmd :BufUnload {: buf :callback (fn [] (go.undo buf))}))
(set vim.b.undo_ftplugin
     (.. (or vim.b.undo_ftplugin "") " | call v:lua.require'config.languages.go'.undo(bufnr())"))
