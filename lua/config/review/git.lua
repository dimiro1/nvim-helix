-- Generated from fnl/config/review/git.fnl by make fennel. Edit the Fennel source.
local git = require("config.git")
local await_system = require("config.async").checked
local function resolve_origin(root)
  local function _1_()
    local opts = {cwd = root, text = true}
    local remote = git.origin(root, git.run)
    local repo = await_system({"gh", "repo", "view", remote, "--json", "nameWithOwner,url"}, opts)
    return repo.stdout
  end
  return vim.async.run("resolve-origin", _1_)
end
local function fetch_snapshot(root, snapshot)
  local function _2_()
    local head = snapshot.head_sha
    local base = snapshot.base_sha
    git.run(root, "fetch", "--no-tags", "--no-write-fetch-head", "origin", head, base)
    return git.run(root, "merge-base", base, head)
  end
  return vim.async.run("fetch-snapshot", _2_)
end
local function command(argv, cwd)
  local out = await_system(argv, {cwd = cwd, text = true})
  return vim.trim((out.stdout or ""))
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
return {resolve_origin = resolve_origin, fetch_snapshot = fetch_snapshot, command = command, run = git.run, raw = git.raw, sync = git.sync, release = release}
