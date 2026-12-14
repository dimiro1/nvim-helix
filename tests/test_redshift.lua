-- Generated from fnl/tests/test_redshift.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local neq = _local_1_.neq
local function restart()
  child.restart({"-u", "init.lua"})
  return child.cmd("colorscheme redshift")
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local function hex(color)
  return tonumber(color:sub(2), 16)
end
local function palette()
  local function _2_()
    return require("config.redshift").palette
  end
  return child.lua_func(_2_)
end
local function variants()
  local function _3_()
    local function _4_(v)
      return v.palette
    end
    return vim.tbl_map(_4_, require("config.redshift").variants)
  end
  return child.lua_func(_3_)
end
local function hl(name)
  return child.api.nvim_get_hl(0, {name = name, link = false})
end
local contrast = dofile("tests/helpers/contrast.lua")
local linear = contrast.linear
local ratio = contrast.ratio
local function delta_e(a, b)
  local function lab(color)
    local c = linear(color)
    local xyz = {(((0.4124 * c[1]) + (0.3576 * c[2]) + (0.1805 * c[3])) / 0.95047), ((0.2126 * c[1]) + (0.7152 * c[2]) + (0.0722 * c[3])), (((0.0193 * c[1]) + (0.1192 * c[2]) + (0.9505 * c[3])) / 1.08883)}
    for i, t in ipairs(xyz) do
      xyz[i] = (((t > 0.008856) and (t ^ (1 / 3))) or ((7.787 * t) + (16 / 116)))
    end
    return {((116 * xyz[2]) - 16), (500 * (xyz[1] - xyz[2])), (200 * (xyz[2] - xyz[3]))}
  end
  local x = lab(a)
  local y = lab(b)
  return math.sqrt((((x[1] - y[1]) ^ 2) + ((x[2] - y[2]) ^ 2) + ((x[3] - y[3]) ^ 2)))
