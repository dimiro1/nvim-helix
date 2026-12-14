-- Load the staged builders even on a checkout without generated files.
vim.opt.runtimepath:prepend('.')
local staged = arg[1] or 'lua/config'
local ratio = dofile('tests/helpers/contrast.lua').ratio
local ns = vim.api.nvim_create_namespace('validate-highlights')

-- Redshift deliberately keeps borders and line numbers faint.
local decoration = { FloatBorder = true, WinSeparator = true, TreesitterContextLineNumber = true }

local function check(family, name, palette, build, terminal)
  -- A typo would otherwise drop an attribute silently in Lua.
  local checked = setmetatable({}, {
    __index = function(_, role)
      local value = palette[role]
      assert(type(value) == 'string' and (value:match('^#%x%x%x%x%x%x$')
        or (family == 'modus' and value == 'NONE')), name .. ' invalid palette role ' .. role)
      return value
    end,
  })
  if terminal then
    local slots = terminal(checked)
    assert(#slots == 16, name .. ' needs 16 terminal colors')
    for i = 1, 16 do
      assert(slots[i]:match('^#%x%x%x%x%x%x$'), name .. ' invalid terminal color ' .. (i - 1))
    end
  end
  local groups = build(checked)
  for group, attrs in pairs(groups) do
    vim.api.nvim_set_hl(ns, group, attrs)
    if family == 'redshift' and attrs.fg and attrs.bg and not decoration[group] then
      local r = ratio(attrs.fg, attrs.bg)
      assert(r >= 4.5, ('%s %s contrast %.2f is below 4.5'):format(name, group, r))
    end
  end
end

package.loaded['config.themes.core'] = dofile(staged .. '/themes/core.lua')
for i = 2, #arg do
  local name = arg[i]
  local theme = dofile(staged .. '/themes/' .. name .. '.lua')
  assert(theme.name == name, 'Expected colorscheme name ' .. name)
  check(name, name, theme.palette, theme.highlights, theme.terminal)
end

for _, family in ipairs({ 'redshift', 'modus' }) do
  local build = dofile(staged .. '/' .. family .. '_highlights.lua')
  package.loaded['config.' .. family .. '_highlights'] = build
  local theme = require('config.' .. family)
  assert(theme.highlights == build, family .. ' must use its generated highlights')
  local palettes = theme.palettes or vim.tbl_map(function(v) return v.palette end, theme.variants)
  for name, palette in pairs(palettes) do
    check(family, name, palette, build)
  end
end
