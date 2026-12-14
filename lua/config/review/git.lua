-- Generated from fnl/config/review/git.fnl by make fennel. Edit the Fennel source.
local git = require("config.git")
local function fetch_snapshot(root, snapshot)
  local function _1_()
    local head = snapshot.head_sha
    local base = snapshot.base_sha
    git.run(root, "fetch", "--no-tags", "--no-write-fetch-head", "origin", head, base)
    return git.run(root, "merge-base", base, head)
  end
  return vim.async.run("fetch-snapshot", _1_)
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
  if (not used and (git.sync(root, "rev-parse", "--verify", ref) == head)) then
    return git.sync(root, "update-ref", "-d", ref, head)
  else
    return nil
  end
end
local function resolve_origin(root)
  return require("config.github").resolve_origin(root)
end
local function command(...)
  return require("config.async").command(...)
end
return {fetch_snapshot = fetch_snapshot, release = release, resolve_origin = resolve_origin, command = command, run = git.run, raw = git.raw, sync = git.sync}
