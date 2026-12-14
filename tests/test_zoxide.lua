-- Generated from fnl/tests/test_zoxide.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local test = require("mini.test")
local eq = test.expect.equality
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
  local function _2_()
    return require("config.zoxide").start_in_top()
  end
  return child.lua_func(_2_)
end
local function _3_()
  local function _4_()
    local zoxide = require("config.zoxide")
    for _, name in ipairs({"pick", "jump", "setup", "top", "start_in_top"}) do
      assert((type(zoxide[name]) == "function"), name)
    end
    return nil
  end
  return child.lua_func(_4_)
end
T["zoxide is wired"] = _3_
local function _5_()
  return eq(#child.api.nvim_get_autocmds({group = "config.zoxide", event = "VimEnter"}), 1)
end
T["a VimEnter hook in the config.zoxide group lands the start directory"] = _5_
local function _6_()
  local parent = database()
  local second = add((parent .. "/path #2 | notes"))
  local first = add((parent .. "/frequent"))
  add(first)
  add(first)
  child.fn.writefile({"preview fixture"}, (second .. "/note.txt"))
  local function select_second()
    local seen = {}
    local function _7_(items, opts, choose)
      seen.items = items
      seen.prompt = opts.prompt
      seen.label = opts.format_item(items[2])
      local buf = opts.preview_item(items[2]).buf
      seen.preview = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      choose(items[2])
      seen.closed = not vim.api.nvim_buf_is_valid(buf)
      return nil
    end
    vim.ui.select = _7_
    vim.cmd.Z()
    return seen
  end
  local seen = child.lua_func(select_second)
  eq(seen.items, {first, second})
  eq(seen.label, ("path #2 | notes  " .. child.fn.fnamemodify(parent, ":~")))
  eq(seen.preview, {"note.txt"})
  eq(seen.closed, true)
  local function _8_()
    return require("config.pickers").PROMPTS.zoxide
  end
  eq(seen.prompt, child.lua_func(_8_))
  return eq(child.fn.getcwd(), second)
end
T[":Z offers directories in zoxide order and changes to the chosen path"] = _6_
local function _9_()
  child.o.columns = 80
  child.o.lines = 25
  local parent = (database() .. "/" .. string.rep("workspace-parent-segment/", 4))
  add((parent .. "alpha-important"))
  add((parent .. "beta-important"))
  child.type_keys("<Space>z")
  local function visible_3f()
    local function _10_()
      local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
      return ((vim.bo.filetype == "fzf") and screen:find("alpha-important", 1, true) and (nil ~= screen:find("beta-important", 1, true)))
    end
    return vim.wait(5000, _10_, 20)
  end
  eq(child.lua_func(visible_3f), true)
  return child.type_keys("<C-c>")
end
T["the fuzzy menu shows distinct directory names under a long common parent"] = _9_
local function _11_()
  add(database())
  local cwd = child.fn.getcwd()
  local function _12_()
    local function _13_(items, opts, choose)
      vim.g.opened = #items
      local buf = opts.preview_item(items[1]).buf
      choose(nil)
      vim.g.closed = not vim.api.nvim_buf_is_valid(buf)
      return nil
    end
    vim.ui.select = _13_
    return nil
  end
  child.lua_func(_12_)
  child.type_keys("<Space>z")
  eq(child.g.opened, 1)
  eq(child.fn.getcwd(), cwd)
  return eq(child.g.closed, true)
end
T["Space z launches the picker and cancelling leaves the directory alone"] = _11_
local function _14_()
  database()
  local notice
  local function _15_()
    local message = nil
    local function _16_()
      return error("unexpected menu")
    end
    vim.ui.select = _16_
    local function _17_(msg, level)
      message = {msg, level}
      return nil
    end
    vim.notify = _17_
    require("config.zoxide").pick()
    return message
  end
  notice = child.lua_func(_15_)
  return eq(notice, {"zoxide: no recent directories", vim.log.levels.WARN})
end
T["pick reports an empty zoxide database without opening a menu"] = _14_
local function _18_()
  local fields
  local function _19_()
    local cmd = vim.api.nvim_get_commands({}).Z
    return {cmd.nargs, cmd.desc}
  end
  fields = child.lua_func(_19_)
  return eq(fields, {"*", "Jump to a recent directory (zoxide)"})
end
T[":Z command is registered"] = _18_
local function _20_()
  local cwd = child.fn.getcwd()
  local seen
  local function _21_()
    local result = {}
    local function _22_()
      return 1
    end
    vim.fn.executable = _22_
    local function _23_(argv)
      result.args = argv
      return {}
    end
    vim.fn.systemlist = _23_
    local function _24_(msg, level)
      result.notice = {msg, level}
      return nil
    end
    vim.notify = _24_
    vim.cmd("Z parent path\\ with\\ spaces")
    return result
  end
  seen = child.lua_func(_21_)
  eq(seen.args, {"zoxide", "query", "parent", "path with spaces"})
  eq(seen.notice, {"zoxide: no match for parent path with spaces", vim.log.levels.WARN})
  return eq(child.fn.getcwd(), cwd)
end
T[":Z passes each search term to zoxide and preserves escaped spaces"] = _20_
local function _25_()
  local notices
  local function _26_()
    local messages = {}
    local function _27_()
      return 0
    end
    vim.fn.executable = _27_
    local function _28_()
      return error("unexpected query")
    end
    vim.fn.systemlist = _28_
    local function _29_(msg, level)
      return table.insert(messages, {msg, level})
    end
    vim.notify = _29_
    vim.cmd.Z()
    vim.cmd("Z project")
    assert((nil == require("config.zoxide").top()))
    return messages
  end
  notices = child.lua_func(_26_)
  local missing = {"zoxide not found on PATH", vim.log.levels.ERROR}
  return eq(notices, {missing, missing})
end
T["without zoxide both invocation forms report the missing tool and skip lookup"] = _25_
local function _30_()
  local target = add((database() .. "/project"))
  child.cmd("Z project")
  return eq(vim.uv.fs_realpath(child.fn.getcwd()), target)
end
T[":Z jumps to the best frecent match"] = _30_
local function _31_()
  local target = (database() .. "/visited")
  child.fn.mkdir(target, "p")
  child.cmd(("cd " .. child.fn.fnameescape(target)))
  local dirs = child.fn.systemlist({"zoxide", "query", "--list"})
  local function _32_(_241)
    return (vim.uv.fs_realpath(_241) == target)
  end
  return eq(vim.iter(dirs):any(_32_), true)
end
T["every :cd feeds the zoxide db (shell-hook parity)"] = _31_
local function _33_()
  local target = add((database() .. "/top"))
  add(target)
  local top
  local function _34_()
    return require("config.zoxide").top()
  end
  top = child.lua_func(_34_)
  return eq(vim.uv.fs_realpath(top), target)
end
T["top returns the highest-scored directory"] = _33_
local function _35_()
  database()
  local function _36_()
    return (nil == require("config.zoxide").top())
  end
  return eq(child.lua_func(_36_), true)
end
T["top is nil on an empty database"] = _35_
local function _37_()
  local target = add((database() .. "/project"))
  child.g.neovide = true
  eq(child.fn.argc(), 0)
  eq(start(), true)
  return eq(vim.uv.fs_realpath(child.fn.getcwd()), target)
end
T["start_in_top lands in the top directory under Neovide with no args"] = _37_
local function _38_()
  add((database() .. "/project"))
  local cwd = child.fn.getcwd()
  local function _39_()
    vim.g.neovide = nil
    return nil
  end
  child.lua_func(_39_)
  eq(start(), false)
  return eq(child.fn.getcwd(), cwd)
end
T["start_in_top leaves the cwd alone outside Neovide"] = _38_
local function _40_()
  child.restart({"-u", "init.lua", "README.md"})
  child.g.neovide = true
  local cwd = child.fn.getcwd()
  eq(child.fn.argc(), 1)
  eq(start(), false)
  return eq(child.fn.getcwd(), cwd)
end
T["start_in_top leaves the cwd alone when a file argument was given"] = _40_
return T
