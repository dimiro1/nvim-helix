-- Run with `make test-fennel`. Probe the generated Lua without loading plugins.
local calls, actions = {}, nil
local function spy(module)
  if module == 'config.keymap_actions' then return actions end
  return setmetatable({}, {
    __index = function(_, method)
      return function(...)
        table.insert(calls, { module, method, ... })
      end
    end,
  })
end

local mode = 'n'
local editor = {
  fn = { mode = function() return mode end },
  v = { count1 = 1 },
  lsp = vim.lsp,
}
local env = { require = spy, vim = editor }
actions = setfenv(assert(loadfile('lua/config/keymap_actions.lua')), env)()
local specs = setfenv(assert(loadfile('lua/config/keymap_specs.lua')), env)()
assert(#calls == 0, 'Callbacks ran when the module loaded')

local function check(lhs, modes, desc, ...)
  local spec = vim.iter(specs):find(function(row)
    return row[2] == lhs and vim.deep_equal(row[1], modes)
  end)
  assert(spec and spec[4] == desc, 'Mapping differs for ' .. lhs)
  calls = {}
  spec[3]()
  assert(vim.deep_equal(calls, { { ... } }), 'Callback differs for ' .. lhs)
end

check('<Leader>f', 'n', 'Open file picker (workspace root)', 'config.pickers', 'files')
check('<Leader>F', 'n', 'Open file picker (current dir)', 'config.pickers', 'files_cwd')
check('<Leader>g', 'n', 'Open changed file picker', 'config.pickers', 'changed_files')
check('<Leader>w', 'n', 'Window mode', 'which-key', 'show', { keys = '<C-w>' })
check('gr', 'n', 'Goto references', 'config.pickers', 'references')
check('gw', { 'n', 'x' }, 'Jump (flash)', 'flash', 'jump')
check('<Leader>q', 'n', 'Close buffer (keep splits)', 'mini.bufremove', 'delete')
check('<Leader>G', 'n', 'Toggle git diff overlay', 'mini.diff', 'toggle_overlay', 0)
check('<Leader>l', { 'n', 'x' }, 'Copy git permalink', 'config.permalink', 'copy')
check('<Leader>L', { 'n', 'x' }, 'Open git permalink in browser', 'config.permalink', 'open')

-- A single callback must read the mode and count afresh on each invocation.
check('<Leader>omj', { 'n', 'x' }, 'Move text down', 'mini.move', 'move_line', 'down')
mode = 'v'
check('<Leader>omj', { 'n', 'x' }, 'Move text down', 'mini.move', 'move_selection', 'down')
local function quotes(opts)
  check('iq', { 'x', 'o' }, 'Quotes (inner)', 'mini.ai', 'select_textobject', 'i', 'q', opts)
end
quotes({ n_times = 1 })
editor.v.count1 = 3
for _, forced in ipairs({ '', 'v', 'V', '\22' }) do
  mode = 'no' .. forced
  quotes({ n_times = 3, operator_pending = true, vis_mode = forced == '' and 'v' or forced })
end

local function object(key, label, query)
  local module = 'nvim-treesitter-textobjects.select'
  check('i' .. key, { 'x', 'o' }, label .. ' (inner)', module, 'select_textobject', query .. '.inner', 'textobjects')
  check('a' .. key, { 'x', 'o' }, label .. ' (around)', module, 'select_textobject', query .. '.outer', 'textobjects')
end
object('f', 'Function', '@function')
object('c', 'Type', '@class')
object('a', 'Argument', '@parameter')

local function motion(key, label, query)
  local module = 'nvim-treesitter-textobjects.move'
  check(']' .. key, { 'n', 'x', 'o' }, 'Next ' .. label, module, 'goto_next_start', query, 'textobjects')
  check('[' .. key, { 'n', 'x', 'o' }, 'Previous ' .. label, module, 'goto_previous_start', query, 'textobjects')
end
motion('f', 'function', '@function.outer')
motion('t', 'type', '@class.outer')
motion('a', 'argument', '@parameter.inner')
print('Generated keymap callbacks verified')
