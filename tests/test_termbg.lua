-- Generated from fnl/tests/test_termbg.fnl by make fennel. Edit the Fennel source.
local termbg = require("config.termbg")
local T, child = dofile("tests/helpers/editor.lua")
local eq = require("mini.test").expect.equality
local function _1_()
  eq(termbg.osc_set(2696482), "\27]11;#292522\27\\")
  return nil
end
T["osc_set renders an OSC 11 set-background sequence"] = _1_
local function _2_()
  eq(termbg.osc_set(1), "\27]11;#000001\27\\")
  return nil
end
T["osc_set zero-pads to six hex digits"] = _2_
local function _3_()
  eq(termbg.osc_set(nil), nil)
  return nil
end
T["osc_set is nil without a color"] = _3_
local function _4_()
  eq(termbg.osc_reset, "\27]111\27\\")
  return nil
end
T["osc_reset is OSC 111"] = _4_
local function _5_()
  local function _6_()
    return (require("config.termbg").background() ~= nil)
  end
  eq(child.lua_func(_6_), true)
  return nil
end
T["the active colorscheme defines a background to report"] = _5_
local function _7_()
  local function _8_()
    return require("config.termbg").background()
  end
  eq(child.lua_func(_8_), child.api.nvim_get_hl(0, {name = "Normal", link = false}).bg)
  return nil
end
T["background reads Normal guibg"] = _7_
local function _9_()
  local events
  do
    local tbl_21_ = {}
    for _, au in ipairs(child.api.nvim_get_autocmds({group = "config.termbg"})) do
      local k_22_, v_23_ = au.event, true
      if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
        tbl_21_[k_22_] = v_23_
      else
      end
    end
    events = tbl_21_
  end
  eq(events, {UIEnter = true, ColorScheme = true, VimResume = true, UILeave = true, VimSuspend = true})
  return nil
end
T["autocmds report on attach/scheme change/resume, reset on leave/suspend"] = _9_
local function capture(attached, action)
  local function _11_(tty)
    local captured = {}
    local uis = vim.api.nvim_list_uis
    local stdout = io.stdout
    local function detach()
      vim.api.nvim_list_uis = uis
      return nil
    end
    local function finish()
      detach()
      io.stdout = stdout
      return captured
    end
    if tty then
      local function _12_()
        return {{stdout_tty = true}}
      end
      vim.api.nvim_list_uis = _12_
    else
    end
    local function _14_(_, seq)
      return table.insert(captured, seq)
    end
    io.stdout = {write = _14_}
    _G.tty = {captured = captured, detach = detach, finish = finish, bg = require("config.termbg")}
    return nil
  end
  child.lua_func(_11_, attached)
  local ok, result = pcall(child.lua_func, action)
  local captured
  local function _15_()
    return _G.tty.finish()
  end
  captured = child.lua_func(_15_)
  assert(ok, result)
  return result, captured
end
local function _16_()
  local result, captured
  local function _17_()
    local bg = _G.tty.bg
    local captured0 = _G.tty.captured
    local expected = bg.osc_set(bg.background())
    bg.sync()
    vim.cmd.TermBackgroundToggle()
    local off = (not bg.enabled() and (vim.fn.exists("#config.termbg") == 0))
    bg.disable()
    bg.setup()
    bg.sync()
    local stayed_off = (not bg.enabled() and (#captured0 == 2))
    vim.cmd.TermBackgroundToggle()
    bg.enable()
    local count = #vim.api.nvim_get_autocmds({group = "config.termbg"})
    vim.api.nvim_exec_autocmds("ColorScheme", {group = "config.termbg"})
    bg.disable()
    return {off = off, ["stayed-off"] = stayed_off, count = count, expected = expected}
  end
  result, captured = capture(true, _17_)
  eq({result.off, result["stayed-off"], result.count}, {true, true, 5})
  eq(captured, {result.expected, termbg.osc_reset, result.expected, result.expected, termbg.osc_reset})
  return nil
end
T[":TermBackgroundToggle restores the terminal and re-enables sync immediately"] = _16_
local function _18_()
  local enabled, writes
  local function _19_()
    vim.cmd.TermBackgroundToggle()
    vim.cmd.TermBackgroundToggle()
    return _G.tty.bg.enabled()
  end
  enabled, writes = capture(false, _19_)
  eq({enabled, #writes}, {true, 0})
  return nil
end
T["toggling without a tty never writes to the RPC channel"] = _18_
local function _20_()
  local function _21_()
    local bg = require("config.termbg")
    assert((bg.sync() == nil))
    return assert((bg.reset() == nil))
  end
  child.lua_func(_21_)
  return nil
end
T["sync and reset are no-ops without a tty UI"] = _20_
local function _22_()
  local result, captured
  local function _23_()
    local bg = _G.tty.bg
    return {returned = bg.sync(), expected = bg.osc_set(bg.background())}
  end
  result, captured = capture(true, _23_)
  eq(result.returned, result.expected)
  eq(captured, {result.expected})
  return nil
end
T["sync writes the scheme background once a tty UI is attached"] = _22_
local function _24_()
  local result, captured
  local function _25_()
    vim.api.nvim_set_hl(0, "Normal", {})
    local returned = _G.tty.bg.sync()
    return {returned = returned, settled = (_G.tty.bg.reset() == nil)}
  end
  result, captured = capture(true, _25_)
  eq(result.returned, termbg.osc_reset)
  eq(captured, {termbg.osc_reset})
  eq(result.settled, true)
  return nil
end
T["sync falls back to OSC 111 when the scheme has no background"] = _24_
local function _26_()
  local result, captured
  local function _27_()
    local bg = _G.tty.bg
    bg.sync()
    _G.tty.detach()
    local returned = bg.reset()
    return {returned = returned, settled = (bg.reset() == nil)}
  end
  result, captured = capture(true, _27_)
  eq(result.returned, termbg.osc_reset)
  eq(captured[2], termbg.osc_reset)
  eq(result.settled, true)
  return nil
end
T["reset still writes OSC 111 on exit, after the UI is gone"] = _26_
local function _28_()
  local expected, captured
  local function _29_()
    vim.cmd.colorscheme("rose-pine")
    return _G.tty.bg.osc_set(_G.tty.bg.background())
  end
  expected, captured = capture(true, _29_)
  eq((#captured >= 1), true)
  eq(captured[#captured], expected)
  return nil
end
T["a colorscheme switch re-reports the new background"] = _28_
return T
