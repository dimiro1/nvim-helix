-- Generated from fnl/ftplugin/go.fnl by make fennel. Edit the Fennel source.
local go = require("config.languages.go")
go.attach(vim.api.nvim_get_current_buf())
vim.b.undo_ftplugin = ((vim.b.undo_ftplugin or "") .. " | call v:lua.require'config.languages.go'.undo(bufnr())")
return nil
