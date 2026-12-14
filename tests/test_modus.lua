-- Generated from fnl/tests/test_modus.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local T, child = dofile("tests/helpers/editor.lua")
local eq = test.expect.equality
local themes = {"modus-operandi", "modus-operandi-tinted", "modus-operandi-deuteranopia", "modus-operandi-tritanopia", "modus-vivendi", "modus-vivendi-tinted", "modus-vivendi-deuteranopia", "modus-vivendi-tritanopia", "standard-light", "standard-light-tinted", "standard-dark", "standard-dark-tinted", "standard-adwaita", "standard-wombat"}
local function hex(color)
  return tonumber(color:sub(2), 16)
end
local function _1_()
  local function _2_()
    return require("config.modus").themes
  end
  eq(child.lua_func(_2_), themes)
  local names
  local function _3_()
    local names0 = vim.tbl_keys(require("config.modus").palettes)
    table.sort(names0)
    return names0
  end
  names = child.lua_func(_3_)
  local sorted = vim.deepcopy(themes)
  table.sort(sorted)
  eq(names, sorted)
  for _, theme in ipairs(themes) do
    eq(#child.api.nvim_get_runtime_file(("colors/" .. theme .. ".lua"), false), 1, theme)
  end
  return nil
end
T["every upstream variant is a colorscheme with its palette"] = _1_
local function _4_()
  for _, theme in ipairs(themes) do
    child.cmd(("colorscheme " .. theme))
    local result
    local function _5_()
      local p = require("config.modus").palettes[vim.g.colors_name]
      local normal = vim.api.nvim_get_hl(0, {name = "Normal"})
      return {name = vim.g.colors_name, background = vim.o.background, expected_background = p.background, fg = normal.fg, bg = normal.bg, expected_fg = tonumber(p.fg_main:sub(2), 16), expected_bg = tonumber(p.bg_main:sub(2), 16), rgb = vim.o.termguicolors, flat_gutter = ((vim.api.nvim_get_hl(0, {name = "SignColumn"}).bg == nil) and (vim.api.nvim_get_hl(0, {name = "LineNr"}).bg == nil) and (vim.api.nvim_get_hl(0, {name = "CursorLineNr"}).bg == nil))}
    end
    result = child.lua_func(_5_)
    eq(result.name, theme)
    eq(result.background, result.expected_background, theme)
    eq({result.fg, result.bg}, {result.expected_fg, result.expected_bg}, theme)
    eq(result.rgb, true)
    eq(result.flat_gutter, true, theme)
  end
  return nil
end
T["each colorscheme paints its own canvas, background, and a flat gutter"] = _4_
local function _6_()
  local function pick_colors(theme, keys)
    local function _7_(theme0, keys0)
      local p = require("config.modus").palettes[theme0]
      local out = {}
      for _, key in ipairs(keys0) do
        out[key] = p[key]
      end
      return out
    end
    return child.lua_func(_7_, theme, keys)
  end
  local keys = {"bg_main", "fg_main", "keyword", "string", "comment", "fnname"}
  eq(pick_colors("modus-operandi", keys), {bg_main = "#ffffff", fg_main = "#000000", keyword = "#531ab6", string = "#3548cf", comment = "#595959", fnname = "#721045"})
  eq(pick_colors("modus-vivendi", keys), {bg_main = "#000000", fg_main = "#ffffff", keyword = "#b6a0ff", string = "#79a8ff", comment = "#989898", fnname = "#feacd0"})
  eq(pick_colors("standard-light", keys), {bg_main = "#ffffff", fg_main = "#000000", keyword = "#800080", string = "#8b2252", comment = "#b22222", fnname = "#0000ff"})
  eq(pick_colors("standard-wombat", {"bg_dim", "bg_completion"}), {bg_dim = "#2f2f2f", bg_completion = "#6b4519"})
  eq(pick_colors("standard-light", {"fg_region", "bg_prose_code"}), {fg_region = "NONE", bg_prose_code = "NONE"})
  return nil
end
T["palettes carry upstream values"] = _6_
local function _8_()
  local problems
  local function _9_()
    local modus = require("config.modus")
    local problems0 = {}
    for name, palette in pairs(modus.palettes) do
      local strict
      local function _10_(_, key)
        local value = palette[key]
        if (value == nil) then
          table.insert(problems0, (name .. ": missing " .. key))
        elseif not ((value == "NONE") or value:match("^#%x%x%x%x%x%x$")) then
          table.insert(problems0, (name .. ": bad " .. key .. " " .. value))
        else
        end
        return value
      end
      strict = setmetatable({}, {__index = _10_})
      modus.highlights(strict)
      modus.terminal(strict)
    end
    return problems0
  end
  problems = child.lua_func(_9_)
  eq(problems, {})
  return nil
end
T["the builder reads only palette entries every theme defines"] = _8_
local function _12_()
  child.cmd("colorscheme modus-operandi-tinted")
  local result
  local function _13_()
    local p = require("config.modus").palettes["modus-operandi-tinted"]
    local function hl(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false})
    end
    local function n(color)
      return tonumber(color:sub(2), 16)
    end
    return {comment = {(hl("Comment").fg == n(p.comment)), hl("Comment").italic}, keyword = {(hl("Keyword").fg == n(p.keyword)), hl("Keyword").bold}, visual = (hl("Visual").bg == n(p.bg_region)), search = (hl("Search").bg == n(p.bg_search_lazy)), current = (hl("CurSearch").bg == n(p.bg_search_current)), popup = (hl("Pmenu").bg == n(p.bg_popup)), selected = (hl("PmenuSel").bg == n(p.bg_completion)), bar = (hl("StatusLine").bg == n(p.bg_mode_line_active)), bar_inactive = (hl("StatusLineNC").bg == n(p.bg_mode_line_inactive)), current_number = {(hl("CursorLineNr").fg == n(p.fg_line_number_active)), hl("CursorLineNr").bold}, add_sign = (hl("MiniDiffSignAdd").fg == n(p.bg_added_fringe)), diff_line = {(hl("diffAdded").fg == n(p.fg_added)), (hl("diffAdded").bg == n(p.bg_added))}, error = (hl("DiagnosticError").fg == n(p.err)), undercurl = (hl("DiagnosticUnderlineWarn").sp == n(p.underline_warning)), hint = (hl("DiagnosticHint").fg == n(p.info)), reference = {hl("LspReferenceText").underline, (hl("LspReferenceText").sp == n(p.border))}, key = (hl("WhichKey").fg == n(p.keybind)), heading = (hl("@markup.heading.2").fg == n(p.fg_heading_2))}
  end
  result = child.lua_func(_13_)
  eq(result, {comment = {true, nil}, keyword = {true, nil}, visual = true, search = true, current = true, popup = true, selected = true, bar = true, bar_inactive = true, current_number = {true, true}, add_sign = true, diff_line = {true, true}, error = true, undercurl = true, hint = true, reference = {true, true}, key = true, heading = true})
  return nil
