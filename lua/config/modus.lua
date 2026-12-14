-- Port of Protesilaos Stavrou's Modus and Standard themes for Emacs. Both
-- families share Modus's semantic palette (keyword, fnname, bg-region, …),
-- so one builder maps it onto Neovim groups the way Modus maps it onto
-- Emacs faces, with upstream's defaults: no bold or italic constructs.
-- Copyright (C) 2019-2026 Free Software Foundation, Inc.; GPL-3.0-or-later,
-- see docs/modus-LICENSE.
local M = {}

M.palettes = require('config.modus_palettes')

-- Colorscheme names, in the order upstream lists them.
M.themes = {
  'modus-operandi', 'modus-operandi-tinted', 'modus-operandi-deuteranopia',
  'modus-operandi-tritanopia', 'modus-vivendi', 'modus-vivendi-tinted',
  'modus-vivendi-deuteranopia', 'modus-vivendi-tritanopia',
  'standard-light', 'standard-light-tinted', 'standard-dark',
  'standard-dark-tinted', 'standard-adwaita', 'standard-wombat',
}

-- Pure palette -> highlight groups, compiled from fnl/config/modus_highlights.fnl.
M.highlights = require('config.modus_highlights')

-- Terminal buffers take the palette's ANSI mappings, zero-based as
-- Neovim indexes them.
function M.terminal(p)
  local colors = {}
  for _, bright in ipairs({ '', '_bright' }) do
    for _, name in ipairs({
      'black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white',
    }) do
      colors[#colors + 1] = p['fg_term_' .. name .. bright]
    end
  end
  return colors
end

function M.apply(name)
  local p = assert(M.palettes[name], 'unknown theme ' .. name)
  vim.o.termguicolors = true
  -- With colors_name still set, changing 'background' would reload the
  -- previous scheme over this one.
  vim.g.colors_name = nil
  vim.o.background = p.background
  vim.cmd('highlight clear')
  vim.g.colors_name = name

  for group, attributes in pairs(M.highlights(p)) do
    vim.api.nvim_set_hl(0, group, attributes)
  end
  for i, color in ipairs(M.terminal(p)) do
    vim.g['terminal_color_' .. (i - 1)] = color
  end
end

return M
