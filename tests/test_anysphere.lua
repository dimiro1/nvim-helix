-- Generated from fnl/tests/test_anysphere.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local eq = test.expect.equality
local function restart()
  child.restart({"-u", "init.lua"})
  return child.cmd("colorscheme anysphere")
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local function hl(name)
  return child.api.nvim_get_hl(0, {name = name, link = false})
end
local function _1_()
  eq(child.o.termguicolors, true)
  eq(hl("Normal"), {fg = 14079709, bg = 1579032})
  local style = hl("Comment")
  eq({style.fg, style.italic}, {7171437, true})
  eq(hl("Visual").bg, 1455969)
  eq(hl("CurSearch").bg, 1455972)
  eq(hl("Pmenu").bg, 1907997)
  eq(hl("CursorLine").bg, 1579032)
  eq(hl("StatusLine").bg, 1907997)
  eq(hl("StatusLineNC").bg, 1907997)
  return nil
end
T["editor surfaces match the Emacs palette in a real boot"] = _1_
local function _2_()
  child.api.nvim_buf_set_lines(0, 0, -1, false, {"local function greet(person)", "  return \"hi \" .. person.name .. 42", "end", "greet({ name = \"Ada\" })", "print(\"done\")", "-- a comment"})
  child.bo.filetype = "lua"
  local function _3_()
    vim.treesitter.start()
    vim.treesitter.get_parser():parse()
    return nil
  end
  child.lua_func(_3_)
  local function capture_3f(row, col, name)
    local captures = vim.treesitter.get_captures(0, {row, col})
    local found = false
    for _, item in ipairs(captures) do
      found = (found or (item.capture == name))
    end
    return found
  end
  local samples = {{0, 0, "keyword", 8640197}, {0, 15, "function", 15708288}, {1, 10, "string", 14914780}, {1, 25, "variable.member", 11181045}, {1, 33, "number", 15452301}, {3, 0, "function.call", 15452301}, {4, 0, "function.builtin", 8573646}, {5, 3, "comment", 7171437}}
  for _, _4_ in ipairs(samples) do
    local row = _4_[1]
    local col = _4_[2]
    local name = _4_[3]
    local color = _4_[4]
    eq(child.lua_func(capture_3f, row, col, name), true, (name .. " capture missing"))
    eq(hl(("@" .. name .. ".lua")).fg, color, name)
  end
  return nil
end
T["real Lua captures distinguish declarations, calls, properties and literals"] = _2_
local function _5_()
  for _, kind in ipairs({"function", "method"}) do
    local prefix = ("@lsp.typemod." .. kind .. ".")
    local groups = {("@lsp.type." .. kind), (prefix .. "declaration"), (prefix .. "definition"), (prefix .. "defaultLibrary")}
    local _6_
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for _0, name in ipairs(groups) do
        local val_28_ = hl(name).fg
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      _6_ = tbl_26_
    end
    eq(_6_, {15452301, 15708288, 15708288, 8573646})
  end
  return nil
end
T["semantic function modifiers retain the declaration and call distinction"] = _5_
local function _8_()
  child.cmd("colorscheme oshen-day")
  child.cmd("colorscheme anysphere")
  eq(child.g.colors_name, "anysphere")
  eq(child.o.background, "dark")
  local function _9_()
    return require("config.termbg").background()
  end
  eq(child.lua_func(_9_), 1579032)
  eq(child.g.terminal_color_0, "#181818")
  eq(hl("FzfLuaFzfNormal").bg, 1907997)
  eq(hl("Directory").fg, 8897535)
  eq(hl("StatuslineModeNormal").bg, 15708288)
  eq(hl("MiniDiffOverAdd").bg, 2437166)
  eq(hl("MiniDiffOverDelete").bg, 3350303)
  eq(hl("DiagnosticVirtualTextError").fg, 15813708)
  eq(hl("DiagnosticUnderlineError").sp, 15813708)
  return nil
end
T["switching away and back restores integrations and terminal background"] = _8_
local function _10_()
  child.restart({"-u", "NONE"})
  local function _11_()
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    return nil
  end
  child.lua_func(_11_)
  child.o.background = "light"
  child.cmd("colorscheme anysphere")
  eq(child.g.colors_name, "anysphere")
  eq(child.o.background, "dark")
  eq(child.api.nvim_get_hl(0, {name = "Normal"}).bg, 1579032)
  return nil
end
T["colorscheme loads on its own without plugin setup"] = _10_
local function _12_()
  child.restart({"-u", "NONE"})
  local function _13_()
    vim.opt.runtimepath:prepend(".")
    local original = vim.g.colors_name
    local theme = require("config.themes.anysphere")
    assert((require("config.anysphere") == theme))
    assert(((theme.name == "anysphere") and (theme.background == "dark")))
    local palette = vim.tbl_extend("force", theme.palette, {teal = "#123456"})
    local groups = theme.highlights(palette)
    assert(((groups.Statement.fg == palette.teal) and (groups.Question.fg == palette.teal)))
    groups.Question.fg = "#000000"
    assert((groups.MoreMsg.fg == palette.teal))
    assert((theme.highlights(theme.palette).Question.fg == "#83d6c5"))
    assert((theme.terminal(palette)[11] == palette.teal))
    return assert((vim.g.colors_name == original))
  end
  child.lua_func(_13_)
  return nil
end
T["the original import shares a theme whose builders leave the editor untouched"] = _12_
local function _14_()
  local slots
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for i = 0, 15 do
      local val_28_ = child.g[("terminal_color_" .. i)]
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    slots = tbl_26_
  end
  eq(slots, {"#181818", "#f14c4c", "#a8cc7c", "#ebc88d", "#87c3ff", "#e394dc", "#82d2ce", "#d6d6dd", "#6d6d6d", "#f14c4c", "#83d6c5", "#efb080", "#228df2", "#aaa0fa", "#83d6c5", "#d6d6dd"})
  return nil
end
T["the terminal palette preserves all sixteen ANSI slots in order"] = _14_
local function _16_()
  local function _17_()
    vim.cmd.colorscheme("modus-operandi")
    local loads = {}
    local function _18_(ev)
      return table.insert(loads, ev.match)
    end
    vim.api.nvim_create_autocmd("ColorSchemePre", {callback = _18_})
    require("config.anysphere").apply()
    assert((#loads == 0), vim.inspect(loads))
    return assert(((vim.o.background == "dark") and (vim.g.colors_name == "anysphere")))
  end
  child.lua_func(_17_)
  return nil
end
T["direct apply from a light theme skips reloading the previous scheme"] = _16_
return T