end
T["palette semantics land on the matching groups"] = _12_
local function _14_()
  child.cmd("colorscheme standard-light")
  local p
  local function _15_()
    return require("config.modus").palettes["standard-light"]
  end
  p = child.lua_func(_15_)
  local result
  local function _16_()
    local function hl(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false})
    end
    return {visual_fg = (hl("Visual").fg == nil), visual_bg = hl("Visual").bg, number_fg = hl("LineNr").fg, number_bg = (hl("LineNr").bg == nil), current_bg = (hl("CursorLineNr").bg == nil), signs_bg = (hl("SignColumn").bg == nil), folds_bg = (hl("FoldColumn").bg == nil)}
  end
  result = child.lua_func(_16_)
  eq(result, {visual_fg = true, visual_bg = hex(p.bg_region), number_fg = hex(p.fg_line_number_inactive), number_bg = true, current_bg = true, signs_bg = true, folds_bg = true})
  return nil
end
T["selections keep syntax colors and the gutter sits on the canvas"] = _14_
local function _17_()
  child.cmd("colorscheme modus-vivendi")
  local function _18_()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"local function greet(person)", "  return \"hi \" .. person.name .. 42", "end", "greet({ name = \"Ada\" })", "print(\"done\")", "-- a comment"})
    vim.bo.filetype = "lua"
    vim.treesitter.start()
    vim.treesitter.get_parser():parse()
    return nil
  end
  child.lua_func(_18_)
  local p
  local function _19_()
    return require("config.modus").palettes["modus-vivendi"]
  end
  p = child.lua_func(_19_)
  local samples = {{0, 0, "keyword", p.keyword}, {0, 15, "function", p.fnname}, {0, 21, "variable.parameter", p.fg_main}, {1, 10, "string", p.string}, {1, 25, "variable.member", p.property}, {1, 33, "number", p.number}, {3, 0, "function.call", p.fnname_call}, {3, 6, "constructor", p.bracket}, {4, 0, "function.builtin", p.builtin}, {5, 3, "comment", p.comment}}
  for _, sample in ipairs(samples) do
    local captures
    local function _20_(row, col)
      return vim.treesitter.get_captures(0, {row, col})
    end
    captures = child.lua_func(_20_, sample[1], sample[2])
    local found = false
    for _0, capture in ipairs(captures) do
      if (capture.capture == sample[3]) then
        found = true
      else
      end
    end
    eq(found, true, (sample[3] .. " capture missing"))
    eq(child.api.nvim_get_hl(0, {name = ("@" .. sample[3] .. ".lua"), link = false}).fg, hex(sample[4]), sample[3])
  end
  return nil
