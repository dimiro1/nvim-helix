-- Helix-flavored Neovim. Glossary: CONTEXT.md, decisions: docs/adr/.

-- Location independence: tests boot children as `nvim --clean -u init.lua`,
-- where neither this directory nor the vim.pack dir is on the default paths.
-- data/site must be on BOTH paths: packpath for vim.pack plugins,
-- runtimepath for loose runtime files like the tree-sitter parsers that
-- nvim-treesitter installs under site/parser/.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h')
vim.opt.runtimepath:prepend(root)
vim.opt.runtimepath:prepend(vim.fn.stdpath('data') .. '/site')
vim.opt.packpath:prepend(vim.fn.stdpath('data') .. '/site')

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- nvim-tree owns directory buffers; disable netrw before plugin loading.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

require('config.options')
require('config.plugins').setup()
require('config.tree').setup()
require('config.lsp').setup()
require('config.annotate').setup()
require('config.keymaps').setup()
require('config.zoxide').setup()
require('config.worktrunk_command').setup()
require('config.review').setup()
require('config.permalink').setup()
require('config.processes').setup()
require('config.statusline').setup()
require('config.terminal').setup()
require('config.zoom').setup()
require('config.claude').setup()
require('config.termbg').setup()
