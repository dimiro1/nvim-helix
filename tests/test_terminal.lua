-- Generated from fnl/tests/test_terminal.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local neq = _local_1_.neq
local eventually = _local_1_.eventually
local function toggle()
  local function _2_()
    local term = require("config.terminal")
    term.toggle()
    return term.state
  end
  return child.lua_func(_2_)
end
local function _3_()
  local first = toggle()
  local result
  local function _4_()
    local term = require("config.terminal")
    term.setup()
    term.setup()
    local hooks = vim.api.nvim_get_autocmds({group = "config.terminal", event = "TermOpen"})
    return {hooks = #hooks, state = term.state}
  end
  result = child.lua_func(_4_)
  eq(result.hooks, 1)
  eq(result.state, first)
  eq(child.api.nvim_win_get_buf(first.win), first.buf)
  return nil
end
T["repeated setup leaves one TermOpen hook and keeps the floating terminal"] = _3_
local function _5_()
  child.cmd(("edit " .. child.fn.fnameescape(child.fn.tempname())))
  local file = child.api.nvim_get_current_buf()
  child.cmd("enew")
  child.fn.jobstart({"cat"}, {term = true})
  local term = child.api.nvim_get_current_buf()
  child.cmd("stopinsert")
  child.api.nvim_feedkeys(vim.keycode("<C-o>"), "x", false)
  local function echoed_3f(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    return (nil ~= string.find(table.concat(lines, "\n"), "^O", 1, true))
  end
  local function _6_()
    return child.lua_func(echoed_3f, term)
  end
  eventually(_6_, true, 2000)
  eq(child.api.nvim_get_current_buf(), term)
  neq(term, file)
  eq(child.api.nvim_get_mode().mode, "t")
  return nil
end
T["Ctrl-o in a terminal goes to the program, not the jumplist"] = _5_
local function mapped_3f()
  local function _7_()
    return (1 == vim.fn.maparg("<C-o>", "n", false, true).buffer)
  end
  return child.lua_func(_7_)
end
local function _8_()
  child.cmd("terminal")
  eq(mapped_3f(), true)
  toggle()
  eq(mapped_3f(), true)
  toggle()
  child.cmd("enew")
  eq(mapped_3f(), false)
  eq(child.fn.maparg("<C-o>", "n"), "")
  return nil
end
T["every terminal gets the Ctrl-o mapping, other buffers keep the jumplist"] = _8_
local function _9_()
  local _local_10_ = toggle()
  local win = _local_10_.win
  local buf = _local_10_.buf
  eq(child.api.nvim_win_is_valid(win), true)
  eq(child.api.nvim_win_get_config(win).relative, "editor")
  eq(child.api.nvim_get_option_value("buftype", {buf = buf}), "terminal")
  return nil
end
T["toggle opens a floating terminal"] = _9_
local function _11_()
  local first = toggle()
  eq(toggle().win, nil)
  eq(toggle().buf, first.buf)
  return nil
end
T["toggle closes and reopens the same terminal"] = _11_
return T
