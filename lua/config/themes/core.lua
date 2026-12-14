-- Generated from fnl/config/themes/core.fnl by make fennel. Edit the Fennel source.
local function apply(name, background, groups, terminal)
  vim.o.termguicolors = true
  vim.g.colors_name = nil
  vim.o.background = background
  vim.cmd("highlight clear")
  vim.g.colors_name = name
  for group, attrs in pairs(groups) do
    vim.api.nvim_set_hl(0, group, attrs)
  end
  for i, color in ipairs(terminal) do
    vim.g[("terminal_color_" .. (i - 1))] = color
  end
  return nil
end
local function define(theme)
  local function activate()
    return apply(theme.name, theme.background, theme.highlights(theme.palette), theme.terminal(theme.palette))
  end
  theme["apply"] = activate
  return theme
end
return {apply = apply, define = define}