end
T["real Lua captures follow the Modus code mappings"] = _17_
local function _22_()
  child.cmd("colorscheme modus-vivendi")
  local p
  local function _23_()
    return require("config.modus").palettes["modus-vivendi"]
  end
  p = child.lua_func(_23_)
  local colors
  local function _24_()
    local function _25_(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false}).fg
    end
    return vim.tbl_map(_25_, {"@lsp.type.function", "@lsp.typemod.function.declaration", "@lsp.typemod.method.definition", "@lsp.typemod.function.defaultLibrary", "@lsp.type.variable", "@lsp.typemod.variable.declaration"})
  end
  colors = child.lua_func(_24_)
  eq(colors, {hex(p.fnname_call), hex(p.fnname), hex(p.fnname), hex(p.builtin), hex(p.fg_main), hex(p.variable)})
  return nil
end
T["semantic modifiers keep declarations distinct from uses"] = _22_
local function _26_()
  for _, step in ipairs({{"modus-vivendi", "dark", 0}, {"modus-operandi", "light", 16777215}, {"standard-dark-tinted", "dark", 1582144}, {"standard-light-tinted", "light", 15658201}, {"anysphere", "dark", 1579032}, {"modus-operandi-tinted", "light", 16513008}}) do
    child.cmd(("colorscheme " .. step[1]))
    local function _27_()
      return {vim.g.colors_name, vim.o.background, vim.api.nvim_get_hl(0, {name = "Normal"}).bg}
    end
    eq(child.lua_func(_27_), step, step[1])
  end
  return nil
