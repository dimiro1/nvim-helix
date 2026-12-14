-- Generated from fnl/tests/test_processes.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local T = test.new_set()
local eq = test.expect.equality
local processes = require("config.processes")
local parse = test.new_set()
T.parse_pids = parse
local function _1_()
  eq(processes.parse_pids({"123", "", "  456 ", "lsof: warning", "78a"}), {123, 456})
  return nil
end
parse["reads pids, skipping blanks and noise"] = _1_
local function _2_()
  eq(processes.parse_pids({"321", "321", "99"}), {321, 99})
  return nil
end
parse["dedups a process listening on several sockets"] = _2_
local function _3_()
  eq(processes.parse_pids({}), {})
  return nil
end
parse["handles empty input"] = _3_
local labels = test.new_set()
T.format = labels
local function _4_()
  eq(processes.format({pid = 4242, name = "node"}), "node (PID 4242)")
  return nil
end
labels["labels a process by name and pid"] = _4_
local live, child = dofile("tests/helpers/editor.lua")
T["in a live instance"] = live
local function free_port()
  local probe = assert(vim.uv.new_tcp())
  probe:bind("127.0.0.1", 0)
  local port = probe:getsockname().port
  probe:close()
  return port
end
local function start_listener(port)
  local api = require("config.processes")
  local job = vim.fn.jobstart({vim.v.progpath, "--clean", "--headless", "--listen", ("127.0.0.1:" .. port)})
  assert((job > 0))
  local pid = vim.fn.jobpid(job)
  local lookup = api.processes_on_port
  local function listeners()
    return lookup(port):wait(5000)
  end
  local function ready_3f()
    local procs = listeners()
    return ((#procs == 1) and (procs[1].pid == pid))
  end
  if not vim.wait(10000, ready_3f, 100) then
    vim.fn.jobstop(job)
    error("Test listener did not start")
  else
  end
  local signal = vim.uv.kill
  local function _6_(target, sig)
    assert(((target == pid) and (vim.fn.jobwait({job}, 0)[1] == -1)))
    return signal(target, sig)
  end
  vim.uv.kill = _6_
  local notices = {}
  local function _7_(msg)
    return table.insert(notices, msg)
  end
  vim.notify = _7_
  local function gone_3f()
    local function _8_()
      return (#listeners() == 0)
    end
    return vim.wait(10000, _8_, 100)
  end
  local function stop()
    vim.uv.kill = signal
    api.processes_on_port = lookup
    return vim.fn.jobstop(job)
  end
  _G.listener = {api = api, job = job, port = port, pid = pid, listeners = listeners, notices = notices, gone = gone_3f, stop = stop}
  return nil
end
local function with_listener(action)
  child.lua_func(start_listener, child.lua_func(free_port))
  local ok, result = pcall(child.lua_func, action)
  local function _9_()
    return _G.listener.stop()
  end
  child.lua_func(_9_)
  assert(ok, result)
  return result
end
local function _10_()
  local command
  local function _11_()
    require("config.processes").setup()
    local cmd = vim.api.nvim_get_commands({}).KillPort
    assert(cmd)
    return {nargs = cmd.nargs, desc = cmd.desc}
  end
  command = child.lua_func(_11_)
  eq(command, {nargs = "?", desc = "Kill the process listening on a TCP port"})
  return nil
end
live[":KillPort command is registered"] = _10_
local function _12_()
  local result
  local function _13_()
    local api = require("config.processes")
    local notices = {}
    local ports = {}
    local function _14_(msg, level)
      assert((level == vim.log.levels.ERROR))
      return table.insert(notices, msg)
    end
    vim.notify = _14_
    local task
    local function _15_()
      return nil
    end
    task = {on_complete = _15_}
    local function _16_(port)
      table.insert(ports, port)
      return task
    end
    api.processes_on_port = _16_
    local reply = nil
    local function _17_(_, callback)
      reply = callback
      return nil
    end
    vim.ui.input = _17_
    vim.cmd("KillPort 1")
    vim.cmd("KillPort 65536")
    assert((reply == nil))
    for _, value in ipairs({"65535", "-1", "", false}) do
      reply = nil
      vim.cmd.KillPort()
      assert(reply, "KillPort did not prompt")((value or nil))
    end
    assert((api.kill("1234") == task))
    api.kill("bad")
    return {ports, notices}
  end
  result = child.lua_func(_13_)
  eq(result, {{1, 65535, 1234}, {"invalid port: 65536", "invalid port: -1", "invalid port: bad"}})
  return nil
end
live["typed, prompted and Lua arguments share validation"] = _12_
local function _18_()
  local result
  local function _19_()
    local api = _G.listener.api
    local port = _G.listener.port
    local listeners = _G.listener.listeners
    local notices = _G.listener.notices
    local gone = _G.listener.gone
    local proc = listeners()[1]
    local confirmed = {}
    local function _20_(prompt, choices, default)
      table.insert(confirmed, {prompt, choices, default})
      return 1
    end
    vim.fn.confirm = _20_
    api.kill(port):wait(5000)
    return {proc = proc, port = port, confirmed = confirmed, notices = notices, gone = gone()}
  end
  result = with_listener(_19_)
  eq(result.proc.name, "nvim")
  local label = string.format("nvim (PID %d)", result.proc.pid)
  eq(result.confirmed, {{("Kill " .. label .. "?"), "&Yes\n&No", 2}})
  eq(result.gone, true)
  eq(result.notices, {string.format("killed %s on port %d", label, result.port)})
  return nil
end
live["kills the listener after confirmation"] = _18_
local function _21_()
  local result
  local function _22_()
    local api = _G.listener.api
    local job = _G.listener.job
    local port = _G.listener.port
    local listeners = _G.listener.listeners
    local notices = _G.listener.notices
    local function _23_()
      return 2
    end
    vim.fn.confirm = _23_
    api.kill(port):wait(5000)
    return {listening = (#listeners() == 1), running = (vim.fn.jobwait({job}, 0)[1] == -1), count = #notices}
  end
  result = with_listener(_22_)
  eq(result, {listening = true, running = true, count = 0})
  return nil
end
live["declining the confirmation leaves it running"] = _21_
local function _24_()
  local result
  local function _25_()
    local api = _G.listener.api
    local pid = _G.listener.pid
    local port = _G.listener.port
    local notices = _G.listener.notices
    local gone = _G.listener.gone
    local function _26_()
      local function _27_()
        return {{pid = pid, name = "first"}, {pid = pid, name = "second"}}
      end
      return vim.async.run(_27_)
    end
    api.processes_on_port = _26_
    local offered = nil
    local prompt = nil
    local function _28_(items, opts, on_choice)
      offered = vim.tbl_map(opts.format_item, items)
      prompt = opts.prompt
      return on_choice(items[2])
    end
    vim.ui.select = _28_
    local function _29_()
      return 1
    end
    vim.fn.confirm = _29_
    api.kill(port):wait(5000)
    return {pid = pid, port = port, offered = offered, prompt = prompt, notices = notices, gone = gone()}
  end
  result = with_listener(_25_)
  eq(result.offered, {string.format("first (PID %d)", result.pid), string.format("second (PID %d)", result.pid)})
  eq(result.prompt, string.format("port %d> ", result.port))
  eq(result.gone, true)
  eq(result.notices, {string.format("killed second (PID %d) on port %d", result.pid, result.port)})
  return nil
end
live["several listeners go through vim.ui.select"] = _24_
local function record_notices()
  _G.notices = {}
  local function _30_(msg, level)
    return table.insert(_G.notices, {msg = msg, level = level})
  end
  vim.notify = _30_
  return nil
end
local function _31_()
  child.lua_func(record_notices)
  local port = child.lua_func(free_port)
  local notices
  local function _32_(number)
    local api = require("config.processes")
    api.kill(number):wait(5000)
    return _G.notices
  end
  notices = child.lua_func(_32_, port)
  eq(notices, {{msg = string.format("no process listening on port %d", port), level = vim.log.levels.WARN}})
  return nil
end
live["reports when nothing listens on the port"] = _31_
local function _33_()
  child.lua_func(record_notices)
  local args = {"teapot", "0", "70000", "30.5"}
  local notices
  local function _34_(ports)
    local api = require("config.processes")
    for _, raw in ipairs(ports) do
      api.kill(raw)
    end
    return _G.notices
  end
  notices = child.lua_func(_34_, args)
  local function _35_()
    local tbl_26_ = {}
    local i_27_ = 0
    for _, raw in ipairs(args) do
      local val_28_ = {msg = ("invalid port: " .. raw), level = vim.log.levels.ERROR}
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
  eq(notices, _35_())
  return nil
end
live["rejects invalid ports"] = _33_
local function _37_()
  local port = child.lua_func(free_port)
  local result
  local function _38_(number)
    local notices = {}
    local function _39_(msg)
      return table.insert(notices, msg)
    end
    vim.notify = _39_
    vim.cmd(("KillPort " .. number))
    local prompt = nil
    local function _40_(opts, on_confirm)
      prompt = opts.prompt
      return on_confirm(tostring(number))
    end
    vim.ui.input = _40_
    vim.cmd("KillPort")
    local function _41_(_, on_confirm)
      return on_confirm(nil)
    end
    vim.ui.input = _41_
    vim.cmd("KillPort")
    local function _42_()
      return (#notices == 2)
    end
    assert(vim.wait(5000, _42_, 10))
    return {prompt = prompt, notices = notices}
  end
  result = child.lua_func(_38_, port)
  local expected = string.format("no process listening on port %d", port)
  eq(result.notices, {expected, expected})
  eq(result.prompt, "Kill port: ")
  return nil
end
live[":KillPort takes the port as argument or prompts"] = _37_
return T
