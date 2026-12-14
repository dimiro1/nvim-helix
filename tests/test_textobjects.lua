-- Generated from fnl/tests/test_textobjects.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local test = require("mini.test")
local eq = test.expect.equality
local function source(lang, lines)
  local function available_3f(language)
    local ok, added = pcall(vim.treesitter.language.add, language)
    return (ok and (added == true))
  end
  if not child.lua_func(available_3f, lang) then
    test.skip((lang .. " parser not installed"))
  else
  end
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = lang
  return child.api.nvim_win_set_cursor(0, {1, 0})
end
local function go_sample()
  return source("go", {"package main", "", "func alpha(count int) {", "\tx := count", "\t_ = x", "}", "", "func beta() {", "}"})
end
local function yank_at(row, col, keys)
  child.api.nvim_win_set_cursor(0, {row, col})
  child.type_keys(keys, "y")
  return child.fn.getreg("\"")
end
local syntax = test.new_set()
T["tree-sitter"] = syntax
local function _2_()
  go_sample()
  child.type_keys("]f")
  eq(child.api.nvim_win_get_cursor(0)[1], 3)
  child.type_keys("]f")
  eq(child.api.nvim_win_get_cursor(0)[1], 8)
  child.type_keys("[f")
  return eq(child.api.nvim_win_get_cursor(0)[1], 3)
end
syntax["]f jumps between function starts"] = _2_
local function _3_()
  go_sample()
  local text = yank_at(4, 2, "vif")
  eq((nil ~= text:find("x := count", 1, true)), true)
  return eq(text:find("func", 1, true), nil)
end
syntax["vif selects a function body"] = _3_
local function _4_()
  go_sample()
  local text = yank_at(4, 2, "vaf")
  return eq((nil ~= text:find("func alpha(count int)", 1, true)), true)
end
syntax["vaf selects the whole function"] = _4_
local function _5_()
  go_sample()
  return eq(yank_at(3, 12, "via"), "count int")
end
syntax["via selects an argument"] = _5_
local function _6_()
  source("lua", {"local function greet(name)", "  return name", "end"})
  local text = yank_at(2, 4, "vif")
  eq((nil ~= text:find("return name", 1, true)), true)
  return eq(text:find("function", 1, true), nil)
end
syntax["vif works in lua buffers too"] = _6_
local pair = test.new_set()
T.pairs = pair
local function selection(line, col, keys)
  child.api.nvim_set_current_line(line)
  return yank_at(1, col, keys)
end
local quoted = "local s = \"hello world\""
local function _7_()
  return eq(selection(quoted, 14, "viq"), "hello world")
end
pair["viq selects inside double quotes"] = _7_
local function _8_()
  return eq(selection(quoted, 14, "vaq"), "\"hello world\"")
end
pair["vaq includes the quote characters"] = _8_
local function _9_()
  return eq(selection("print(\"say 'hi' there\")", 12, "viq"), "hi")
end
pair["viq picks the nearest quotes of any kind"] = _9_
local function _10_()
  return eq(selection("msg := `raw text`", 8, "viq"), "raw text")
end
pair["viq matches backticks too"] = _10_
local function _11_()
  return eq(selection("local s = \"hello\"", 0, "viq"), "hello")
end
pair["viq seeks forward when the cursor is before the quotes"] = _11_
local function edit(line, col, keys)
  child.api.nvim_set_current_line(line)
  child.api.nvim_win_set_cursor(0, {1, col})
  child.type_keys(keys)
  return child.api.nvim_get_current_line()
end
local function _12_()
  return eq(edit(quoted, 14, "diq"), "local s = \"\"")
end
pair["diq works from operator-pending mode"] = _12_
local function _13_()
  eq(edit(quoted, 14, "ciq"), "local s = \"\"")
  return eq(child.fn.mode(), "i")
end
pair["ciq deletes the quote body and enters insert"] = _13_
local function _14_()
  return eq(selection("foo(bar[baz])", 9, "vim"), "baz")
end
pair["vim selects inside the closest surrounding pair"] = _14_
local function _15_()
  return eq(selection("foo(bar[baz])", 9, "vam"), "[baz]")
end
pair["vam includes the pair characters"] = _15_
local function _16_()
  return eq(selection("foo(\"baz\")", 6, "vim"), "baz")
end
pair["m treats quotes as surrounding pairs"] = _16_
local function _17_()
  return eq(edit("foo(bar[baz])", 9, "dam"), "foo(bar)")
end
pair["dam works from operator-pending mode"] = _17_
return T