end
T["switching between light and dark variants keeps the requested one"] = _26_
local function _28_()
  child.cmd("colorscheme standard-dark-tinted")
  local p
  local function _29_()
    return require("config.modus").palettes["standard-dark-tinted"]
  end
  p = child.lua_func(_29_)
  local result
  local function _30_()
    local function hl(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false})
    end
    return {terminal_background = require("config.termbg").background(), picker = hl("FzfLuaFzfNormal").bg, directory = hl("Directory").fg, mode_badge = hl("StatuslineModeNormal").bg, ansi = {vim.g.terminal_color_1, vim.g.terminal_color_15}}
  end
  result = child.lua_func(_30_)
  eq(result, {terminal_background = hex(p.bg_main), picker = hex(p.bg_popup), directory = hex(p.accent_0), mode_badge = hex(p.fnname), ansi = {p.fg_term_red, p.fg_term_white_bright}})
  return nil
end
T["integrations repaint from the active variant"] = _28_
local function _31_()
  local low
  local function _32_()
    local function luminance(color)
      local total = 0
      for i, weight in ipairs({0.2126, 0.7152, 0.0722}) do
        local v = (_G.bit.band(_G.bit.rshift(color, (8 * (3 - i))), 255) / 255)
        v = (((v <= 0.03928) and (v / 12.92)) or (((v + 0.055) / 1.055) ^ 2.4))
        total = (total + (weight * v))
      end
      return total
    end
    local low0 = {}
    for _, theme in ipairs(require("config.modus").themes) do
      if theme:match("^modus") then
        vim.cmd.colorscheme(theme)
        for _0, group in ipairs({"StatuslineDiffAdd", "StatuslineDiffChange", "StatuslineDiffDelete"}) do
          local hl = vim.api.nvim_get_hl(0, {name = group, link = false})
          local a = luminance(hl.fg)
          local b = luminance(hl.bg)
          local ratio = ((math.max(a, b) + 0.05) / (math.min(a, b) + 0.05))
          if (ratio < 4.5) then
            table.insert(low0, string.format("%s %s %.1f", theme, group, ratio))
          else
          end
        end
      else
      end
    end
    return low0
  end
  low = child.lua_func(_32_)
  eq(low, {})
  return nil
end
T["statusline diff counts stay legible on every Modus bar"] = _31_
local function _35_()
  local function _36_()
    return (require("config.modus") == require("config.themes.modus"))
  end
  eq(child.lua_func(_36_), true)
  local function _37_()
    return (require("config.modus_highlights") == require("config.modus").highlights)
  end
  eq(child.lua_func(_37_), true)
  return nil
end
T["the original module paths share the theme and its builder"] = _35_
local function _38_()
  child.cmd("colorscheme standard-light")
  local result
  local function _39_()
    local ok, err = pcall(require("config.modus").apply, "missing")
    return {ok, string.match(tostring(err), "unknown theme missing"), vim.g.colors_name, vim.o.background, vim.api.nvim_get_hl(0, {name = "Normal"}).bg}
  end
  result = child.lua_func(_39_)
  eq(result, {false, "unknown theme missing", "standard-light", "light", 16777215})
  return nil
end
T["an unknown variant leaves the active theme intact"] = _38_
local function _40_()
  child.restart({"-u", "NONE"})
  local function _41_()
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.o.background = "dark"
    return nil
  end
  child.lua_func(_41_)
  for _, name in ipairs(themes) do
    child.cmd(("colorscheme " .. name))
    local result
    local function _42_()
      local p = require("config.themes.modus").palettes[vim.g.colors_name]
      local actual = {}
      local expected = {}
      for _0, suffix in ipairs({"", "_bright"}) do
        for _1, color in ipairs({"black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"}) do
          table.insert(actual, vim.g[("terminal_color_" .. #expected)])
          table.insert(expected, p[("fg_term_" .. color .. suffix)])
        end
      end
      return {name = vim.g.colors_name, actual = {vim.o.background, vim.api.nvim_get_hl(0, {name = "Normal"}).bg, actual}, expected = {p.background, tonumber(p.bg_main:sub(2), 16), expected}}
    end
    result = child.lua_func(_42_)
    eq(result.name, name)
    eq(result.actual, result.expected, name)
  end
  return nil
end
T["all variants set the ANSI slots in order without plugin setup"] = _40_
return T
