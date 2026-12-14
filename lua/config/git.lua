-- Generated from fnl/config/git.fnl by make fennel. Edit the Fennel source.
local async = require("config.async")
local function run(root, ...)
  local out = async.checked({"git", ...}, {cwd = root, text = true})
  return vim.trim((out.stdout or ""))
end
local function execute(root, _1_, ...)
  local env = _1_.env
  local stdin = _1_.stdin
  local timeout = _1_.timeout
  local ok, process = pcall(vim.system, {"git", ...}, {cwd = root, env = env, stdin = stdin})
  if not ok then
    return nil, tostring(process)
  else
    local out = process:wait(timeout)
    if ((out.code == 0) and ((out.signal or 0) == 0)) then
      return (out.stdout or "")
    else
      local err = vim.trim((out.stderr or ""))
      local function _2_(...)
        if ("" ~= err) then
          return err
        else
          return ("git " .. select(1, ...) .. " failed")
        end
      end
      return nil, _2_(...)
    end
  end
end
local function raw(root, env, ...)
  return execute(root, {env = env}, ...)
end
local function sync(root, ...)
  local out, err = raw(root, nil, ...)
  return (out and vim.trim(out)), err
end
local function origin(root, query)
  return (query or sync)(root, "remote", "get-url", "origin")
end
local function head(root)
  return sync(root, "rev-parse", "HEAD")
end
local function dirty_3f(root, path)
  local status = sync(root, "--literal-pathspecs", "status", "--porcelain", "--", path)
  return ((status ~= nil) and (status ~= ""))
end
local function ignored(dir, names)
  if (0 == #names) then
    return {}
  else
    local stdin = (table.concat(names, "\0") .. "\0")
    local ignored0 = execute(dir, {stdin = stdin}, "check-ignore", "--stdin", "-z")
    local tbl_21_ = {}
    for name in string.gmatch((ignored0 or ""), "[^%z]+") do
      local k_22_, v_23_ = name, true
      if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
        tbl_21_[k_22_] = v_23_
      else
      end
    end
    return tbl_21_
  end
end
local function parse_head(content)
  if content then
    return (content:match("^ref: refs/heads/(%S+)") or (content:match("^%x+") and content:sub(1, 7)))
  else
    return nil
  end
end
local function first_line(path)
  local case_8_, case_9_ = pcall(vim.fn.readfile, path, "", 1)
  if ((case_8_ == true) and ((_G.type(case_9_) == "table") and (nil ~= case_9_[1]))) then
    local line = case_9_[1]
    return line
  else
    return nil
  end
end
local function branch(root)
  local marker = vim.fs.joinpath(root, ".git")
  local dir
  if (1 == vim.fn.isdirectory(marker)) then
    dir = marker
  else
    local path = string.match((first_line(marker) or ""), "^gitdir: (.+)$")
    if path then
      if (vim.startswith(path, "/") or path:match("^%a:[/\\]")) then
        dir = path
      else
        dir = vim.fs.joinpath(root, path)
      end
    else
      dir = nil
    end
  end
  if dir then
    return parse_head(first_line(vim.fs.joinpath(dir, "HEAD")))
  else
    return nil
  end
end
local function registry(raw0)
  local primary = nil
  local entries
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for record in vim.gsplit(raw0, "\0\0", {plain = true, trimempty = true}) do
      local val_28_
      do
        local path = record:match("^worktree ([^%z]+)")
        primary = (primary or path)
        if (path and not record:find("\0bare", 1, true) and not record:find("\0prunable", 1, true) and (1 == vim.fn.isdirectory(path))) then
          val_28_ = {path = path, branch = record:match("%zbranch refs/heads/([^%z]+)")}
        else
          val_28_ = nil
        end
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    entries = tbl_26_
  end
  return entries, primary
end
local function checkouts(root, timeout)
  local out = execute(root, {timeout = timeout}, "worktree", "list", "--porcelain", "-z")
  if out then
    return registry(out)
  else
    return nil
  end
end
return {run = run, raw = raw, sync = sync, origin = origin, head = head, dirty = dirty_3f, ignored = ignored, parse_head = parse_head, branch = branch, checkouts = checkouts}
