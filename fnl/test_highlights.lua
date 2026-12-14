-- Load the staged builders even on a checkout without generated files.
vim.opt.runtimepath:prepend('.')
local staged = arg[1] or 'lua/config'
local ratio = dofile('tests/helpers/contrast.lua').ratio
local ns = vim.api.nvim_create_namespace('validate-highlights')

-- Redshift deliberately keeps borders and line numbers faint.
local decoration = { FloatBorder = true, WinSeparator = true, TreesitterContextLineNumber = true }

local function check(family, name, palette, build)
  -- A typo would otherwise drop an attribute silently in Lua.
  local groups = build(setmetatable({}, {
    __index = function(_, role)
      local value = palette[role]
      assert(type(value) == 'string' and (value:match('^#%x%x%x%x%x%x$')
        or (family == 'modus' and value == 'NONE')), name .. ' invalid palette role ' .. role)
      return value
    end,
  }))
  for group, attrs in pairs(groups) do
    vim.api.nvim_set_hl(ns, group, attrs)
    if family == 'redshift' and attrs.fg and attrs.bg and not decoration[group] then
      local r = ratio(attrs.fg, attrs.bg)
      assert(r >= 4.5, ('%s %s contrast %.2f is below 4.5'):format(name, group, r))
    end
  end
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
