-- Generated from fnl/config/redshift.fnl by make fennel. Edit the Fennel source.
local theme = require("config.themes.redshift")
local palette = theme.palettes.redshift
local midnight = theme.palettes["redshift-midnight"]
local variants = {redshift = {name = "Redshift", palette = palette}, ["redshift-midnight"] = {name = "Redshift Midnight", palette = midnight}}
local function ghostty(p, name)
  local lines = {("# " .. (name or variants.redshift.name) .. ": generated from lua/config/redshift.lua by `make extras`."), ("background = " .. p.canvas), ("foreground = " .. p.text), ("cursor-color = " .. p.fill), ("cursor-text = " .. p.fill_ink), ("selection-background = " .. p.selection), ("selection-foreground = " .. p.strong)}
  for i, color in ipairs(theme.terminal(p)) do
    table.insert(lines, string.format("palette = %d=%s", (i - 1), color))
  end
  return lines
end
local function json_lines(value)
  return vim.split(vim.json.encode(value, {indent = "  ", sort_keys = true}), "\n", {plain = true})
end
local function zed(p, name)
  local render = require("config.themes.redshift.zed")
  return json_lines(render(p, (name or variants.redshift.name), theme.terminal(p)))
end
local function sublime(p)
  local render = require("config.themes.redshift.sublime")
  return json_lines(render(p, variants.redshift.name))
end
local extras
local function _1_()
  return sublime(palette)
end
extras = {["extras/sublime/Redshift.sublime-color-scheme"] = _1_}
for id, _2_ in pairs(variants) do
  local name = _2_.name
  local palette0 = _2_.palette
  local function _3_()
    return ghostty(palette0, name)
  end
  extras[("extras/ghostty/" .. id)] = _3_
  local function _4_()
    return zed(palette0, name)
  end
  extras[("extras/zed/" .. id .. ".json")] = _4_
end
return {palette = palette, midnight = midnight, variants = variants, ghostty = ghostty, zed = zed, sublime = sublime, extras = extras, highlights = theme.highlights, terminal = theme.terminal, apply = theme.apply}
