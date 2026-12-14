-- Generated from fnl/ftplugin/go.fnl by make fennel. Edit the Fennel source.
local go = require("config.languages.go")
local buf = vim.api.nvim_get_current_buf()
local desc = "Switch between the Go source and its test"
go.setup_format(buf)
local function _1_()
  return go.toggle_format(buf)
end
vim.api.nvim_buf_create_user_command(buf, "GoFormatOnSaveToggle", _1_, {desc = "Toggle organizing imports and formatting on save in this Go buffer"})
vim.api.nvim_buf_create_user_command(buf, "GoAlternate", go.alternate, {desc = desc})
vim.keymap.set("n", "<LocalLeader>t", go.alternate, {buffer = buf, desc = desc})
local function _2_()
  return go.undo(buf)
end
vim.b.config_go_cleanup = vim.api.nvim_create_autocmd("BufUnload", {buf = buf, callback = _2_})
vim.b.undo_ftplugin = ((vim.b.undo_ftplugin or "") .. " | call v:lua.require'config.languages.go'.undo(bufnr())")
return nil
