-- Run in a clean Neovim with `make test-fennel`.
vim.opt.runtimepath:prepend('.')
local api = vim.api

-- Reproduce init.lua running before UIEnter, even in a -l test script.
local editor = setmetatable({
  v = { vim_did_enter = 0 },
  api = setmetatable({
    nvim_list_uis = function() return { { stdout_tty = true } } end,
    nvim_get_hl = function() return { bg = 0x123456 } end,
  }, { __index = api }),
}, { __index = vim })
local reports = 0
local stdout = { write = function(_, seq)
  if seq ~= '\27]111\27\\' then reports = reports + 1 end
end }
local env = setmetatable({ vim = editor, io = { stdout = stdout } }, { __index = _G })
local bg = setfenv(assert(loadfile('lua/config/termbg.lua')), env)()
bg.setup()
bg.setup()
assert(reports == 0, 'Startup must wait for UIEnter')
editor.v.vim_did_enter = 1
api.nvim_exec_autocmds('UIEnter', { group = 'config.termbg' })
assert(reports == 1, 'Expected one initial sync')

-- A truthy result from a feature must not unregister its callback.
reports = 0
for _ = 1, 2 do
  api.nvim_exec_autocmds('ColorScheme', { group = 'config.termbg' })
end
assert(reports == 2, 'Expected one report per event after repeated setup')

-- Re-registering a conditional group must remove obsolete hooks.
local function dir_hooks()
  return #api.nvim_get_autocmds({ group = 'config.zoxide', event = 'DirChanged' })
end
local installed = true
local dirs_editor = setmetatable({
  fn = { executable = function(name)
    assert(name == 'zoxide')
    return installed and 1 or 0
  end },
}, { __index = vim })
local dirs_env = setmetatable({ vim = dirs_editor }, { __index = _G })
local dirs = setfenv(assert(loadfile('lua/config/zoxide.lua')), dirs_env)()
dirs.setup()
dirs.setup()
assert(dir_hooks() == 1)
installed = false
dirs.setup()
assert(dir_hooks() == 0)
assert(#api.nvim_get_autocmds({ group = 'config.zoxide', event = 'VimEnter' }) == 1)

-- Different groups can subscribe to the same event without clearing one another.
local line = require('config.statusline')
line.setup()
line.setup()
assert(#api.nvim_get_autocmds({ group = 'config.statusline.modes' }) == 1)
local function painted()
  return api.nvim_get_hl(0, { name = 'StatuslineModeNormal', link = false }).bg
end
api.nvim_set_hl(0, 'Function', { fg = 0x123456 })
api.nvim_exec_autocmds('ColorScheme', {})
assert(reports == 3 and painted() == 0x123456)
bg.disable()
api.nvim_set_hl(0, 'Function', { fg = 0xabcdef })
api.nvim_exec_autocmds('ColorScheme', {})
assert(reports == 3 and painted() == 0xabcdef, 'Disabling sync must leave other groups intact')

-- Resolve buffer 0 at attachment. Leaving the buffer must not change
-- which buffer owns the hooks, and :bdelete can precede a later wipe.
local refs = require('config.document_highlight')
local original = api.nvim_get_current_buf()
local buf = api.nvim_create_buf(true, false)
api.nvim_set_current_buf(buf)
refs.attach(0)
assert(refs.enabled(buf))
refs.toggle(0)
assert(not refs.enabled())
refs.toggle()
api.nvim_set_current_buf(original)
assert(not refs.enabled() and refs.enabled(buf))
api.nvim_buf_delete(buf, { force = true, unload = true })
assert(vim.fn.exists('#config.lsp.highlight.' .. buf) == 0)
assert(vim.fn.exists('#config.lsp.providers.' .. buf) == 0)
api.nvim_buf_delete(buf, { force = true })
print('Generated autocommands verified')
