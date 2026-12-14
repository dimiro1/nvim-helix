-- Generated from fnl/config/review/git.fnl by make fennel. Edit the Fennel source.
local await_system = require("config.async").checked
local function resolve_origin(root)
  local function _1_()
    local opts = {cwd = root, text = true}
    local remote = await_system({"git", "remote", "get-url", "origin"}, opts)
    local repo = await_system({"gh", "repo", "view", vim.trim(remote.stdout), "--json", "nameWithOwner,url"}, opts)
    return repo.stdout
  end
  return vim.async.run("resolve-origin", _1_)
end
local function fetch_snapshot(root, snapshot)
  local function _2_()
    local opts = {cwd = root, text = true}
    local head = snapshot.head_sha
    local base = snapshot.base_sha
    await_system({"git", "fetch", "--no-tags", "--no-write-fetch-head", "origin", head, base}, opts)
    local merge = await_system({"git", "merge-base", base, head}, opts)
    return vim.trim(merge.stdout)
  end
  return vim.async.run("fetch-snapshot", _2_)
end
local function command(argv, cwd)
  local out = await_system(argv, {cwd = cwd, text = true})
  return vim.trim((out.stdout or ""))
end
local function run(root, ...)
  return command({"git", "-C", root, ...})
end
local function raw(root, env, ...)
  local out = vim.system({"git", "-C", root, ...}, {env = env}):wait()
  if (out.code == 0) then
    return (out.stdout or "")
  else
    local err = vim.trim((out.stderr or ""))
    local function _3_(...)
      if (err ~= "") then
        return err
      else
        return ("git " .. select(1, ...) .. " failed")
      end
    end
    return nil, _3_(...)
  end
end
local function sync(root, ...)
  local out, err = raw(root, nil, ...)
  return (out and vim.trim(out)), err
end
local function release(data, root, head)
  local used
  do
    local found = false
    for _, other in pairs(data.reviews) do
      found = (found or (other.head_sha == head))
    end
    used = found
  end
  local ref = ("refs/nvim-review/" .. head)
  if (not used and (sync(root, "rev-parse", "--verify", ref) == head)) then
    return sync(root, "update-ref", "-d", ref, head)
  else
    return nil
  end
end
return {resolve_origin = resolve_origin, fetch_snapshot = fetch_snapshot, command = command, run = run, raw = raw, sync = sync, release = release}
