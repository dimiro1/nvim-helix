-- Generated from fnl/tests/test_terminal.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local eq = require("mini.test").expect.equality
local function toggle()
  local function _1_()
    local term = require("config.terminal")
    term.toggle()
    return term.state
  end
  return child.lua_func(_1_)
end
local function _2_()
  local first = toggle()
  local result
  local function _3_()
    local term = require("config.terminal")
    term.setup()
    term.setup()
    local hooks = vim.api.nvim_get_autocmds({group = "config.terminal", event = "TermOpen"})
    return {hooks = #hooks, state = term.state}
  end
  result = child.lua_func(_3_)
  eq(result.hooks, 1)
  eq(result.state, first)
  return eq(child.api.nvim_win_get_buf(first.win), first.buf)
end
T["repeated setup leaves one TermOpen hook and keeps the floating terminal"] = _2_
local function _4_()
  child.cmd(("edit " .. child.fn.fnameescape(child.fn.tempname())))
  local file = child.api.nvim_get_current_buf()
  child.cmd("enew")
  child.fn.jobstart({"cat"}, {term = true})
  local term = child.api.nvim_get_current_buf()
  child.cmd("stopinsert")
  child.api.nvim_feedkeys(vim.keycode("<C-o>"), "x", false)
  local function echoed_3f(buf)
    local function _5_()
      local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      return (nil ~= string.find(table.concat(lines, "\n"), "^O", 1, true))
    end
    return vim.wait(2000, _5_)
  end
  eq(child.lua_func(echoed_3f, term), true)
  eq(child.api.nvim_get_current_buf(), term)
  eq((term ~= file), true)
  return eq(child.api.nvim_get_mode().mode, "t")
end
T["Ctrl-o in a terminal goes to the program, not the jumplist"] = _4_
local function mapped_3f()
  local function _6_()
    return (1 == vim.fn.maparg("<C-o>", "n", false, true).buffer)
  end
  return child.lua_func(_6_)
end
local function _7_()
  child.cmd("terminal")
  eq(mapped_3f(), true)
  toggle()
  eq(mapped_3f(), true)
  toggle()
  child.cmd("enew")
  eq(mapped_3f(), false)
  return eq(child.fn.maparg("<C-o>", "n"), "")
end
T["every terminal gets the Ctrl-o mapping, other buffers keep the jumplist"] = _7_
local function _8_()
  local _local_9_ = toggle()
  local win = _local_9_.win
  local buf = _local_9_.buf
  eq(child.api.nvim_win_is_valid(win), true)
  eq(child.api.nvim_win_get_config(win).relative, "editor")
  return eq(child.api.nvim_get_option_value("buftype", {buf = buf}), "terminal")
end
T["toggle opens a floating terminal"] = _8_
local function _10_()
  local first = toggle()
  eq(toggle().win, nil)
  return eq(toggle().buf, first.buf)
end
T["toggle closes and reopens the same terminal"] = _10_
return T
