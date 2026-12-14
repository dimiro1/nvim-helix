;; Neovim's Go ftplugin already sets real tabs and follows 'tabstop'.
(local go (require :config.languages.go))

(go.attach (vim.api.nvim_get_current_buf))
(set vim.b.undo_ftplugin
     (.. (or vim.b.undo_ftplugin "") " | call v:lua.require'config.languages.go'.undo(bufnr())"))
