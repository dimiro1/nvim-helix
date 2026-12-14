-- Generated from fnl/init.fnl by make fennel. Edit the Fennel source.
local source = debug.getinfo(1, "S").source
local root = vim.fn.fnamemodify(source:sub(2), ":p:h")
local site = (vim.fn.stdpath("data") .. "/site")
vim.opt.runtimepath:prepend(root)
vim.opt.runtimepath:append((root .. "/after"))
vim.opt.runtimepath:prepend(site)
vim.opt.packpath:prepend(site)
vim.g.mapleader = " "
vim.g.maplocalleader = " "
require("config.options")
local features = {"config.plugins", "config.lsp", "config.annotate", "config.keymaps", "config.pickers", "config.zoxide", "config.worktrunk_command", "config.review", "config.permalink", "config.processes", "config.statusline", "config.terminal", "config.zoom", "config.claude", "config.termbg"}
for _, name in ipairs(features) do
  local feature = require(name)
  feature.setup()
end
return nil
