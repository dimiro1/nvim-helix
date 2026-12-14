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
local function setup(name, ...)
  local feature = require(name)
  feature.setup(...)
  return feature
end
setup("config.plugins")
setup("config.lsp", {languages = {"go", "typescript", "python", "java", "fennel", "lua"}, completion = true, document_highlight = true, hover = true})
setup("config.annotate")
setup("config.keymaps")
local pickers = setup("config.pickers")
setup("config.zoxide")
setup("config.worktrunk_command")
setup("config.review", {on_first_visit = pickers.changed_files})
setup("config.permalink")
setup("config.processes")
setup("config.statusline")
setup("config.terminal")
setup("config.zoom")
setup("config.claude")
setup("config.termbg")
return nil
