-- Generated from fnl/tests/test_async.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local async = require("config.async")
local T = test.new_set()
local eq = test.expect.equality
local function _1_()
  local task
  local function _2_()
    local out = assert(async.system({"sh", "-c", "printf result; printf warning >&2; exit 7"}))
    return {out.code, out.stdout, out.stderr, vim.in_fast_event()}
  end
  task = vim.async.run(_2_)
  eq(task:completed(), false)
  eq(task:wait(5000), {7, "result", "warning", false})
  return nil
end
T["system yields and resumes on the main loop with both output streams"] = _1_
local function _3_()
  local out, err = vim.async.run(async.system, {vim.fn.tempname()}):wait(5000)
  eq(out, nil)
  eq(type(err), "string")
  local wt = require("config.worktrunk")
  local available, wt_err
  local function _4_()
    return wt.check(vim.fn.tempname())
  end
  available, wt_err = vim.async.run(_4_):wait(5000)
  eq(available, nil)
  eq(vim.startswith(wt_err, "cannot start Worktrunk:"), true)
  return nil
end
T["launch failures are distinct from nonzero exit codes"] = _3_
local function _5_()
  local function failure(script)
    local ok, err = vim.async.run(async.checked, {"sh", "-c", script}):pwait(5000)
    eq(ok, false)
    return err
  end
  eq(failure("echo unavailable >&2; exit 1"), "sh: unavailable")
  eq(failure("exit 2"), "sh: exit status 2")
  return nil
end
T["checked commands report stderr or fall back to exit status"] = _5_
local function _6_()
  local function lookup()
    local result = async.checked({"sh", "-c", "printf note >&2; exit 1"}, {}, 1)
    return {result.code, result.stdout, result.stderr}
  end
  eq(vim.async.run(lookup):wait(5000), {1, "", "note"})
  return nil
end
T["an accepted empty result still exposes the exit code and both streams"] = _6_
local function _7_()
  local cwd = vim.uv.cwd()
  local dir = (vim.fn.tempname() .. " with spaces")
  vim.fn.mkdir(dir, "p")
  local task
  local function _8_()
    return async.command({"pwd", "-P"}, dir)
  end
  task = vim.async.run(_8_)
  eq(task:wait(5000), vim.uv.fs_realpath(dir))
  eq(vim.uv.cwd(), cwd)
  return nil
end
T["command trims text in the requested directory without changing the editor cwd"] = _7_
local function _9_()
  local task = vim.async.run(async.system, {"sleep", "10"})
  task:close()
  local ok, err = task:pwait(5000)
  eq(ok, false)
  eq(err, "closed")
  return nil
end
T["closing the task interrupts its pending process"] = _9_
return T
