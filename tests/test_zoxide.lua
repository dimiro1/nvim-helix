-- Generated from fnl/tests/test_zoxide.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local test = require("mini.test")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local eventually = _local_1_.eventually
local function database()
  if (1 ~= child.fn.executable("zoxide")) then
    test.skip("zoxide not on PATH")
  else
  end
  local dir = child.fn.tempname()
  child.fn.mkdir(dir, "p")
  child.fn.setenv("_ZO_DATA_DIR", dir)
  return assert(vim.uv.fs_realpath(dir))
end
local function add(dir)
  child.fn.mkdir(dir, "p")
  child.fn.system({"zoxide", "add", dir})
  eq(child.v.shell_error, 0)
  return dir
end
local function start()
  local function _3_()
    return require("config.zoxide").start_in_top()
  end
  return child.lua_func(_3_)
end
local function _4_()
  local function _5_()
    local zoxide = require("config.zoxide")
    for _, name in ipairs({"pick", "jump", "setup", "top", "start_in_top"}) do
      assert((type(zoxide[name]) == "function"), name)
    end
    return nil
  end
  child.lua_func(_5_)
  return nil
end
T["zoxide is wired"] = _4_
local function _6_()
  eq(#child.api.nvim_get_autocmds({group = "config.zoxide", event = "VimEnter"}), 1)
  return nil
end
T["a VimEnter hook in the config.zoxide group lands the start directory"] = _6_
local function _7_()
  local parent = database()
  local second = add((parent .. "/path #2 | notes"))
  local first = add((parent .. "/frequent"))
  add(first)
  add(first)
  child.fn.writefile({"preview fixture"}, (second .. "/note.txt"))
  local function select_second()
    local seen = {}
    local function _8_(items, opts, choose)
      seen.items = items
      seen.prompt = opts.prompt
      seen.label = opts.format_item(items[2])
      local buf = opts.preview_item(items[2]).buf
      seen.preview = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      choose(items[2])
      seen.closed = not vim.api.nvim_buf_is_valid(buf)
      return nil
    end
    vim.ui.select = _8_
    vim.cmd.Z()
    return seen
  end
  local seen = child.lua_func(select_second)
  eq(seen.items, {first, second})
  eq(seen.label, ("path #2 | notes  " .. child.fn.fnamemodify(parent, ":~")))
  eq(seen.preview, {"note.txt"})
  eq(seen.closed, true)
  local function _9_()
    return require("config.pickers").PROMPTS.zoxide
  end
  eq(seen.prompt, child.lua_func(_9_))
  eq(child.fn.getcwd(), second)
  return nil
end
T[":Z offers directories in zoxide order and changes to the chosen path"] = _7_
local function _10_()
  child.o.columns = 80
  child.o.lines = 25
  local parent = (database() .. "/" .. string.rep("workspace-parent-segment/", 4))
  add((parent .. "alpha-important"))
  add((parent .. "beta-important"))
  child.type_keys("<Space>z")
  local function visible_3f()
    local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    return ((vim.bo.filetype == "fzf") and screen:find("alpha-important", 1, true) and (nil ~= screen:find("beta-important", 1, true)))
  end
  local function _11_()
    return child.lua_func(visible_3f)
  end
  eventually(_11_, true)
  child.type_keys("<C-c>")
  return nil
end
T["the fuzzy menu shows distinct directory names under a long common parent"] = _10_
local function _12_()
  add(database())
  local cwd = child.fn.getcwd()
  local function _13_()
    local function _14_(items, opts, choose)
      vim.g.opened = #items
      local buf = opts.preview_item(items[1]).buf
      choose(nil)
      vim.g.closed = not vim.api.nvim_buf_is_valid(buf)
      return nil
    end
    vim.ui.select = _14_
    return nil
  end
  child.lua_func(_13_)
  child.type_keys("<Space>z")
  eq(child.g.opened, 1)
  eq(child.fn.getcwd(), cwd)
  eq(child.g.closed, true)
  return nil
end
T["Space z launches the picker and cancelling leaves the directory alone"] = _12_
local function _15_()
  database()
  local notice
  local function _16_()
    local message = nil
    local function _17_()
      return error("unexpected menu")
    end
    vim.ui.select = _17_
    local function _18_(msg, level)
      message = {msg, level}
      return nil
    end
    vim.notify = _18_
    require("config.zoxide").pick()
    return message
  end
  notice = child.lua_func(_16_)
  eq(notice, {"zoxide: no recent directories", vim.log.levels.WARN})
  return nil
end
T["pick reports an empty zoxide database without opening a menu"] = _15_
local function _19_()
  local fields
  local function _20_()
    local cmd = vim.api.nvim_get_commands({}).Z
    return {cmd.nargs, cmd.desc}
  end
  fields = child.lua_func(_20_)
  eq(fields, {"*", "Jump to a recent directory (zoxide)"})
  return nil
end
T[":Z command is registered"] = _19_
local function _21_()
  local cwd = child.fn.getcwd()
  local seen
  local function _22_()
    local result = {}
    local function _23_()
      return 1
    end
    vim.fn.executable = _23_
    local function _24_(argv)
      result.args = argv
      return {}
    end
    vim.fn.systemlist = _24_
    local function _25_(msg, level)
      result.notice = {msg, level}
      return nil
    end
    vim.notify = _25_
    vim.cmd("Z parent path\\ with\\ spaces")
    return result
  end
  seen = child.lua_func(_22_)
  eq(seen.args, {"zoxide", "query", "parent", "path with spaces"})
  eq(seen.notice, {"zoxide: no match for parent path with spaces", vim.log.levels.WARN})
  eq(child.fn.getcwd(), cwd)
  return nil
end
T[":Z passes each search term to zoxide and preserves escaped spaces"] = _21_
local function _26_()
  local notices
  local function _27_()
    local messages = {}
    local function _28_()
      return 0
    end
    vim.fn.executable = _28_
    local function _29_()
      return error("unexpected query")
    end
    vim.fn.systemlist = _29_
    local function _30_(msg, level)
      return table.insert(messages, {msg, level})
    end
    vim.notify = _30_
    vim.cmd.Z()
    vim.cmd("Z project")
    assert((nil == require("config.zoxide").top()))
    return messages
  end
  notices = child.lua_func(_27_)
  local missing = {"zoxide not found on PATH", vim.log.levels.ERROR}
  eq(notices, {missing, missing})
  return nil
end
T["without zoxide both invocation forms report the missing tool and skip lookup"] = _26_
local function _31_()
  local target = add((database() .. "/project"))
  child.cmd("Z project")
  eq(vim.uv.fs_realpath(child.fn.getcwd()), target)
  return nil
end
T[":Z jumps to the best frecent match"] = _31_
local function _32_()
  local target = (database() .. "/visited")
  child.fn.mkdir(target, "p")
  child.cmd(("cd " .. child.fn.fnameescape(target)))
  local dirs = child.fn.systemlist({"zoxide", "query", "--list"})
  local function _33_(_241)
    return (vim.uv.fs_realpath(_241) == target)
  end
  eq(vim.iter(dirs):any(_33_), true)
  return nil
end
T["every :cd feeds the zoxide db (shell-hook parity)"] = _32_
local function _34_()
  child.restart({"--cmd", "let $XDG_STATE_HOME = tempname()", "-u", "init.lua"})
  local bin = child.fn.tempname()
  local target = (bin .. "/private-project")
  child.fn.mkdir(target, "p")
  child.fn.writefile({"#!/bin/sh", "echo private-diagnostic >&2", "exit 23"}, (bin .. "/zoxide"))
  child.fn.setfperm((bin .. "/zoxide"), "rwx------")
  child.fn.setenv("PATH", (bin .. ":" .. child.fn.getenv("PATH")))
  local function _35_()
    require("config.zoxide").setup()
    local function _36_(msg)
      return error(msg)
    end
    vim.notify = _36_
    return nil
  end
  child.lua_func(_35_)
  child.cmd(("cd " .. child.fn.fnameescape(target)))
  eq(vim.uv.fs_realpath(child.fn.getcwd()), vim.uv.fs_realpath(target))
  local lines = child.fn.readfile((child.fn.stdpath("log") .. "/zoxide.log"))
  eq(#lines, 2)
  local warning = lines[2]
  contains(warning, "[WARN]")
  contains(warning, "zoxide add failed")
  contains(warning, "code = 23")
  eq(warning:find("private-", 1, true), nil)
  return nil
end
T["a failed zoxide add logs only the status and lets :cd finish"] = _34_
local function _37_()
  local target = add((database() .. "/top"))
  add(target)
  local top
  local function _38_()
    return require("config.zoxide").top()
  end
  top = child.lua_func(_38_)
  eq(vim.uv.fs_realpath(top), target)
  return nil
end
T["top returns the highest-scored directory"] = _37_
local function _39_()
  database()
  local function _40_()
    return (nil == require("config.zoxide").top())
  end
  eq(child.lua_func(_40_), true)
  return nil
end
T["top is nil on an empty database"] = _39_
local function _41_()
  local target = add((database() .. "/project"))
  child.g.neovide = true
  eq(child.fn.argc(), 0)
  eq(start(), true)
  eq(vim.uv.fs_realpath(child.fn.getcwd()), target)
  return nil
end
T["start_in_top lands in the top directory under Neovide with no args"] = _41_
local function _42_()
  add((database() .. "/project"))
  local cwd = child.fn.getcwd()
  local function _43_()
    vim.g.neovide = nil
    return nil
  end
  child.lua_func(_43_)
  eq(start(), false)
  eq(child.fn.getcwd(), cwd)
  return nil
end
T["start_in_top leaves the cwd alone outside Neovide"] = _42_
local function _44_()
  child.restart({"-u", "init.lua", "README.md"})
  child.g.neovide = true
  local cwd = child.fn.getcwd()
  eq(child.fn.argc(), 1)
  eq(start(), false)
  eq(child.fn.getcwd(), cwd)
  return nil
end
T["start_in_top leaves the cwd alone when a file argument was given"] = _44_
return T