end
local surfaces = {"canvas", "cursorline", "panel", "selection", "added", "changed", "removed", "added_text", "changed_text", "removed_text"}
local text = {"strong", "text", "comment", "keyword", "data", "error", "warning", "info", "note"}
local ansi = {"term_red", "term_green", "term_yellow", "term_blue", "term_magenta", "term_cyan"}
local function _5_()
  local p = palette()
  local normal = hl("Normal")
  eq({child.g.colors_name, child.o.background, child.o.termguicolors}, {"redshift", "dark", true})
  eq({normal.fg, normal.bg}, {hex(p.text), hex(p.canvas)})
  eq({hl("SignColumn").bg, hl("LineNr").bg, hl("CursorLineNr").bg}, {nil, nil, nil})
  eq(#child.api.nvim_get_runtime_file("colors/redshift.lua", false), 1)
  return nil
end
T["is a dark colorscheme that paints its canvas and a flat gutter"] = _5_
local function _6_()
  local p = palette()
  eq({p.panel, p.comment, p.strong, p.fill}, {"#2b2d42", "#8d99ae", "#edf2f4", "#d80032"})
  return nil
end
T["keeps the source palette where it is used directly"] = _6_
local function _7_()
  local low = {}
  for variant, p in pairs(variants()) do
    for _, fg in ipairs(text) do
      for _0, bg in ipairs(surfaces) do
        local r = ratio(p[fg], p[bg])
        if (r < 4.5) then
          table.insert(low, string.format("%s: %s on %s %.2f", variant, fg, bg, r))
        else
        end
      end
    end
    eq((ratio(p.fill_ink, p.fill) >= 4.5), true, variant)
  end
  eq(low, {})
  return nil
end
T["every text color passes WCAG AA on every surface of every variant"] = _7_
local function _9_()
  local p = palette()
  local problems = {}
  for variant, v in pairs(variants()) do
    for i, a in ipairs(ansi) do
      if (ratio(v[a], v.canvas) < 4.5) then
        table.insert(problems, (variant .. " " .. a .. " contrast"))
      else
      end
      for j = (i + 1), #ansi do
        local d = delta_e(v[a], v[ansi[j]])
        if (d < 25) then
          table.insert(problems, string.format("%s %s~%s %.0f", variant, a, ansi[j], d))
        else
        end
      end
    end
  end
  eq(problems, {})
  local colors
  local function _12_()
    local out = {}
    for i = 0, 15 do
      table.insert(out, vim.g[("terminal_color_" .. i)])
    end
    return out
  end
  colors = child.lua_func(_12_)
  local hues = {p.term_red, p.term_green, p.term_yellow, p.term_blue, p.term_magenta, p.term_cyan}
  eq(colors, vim.list_extend(vim.list_extend(vim.list_extend({p.panel}, hues), {p.text, p.comment}), vim.list_extend(vim.deepcopy(hues), {p.strong})))
  for _, i in ipairs({8, 7, 15}) do
    eq((ratio(colors[(i + 1)], p.canvas) >= 4.5), true, ("ANSI " .. i))
  end
  return nil
end
T["terminal hues pass AA on the canvas and stay apart from each other"] = _9_
local function _13_()
  local function _14_()
    return table.concat(require("config.redshift").ghostty(require("config.redshift").palette), "\n")
  end
  eq(child.lua_func(_14_), table.concat(vim.fn.readfile("extras/ghostty/redshift"), "\n"))
  return nil
end
T["the committed Ghostty theme matches the palette"] = _13_
local function _15_()
  child.cmd("colorscheme redshift-midnight")
  local result
  local function _16_()
    local r = require("config.redshift")
    local theme = require("config.themes.redshift")
    local same = ((r.highlights == require("config.redshift_highlights")) and (r.highlights == theme.highlights) and (r.terminal == theme.terminal) and (r.palette == theme.palettes.redshift) and (r.midnight == theme.palettes["redshift-midnight"]))
    for _, name in ipairs(theme.themes) do
      same = (same and (r.variants[name].palette == theme.palettes[name]))
    end
    r.apply()
    return {same, theme.themes, vim.g.colors_name, vim.g.terminal_color_0}
  end
  result = child.lua_func(_16_)
  eq(result, {true, {"redshift", "redshift-midnight"}, "redshift", palette().panel})
  return nil
end
T["the original API shares the native palettes, builders and default variant"] = _15_
local function _17_()
  local result
  local function _18_()
    local r = require("config.redshift")
    local p = vim.tbl_extend("force", r.midnight, {canvas = "#112233"})
    local ghostty = r.ghostty(p, "Preview")
    local zed = vim.json.decode(table.concat(r.zed(p, "Preview"), "\n"))
    local sublime = vim.json.decode(table.concat(r.sublime(p), "\n"))
    return {string.match(ghostty[1], "^# ([^:]+):"), ghostty[2], zed.name, zed.themes[1].name, zed.themes[1].style["editor.background"], sublime.variables.canvas, vim.g.colors_name, vim.api.nvim_get_hl(0, {name = "Normal"}).bg}
  end
  result = child.lua_func(_18_)
  eq(result, {"Preview", "background = #112233", "Preview", "Preview", "#112233", "#112233", "redshift", 1974318})
  return nil
end
T["custom export names and palettes leave the active theme unchanged"] = _17_
local function _19_()
  local m = variants()["redshift-midnight"]
  local lines = vim.fn.readfile("extras/ghostty/redshift-midnight")
  eq({string.match(lines[1], "^# ([^:]+):"), lines[2], lines[3], lines[8]}, {"Redshift Midnight", ("background = " .. m.canvas), ("foreground = " .. m.text), ("palette = 0=" .. m.panel)})
  return nil
end
T["the Ghostty Midnight theme is named and drawn on the midnight canvas"] = _19_
local function _20_()
  local exports
  local function _21_()
    local redshift = require("config.redshift")
    local out = {}
    for path, render in pairs(redshift.extras) do
      out[path] = table.concat(render(), "\n")
    end
    return out
  end
  exports = child.lua_func(_21_)
  local paths = vim.tbl_keys(exports)
  table.sort(paths)
  eq(paths, {"extras/ghostty/redshift", "extras/ghostty/redshift-midnight", "extras/sublime/Redshift.sublime-color-scheme", "extras/zed/redshift-midnight.json", "extras/zed/redshift.json"})
  for path, rendered in pairs(exports) do
    eq(rendered, table.concat(vim.fn.readfile(path), "\n"), path)
  end
  return nil
end
T["every committed export matches the palette"] = _20_
local function _22_()
  local root = vim.fn.tempname()
  local dirs = {GHOSTTY_THEMES = (root .. "/ghostty/themes"), ZED_THEMES = (root .. "/zed/themes"), SUBLIME_USER = (root .. "/Sublime Text/Packages/User")}
  local cmd = {"make", "-s", "install-extras"}
  for name, dir in pairs(dirs) do
    table.insert(cmd, (name .. "=" .. dir))
  end
  local result = vim.system(cmd, {text = true}):wait()
  eq({result.code, result.stderr}, {0, ""})
  for source, target in pairs({["extras/ghostty/redshift"] = (dirs.GHOSTTY_THEMES .. "/redshift"), ["extras/zed/redshift.json"] = (dirs.ZED_THEMES .. "/redshift.json"), ["extras/ghostty/redshift-midnight"] = (dirs.GHOSTTY_THEMES .. "/redshift-midnight"), ["extras/zed/redshift-midnight.json"] = (dirs.ZED_THEMES .. "/redshift-midnight.json"), ["extras/sublime/Redshift.sublime-color-scheme"] = (dirs.SUBLIME_USER .. "/Redshift.sublime-color-scheme")}) do
    eq(vim.fn.readfile(target), vim.fn.readfile(source), target)
  end
  vim.fn.delete(root, "rf")
  return nil
end
T["make install-extras copies every export where its program looks"] = _22_
local function zed_theme(file)
  local family = vim.json.decode(table.concat(vim.fn.readfile((file or "extras/zed/redshift.json")), "\n"))
  return family, family.themes[1].style
end
local function sublime_scheme()
  return vim.json.decode(table.concat(vim.fn.readfile("extras/sublime/Redshift.sublime-color-scheme"), "\n"))
end
local function _23_()
  local p = palette()
  local family, style = zed_theme()
  eq({family.name, #family.themes, family.themes[1].name, family.themes[1].appearance}, {"Redshift", 1, "Redshift", "dark"})
  eq({editor = {style["editor.background"], style["editor.foreground"]}, gutter = style["editor.gutter.background"], active_line = style["editor.active_line.background"], numbers = {style["editor.line_number"], style["editor.active_line_number"]}, bars = {style["status_bar.background"], style["title_bar.background"], style["tab_bar.background"]}, tabs = {style["tab.active_background"], style["tab.inactive_background"]}, popups = style["elevated_surface.background"], player = style.players[1], matches = {style["search.match_background"], style["search.active_match_background"]}, references = style["editor.document_highlight.read_background"], guides = {style["editor.indent_guide"], style["editor.indent_guide_active"]}, text = {style.text, style["text.muted"], style["text.accent"]}, diagnostics = {style.error, style.warning, style.info, style.hint}, gutter_diff = {style["version_control.added"], style["version_control.modified"], style["version_control.deleted"]}, insert_badge = {style["vim.insert.background"], style["vim.insert.foreground"]}, normal_badge = {style["vim.helix_normal.background"], style["vim.helix_normal.foreground"]}}, {editor = {p.canvas, p.text}, gutter = p.canvas, active_line = p.cursorline, numbers = {p.faint, p.strong}, bars = {p.panel, p.panel, p.panel}, tabs = {p.canvas, p.panel}, popups = p.panel, player = {cursor = p.fill, background = p.fill, selection = p.selection}, matches = {p.selection, p.changed_text}, references = p.panel, guides = {p.guide, p.faint}, text = {p.text, p.comment, p.keyword}, diagnostics = {p.error, p.warning, p.info, p.info}, gutter_diff = {p.data, p.warning, p.error}, insert_badge = {p.keyword, p.canvas}, normal_badge = {p.strong, p.canvas}})
  return nil
end
T["the Zed theme is one dark Redshift theme on the canvas"] = _23_
local function _24_()
  local m = variants()["redshift-midnight"]
  local family, style = zed_theme("extras/zed/redshift-midnight.json")
  eq({family.name, #family.themes, family.themes[1].name, family.themes[1].appearance}, {"Redshift Midnight", 1, "Redshift Midnight", "dark"})
  eq({style["editor.background"], style["editor.active_line.background"], style["status_bar.background"], style["terminal.background"], style["search.active_match_background"], style.players[1].cursor, style["editor.foreground"], style.syntax.keyword.color}, {m.canvas, m.cursorline, m.panel, m.canvas, m.changed_text, m.fill, m.text, m.keyword})
  local _, base = zed_theme()
  eq(vim.tbl_keys(style), vim.tbl_keys(base))
  return nil
end
T["the Zed Midnight theme is the same theme on the midnight surfaces"] = _24_
local function _25_()
  local _, style = zed_theme()
  local colors = {}
  for _0, prefix in ipairs({"", "bright_"}) do
    for _1, name in ipairs({"black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"}) do
      table.insert(colors, style[("terminal.ansi." .. prefix .. name)])
    end
  end
  local function _26_()
    return require("config.redshift").terminal(require("config.redshift").palette)
  end
  eq(colors, child.lua_func(_26_))
  local p = palette()
  eq({style["terminal.background"], style["terminal.foreground"], style["terminal.bright_foreground"]}, {p.canvas, p.text, p.strong})
  return nil
end
T["the Zed terminal uses the shared 16-color mapping"] = _25_
local function _27_()
  local p = palette()
  local _, style = zed_theme()
  local function color(key)
    return style.syntax[key].color
  end
  eq({keyword = color("keyword"), operator = color("operator"), tag = color("tag"), string = color("string"), number = color("number"), escape = color("string.escape"), definition = color("function.definition"), method_definition = color("function.method.definition"), call = color("function"), method_call = color("function.method"), type = color("type"), variable = color("variable"), punctuation = color("punctuation.bracket"), list = color("punctuation.list_marker"), comment = color("comment"), hint = color("hint")}, {keyword = p.keyword, operator = p.keyword, tag = p.keyword, string = p.data, number = p.data, escape = p.keyword, definition = p.strong, method_definition = p.strong, call = p.text, method_call = p.text, type = p.strong, variable = p.text, punctuation = p.dim, list = p.keyword, comment = p.comment, hint = p.faint})
  eq({style.syntax.title.font_weight, style.syntax["emphasis.strong"].font_weight, style.syntax.emphasis.font_style}, {700, 700, "italic"})
  return nil
end
T["Zed syntax separates definitions, calls, keywords, and data"] = _27_
local function _28_()
  local p = palette()
  local scheme = sublime_scheme()
  eq({scheme.name, scheme.variables}, {"Redshift", p})
  eq({background = scheme.globals.background, foreground = scheme.globals.foreground, caret = scheme.globals.caret, line_highlight = scheme.globals.line_highlight, selection = scheme.globals.selection, gutter = {scheme.globals.gutter_foreground, scheme.globals.gutter_foreground_highlight}, find = {scheme.globals.find_highlight, scheme.globals.find_highlight_foreground}, diff = {scheme.globals.line_diff_added, scheme.globals.line_diff_modified, scheme.globals.line_diff_deleted}, guides = {scheme.globals.guide, scheme.globals.active_guide}}, {background = "var(canvas)", foreground = "var(text)", caret = "var(fill)", line_highlight = "var(cursorline)", selection = "var(selection)", gutter = {"var(faint)", "var(strong)"}, find = {"var(fill)", "var(fill_ink)"}, diff = {"var(data)", "var(warning)", "var(error)"}, guides = {"var(guide)", "var(faint)"}})
  return nil
end
T["the Sublime scheme carries the palette as variables"] = _28_
local function _29_()
  local scheme = sublime_scheme()
  local by_scope = {}
  for _, rule in ipairs(scheme.rules) do
    for scope in vim.gsplit(rule.scope, ",%s*") do
      eq(by_scope[scope], nil, ("duplicate scope " .. scope))
      by_scope[scope] = rule
    end
  end
  local function fg(scope)
    return by_scope[scope].foreground
  end
  eq({comment = fg("comment"), string = fg("string"), escape = fg("constant.character.escape"), number = fg("constant"), keyword = fg("keyword"), operator = fg("keyword.operator"), builtin_type = fg("storage.type"), type = fg("entity.name.type"), definition = fg("entity.name.function"), call = fg("variable.function"), variable = fg("variable"), punctuation = fg("punctuation"), quote_marks = fg("punctuation.definition.string"), tag = fg("entity.name.tag"), inserted = fg("markup.inserted"), deleted = fg("markup.deleted"), invalid = fg("invalid"), lsp_error = fg("region.redish"), lsp_warning = fg("region.yellowish")}, {comment = "var(comment)", string = "var(data)", escape = "var(keyword)", number = "var(data)", keyword = "var(keyword)", operator = "var(keyword)", builtin_type = "var(strong)", type = "var(strong)", definition = "var(strong)", call = "var(text)", variable = "var(text)", punctuation = "var(dim)", quote_marks = "var(data)", tag = "var(keyword)", inserted = "var(data)", deleted = "var(error)", invalid = "var(error)", lsp_error = "var(term_red)", lsp_warning = "var(term_yellow)"})
  eq({by_scope["diff.inserted"].background, by_scope["diff.inserted.char"].background, by_scope["diff.deleted"].background, by_scope["diff.deleted.char"].background}, {"var(added)", "var(added_text)", "var(removed)", "var(removed_text)"})
  eq({by_scope["markup.heading"].font_style, by_scope["markup.bold"].font_style}, {"bold", "bold"})
  return nil
end
T["Sublime scopes land on the matching roles"] = _29_
local function _30_()
  local stray = {}
  local function walk(p, value, path)
    if (type(value) == "table") then
      for k, v in pairs(value) do
        walk(p, v, (path .. "." .. k))
      end
      return nil
    elseif (type(value) == "string") then
      local role = value:match("^var%((.+)%)$")
      local known = ((value == "#00000000") or vim.tbl_contains(vim.tbl_values(p), value))
      if ((value:match("^#") and not known) or (role and not p[role])) then
        table.insert(stray, (path .. " " .. value))
        return nil
      else
        return nil
      end
    else
      return nil
    end
  end
  local all = variants()
  local _, style = zed_theme()
  walk(all.redshift, style, "zed")
  local _0, midnight = zed_theme("extras/zed/redshift-midnight.json")
  walk(all["redshift-midnight"], midnight, "zed-midnight")
  local scheme = sublime_scheme()
  walk(all.redshift, scheme.globals, "sublime.globals")
  walk(all.redshift, scheme.rules, "sublime.rules")
  eq(stray, {})
  return nil
end
T["exports draw only palette colors"] = _30_
local function _33_()
  for variant, p in pairs(variants()) do
    for _, tint in ipairs({"added_text", "changed_text", "removed_text"}) do
      eq((ratio(p[tint], p.canvas) <= ratio(p.panel, p.canvas)), true, (variant .. " " .. tint))
      eq((p[tint] ~= p[tint:gsub("_text$", "")]), true, (variant .. " " .. tint))
    end
  end
  return nil
end
T["changed-word tints are never brighter than the panel"] = _33_
local function _34_()
  local all = variants()
  local p = all.redshift
  local m = all["redshift-midnight"]
  local changed = {}
  local lighter = {}
  for role, color in pairs(p) do
    if (m[role] ~= color) then
      table.insert(changed, role)
      if (ratio(m[role], "#000000") >= ratio(color, "#000000")) then
        table.insert(lighter, role)
      else
      end
    else
    end
  end
  table.sort(changed)
  local want = vim.list_extend(vim.deepcopy(surfaces), {"guide"})
  table.sort(want)
  eq({changed, lighter, vim.tbl_count(m)}, {want, {}, vim.tbl_count(p)})
  return nil
end
T["midnight changes only the surfaces, each one darker"] = _34_
local function _37_()
  local m = variants()["redshift-midnight"]
  child.cmd("colorscheme redshift-midnight")
  local function _38_()
    return {vim.g.colors_name, vim.o.background, vim.api.nvim_get_hl(0, {name = "Normal"}).bg, vim.api.nvim_get_hl(0, {name = "StatusLine"}).bg, vim.api.nvim_get_hl(0, {name = "Keyword", link = false}).fg, vim.g.terminal_color_0, require("config.termbg").background()}
  end
  eq(child.lua_func(_38_), {"redshift-midnight", "dark", hex(m.canvas), hex(m.panel), hex(m.keyword), m.panel, hex(m.canvas)})
  eq(#child.api.nvim_get_runtime_file("colors/redshift-midnight.lua", false), 1)
  return nil
end
T["midnight is its own colorscheme on the midnight canvas"] = _37_
local function _39_()
  local function _40_()
    local redshift = require("config.redshift")
    local problems = {}
    local strict
    local function _41_(_, key)
      local value = redshift.palette[key]
      if (value == nil) then
        table.insert(problems, ("missing " .. key))
      elseif not value:match("^#%x%x%x%x%x%x$") then
        table.insert(problems, ("bad " .. key .. " " .. value))
      else
      end
      return value
    end
    strict = setmetatable({}, {__index = _41_})
    redshift.highlights(strict)
    redshift.terminal(strict)
    redshift.ghostty(strict)
    redshift.zed(strict)
    return problems
  end
  eq(child.lua_func(_40_), {})
  return nil
end
T["the builder reads only palette entries the palette defines"] = _39_
local function _43_()
  local p = palette()
  local function fg(name)
    return hl(name).fg
  end
  eq({comment = fg("Comment"), keyword = fg("Keyword"), operator = fg("Operator"), tag = fg("@tag"), string = fg("String"), number = fg("Number"), boolean = fg("Boolean"), escape = fg("@string.escape"), definition = fg("Function"), call = fg("@function.call"), type = fg("Type"), variable = fg("@variable"), punctuation = fg("@punctuation.bracket"), list = fg("@markup.list")}, {comment = hex(p.comment), keyword = hex(p.keyword), operator = hex(p.keyword), tag = hex(p.keyword), string = hex(p.data), number = hex(p.data), boolean = hex(p.data), escape = hex(p.keyword), definition = hex(p.strong), call = hex(p.text), type = hex(p.strong), variable = hex(p.text), punctuation = hex(p.dim), list = hex(p.keyword)})
  eq({float = {hl("NormalFloat").fg, hl("NormalFloat").bg}, bar = {hl("StatusLine").fg, hl("StatusLine").bg}, visual = hl("Visual").bg, search = {hl("Search").fg, hl("Search").bg}, current = {hl("CurSearch").fg, hl("CurSearch").bg}, cursor = {hl("Cursor").fg, hl("Cursor").bg}, cursorline = hl("CursorLine").bg, number = hl("LineNr").fg, current_number = hl("CursorLineNr").fg, menu_selected = {hl("PmenuSel").fg, hl("PmenuSel").bg}, menu_match = hl("PmenuMatch").fg, label = {hl("FlashLabel").fg, hl("FlashLabel").bg}, guide = hl("MiniIndentscopeSymbol").fg, hint = {hl("LspInlayHint").fg, hl("LspInlayHint").underdotted}}, {float = {hex(p.text), hex(p.panel)}, bar = {hex(p.text), hex(p.panel)}, visual = hex(p.selection), search = {hex(p.strong), hex(p.selection)}, current = {hex(p.fill_ink), hex(p.fill)}, cursor = {hex(p.fill_ink), hex(p.fill)}, cursorline = hex(p.cursorline), number = hex(p.faint), current_number = hex(p.strong), menu_selected = {hex(p.strong), hex(p.selection)}, menu_match = hex(p.keyword), label = {hex(p.fill_ink), hex(p.fill)}, guide = hex(p.guide), hint = {hex(p.faint), true}})
  return nil
end
T["roles land on the matching groups"] = _43_
local function _44_()
  local p = palette()
  local error = hl("DiagnosticError")
  local under = hl("DiagnosticUnderlineWarn")
  eq({error.fg, error.bold}, {hex(p.error), true})
  eq({under.fg, under.bold}, {hex(p.warning), true})
  eq(hl("DiagnosticHint").fg, hex(p.info))
  eq({hl("MiniDiffSignAdd").fg, hl("MiniDiffSignChange").fg, hl("MiniDiffSignDelete").fg}, {hex(p.data), hex(p.warning), hex(p.error)})
  eq({hl("DiffAdd").bg, hl("DiffChange").bg, hl("DiffText").bg, hl("DiffTextAdd").bg, hl("DiffDelete").bg}, {hex(p.added), hex(p.changed), hex(p.changed_text), hex(p.added_text), hex(p.removed)})
  eq({hl("diffRemoved").fg, hl("diffRemoved").bg}, {hex(p.error), hex(p.removed)})
  return nil
end
T["diagnostics and diffs use red, amber, and teal"] = _44_
local function _45_()
  local function _46_()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"local function greet(person)", "  return \"hi\\n\" .. person.name .. 42", "end", "greet({ name = \"Ada\" })", "print(\"done\")", "-- a comment"})
    vim.bo.filetype = "lua"
    vim.treesitter.start()
    vim.treesitter.get_parser():parse()
    return nil
  end
  child.lua_func(_46_)
  local p = palette()
  local samples = {{0, 0, "keyword", p.keyword}, {0, 15, "function", p.strong}, {0, 21, "variable.parameter", p.text}, {1, 10, "string", p.data}, {1, 13, "string.escape", p.keyword}, {1, 27, "variable.member", p.text}, {1, 35, "number", p.data}, {3, 0, "function.call", p.text}, {3, 6, "constructor", p.dim}, {4, 0, "function.builtin", p.text}, {5, 3, "comment", p.comment}}
  for _, sample in ipairs(samples) do
    local captures
    local function _47_(row, col)
      return vim.treesitter.get_captures(0, {row, col})
    end
    captures = child.lua_func(_47_, sample[1], sample[2])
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
T["real Lua captures separate definitions, calls, keywords, and data"] = _45_
local function _49_()
  local p = palette()
  local function _50_()
    local function _51_(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false}).fg
    end
    return vim.tbl_map(_51_, {"@lsp.type.function", "@lsp.type.method", "@lsp.typemod.function.declaration", "@lsp.typemod.method.definition", "@lsp.type.enumMember"})
  end
  eq(child.lua_func(_50_), {hex(p.text), hex(p.text), hex(p.strong), hex(p.strong), hex(p.data)})
  return nil
end
T["semantic tokens keep definitions distinct from calls"] = _49_
local function _52_()
  local low = {}
  for _, group in ipairs({"StatuslineDiffAdd", "StatuslineDiffChange", "StatuslineDiffDelete", "StatuslineError", "StatuslineWarn", "StatuslineModified"}) do
    local h = hl(group)
    local r = ratio(string.format("#%06x", h.fg), string.format("#%06x", h.bg))
    if (r < 4.5) then
      table.insert(low, string.format("%s %.2f", group, r))
    else
    end
  end
  eq(low, {})
  return nil
end
T["statusline accents pass WCAG AA on the bar"] = _52_
local function _54_()
  local p = palette()
  eq({note = hl("AnnotateNote").fg, overview = {hl("AnnotateOverview").fg, hl("AnnotateOverview").bold}, stale = hl("AnnotateStale").fg}, {note = hex(p.note), overview = {hex(p.note), true}, stale = hex(p.faint)})
  neq(p.note, p.comment)
  return nil
end
T["annotations have their own color, never the comment color"] = _54_
local function _55_()
  local p = palette()
  local function _56_()
    return require("config.termbg").background()
  end
  eq({terminal_background = child.lua_func(_56_), picker = hl("FzfLuaFzfNormal").bg, directory = hl("Directory").fg, normal_badge = hl("StatuslineModeNormal").bg, insert_badge = hl("StatuslineModeInsert").bg}, {terminal_background = hex(p.canvas), picker = hex(p.panel), directory = hex(p.strong), normal_badge = hex(p.strong), insert_badge = hex(p.keyword)})
  return nil
end
T["integrations repaint from the palette"] = _55_
local function _57_()
  for _, step in ipairs({{"modus-operandi", "light", 16777215}, {"redshift", "dark", 1974318}, {"modus-vivendi", "dark", 0}, {"redshift-midnight", "dark", 1250335}, {"redshift", "dark", 1974318}}) do
    child.cmd(("colorscheme " .. step[1]))
    local function _58_()
      return {vim.g.colors_name, vim.o.background, vim.api.nvim_get_hl(0, {name = "Normal"}).bg}
    end
    eq(child.lua_func(_58_), step, step[1])
  end
  return nil
end
T["switching away and back keeps the requested scheme"] = _57_
local function _59_()
  child.restart({"-u", "NONE"})
  local function _60_()
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.o.background = "light"
    vim.cmd.colorscheme("redshift")
    return nil
  end
  child.lua_func(_60_)
  local function _61_()
    return {vim.g.colors_name, vim.o.background}
  end
  eq(child.lua_func(_61_), {"redshift", "dark"})
  local function _62_()
    return vim.api.nvim_get_hl(0, {name = "Normal"}).bg
  end
  eq(child.lua_func(_62_), 1974318)
  child.cmd("colorscheme redshift-midnight")
  local function _63_()
    return {vim.g.colors_name, vim.api.nvim_get_hl(0, {name = "Normal"}).bg}
  end
  eq(child.lua_func(_63_), {"redshift-midnight", 1250335})
  local function _64_()
    return ((package.loaded["config.redshift"] == nil) and (package.loaded["config.themes.redshift.zed"] == nil) and (package.loaded["config.themes.redshift.sublime"] == nil))
  end
  eq(child.lua_func(_64_), true)
  return nil
end
T["loads on its own without plugin setup"] = _59_
return T
