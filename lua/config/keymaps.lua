-- Generated from fnl/config/keymaps.fnl by make fennel. Edit the Fennel source.
local specs = require("config.keymap_specs")
local function remove_default_gr_family()
  for _, mode in ipairs({"n", "x"}) do
    for _0, mapping in ipairs(vim.api.nvim_get_keymap(mode)) do
      if (vim.startswith(mapping.lhs, "gr") and (#mapping.lhs > 2)) then
        pcall(vim.keymap.del, mode, mapping.lhs)
      else
      end
    end
  end
  return nil
end
local function setup()
  remove_default_gr_family()
  for _, spec in ipairs(specs) do
    local modes = spec[1]
    local lhs = spec[2]
    local action = spec[3]
    local desc = spec[4]
    vim.keymap.set(modes, lhs, action, {desc = desc, silent = true, remap = spec.remap, expr = spec.expr, replace_keycodes = spec.replace_keycodes})
  end
  return nil
end
return {specs = specs, setup = setup, remove_default_gr_family = remove_default_gr_family, width_resize_cmd = require("config.keymap_actions").width_resize_cmd}
