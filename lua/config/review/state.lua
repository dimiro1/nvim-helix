-- Generated from fnl/config/review/state.fnl by make fennel. Edit the Fennel source.
local git = require("config.review.git")
local workspaces = require("config.worktrees")
local function check(ok, message)
  if not ok then
    error(message, 0)
  else
  end
  return ok
end
local function decode(raw)
  local ok, value = pcall(vim.json.decode, raw, {luanil = {object = true, array = true}})
  check((ok and (type(value) == "table")), "invalid JSON response")
  return value
end
local function directory(common)
  return (vim.fn.stdpath("state") .. "/reviews/" .. vim.fn.sha256(common))
end
local function common_dir(root)
  local path, err = git.sync(root, "rev-parse", "--path-format=absolute", "--git-common-dir")
  return workspaces.canonical(check(path, (err or "not in a git repository")))
end
local function read(root)
  local common = common_dir(root)
  local path = (directory(common) .. "/state.json")
  if (0 == vim.fn.filereadable(path)) then
    return {version = 1, common_dir = common, reviews = {}, stacks = {}}
  else
    local data = decode(table.concat(vim.fn.readfile(path), "\n"))
    check(((data.version == 1) and (data.common_dir == common) and (type(data.reviews) == "table") and (type(data.stacks) == "table")), ("invalid review state: " .. path))
    return data
  end
end
local function save(data)
  local dir = directory(data.common_dir)
  vim.fn.mkdir(dir, "p")
  local tmp = (dir .. "/state." .. vim.uv.os_getpid() .. ".tmp")
  check((0 == vim.fn.writefile({vim.json.encode(data)}, tmp)), "cannot write review state")
  local ok, err = vim.uv.fs_rename(tmp, (dir .. "/state.json"))
  return check(ok, (err or "cannot save review state"))
end
local function at_root(data, root)
  local path = workspaces.canonical(root)
  local found = nil
  for _, review in pairs(data.reviews) do
    found = (found or (review.ready and (workspaces.canonical(review.path) == path) and review) or nil)
  end
  return found
end
local function root()
  return workspaces.canonical(workspaces.current_root())
end
local function current()
  local path = root()
  local ok, data = pcall(read, path)
  if ok then
    return at_root(data, path), data
  else
    return nil
  end
end
local function unchanged(path)
  check((root() == path), "workspace changed while preparing the review; run the command again")
  return check((0 == #workspaces.modified_buffers()), "unsaved buffers \226\128\148 write or discard them before switching worktrees")
end
local function check_worktree(data, review)
  check((common_dir(review.path) == data.common_dir), "review worktree belongs to another repository")
  local branch = assert(git.sync(review.path, "rev-parse", "--abbrev-ref", "HEAD"))
  return check((branch == (review.branch or "HEAD")), "review worktree is now on a different branch")
end
local function remember()
  local review, data = current()
  local number
  do
    local t_4_ = review
    if (nil ~= t_4_) then
      t_4_ = t_4_.context
    else
    end
    if (nil ~= t_4_) then
      t_4_ = t_4_.stack
    else
    end
    number = t_4_
  end
  if (review and data and number) then
    data.stacks[tostring(number)] = {current_pr = review.number}
    return save(data)
  else
    return nil
  end
end
local function save_session()
  local review = current()
  if review then
    workspaces.save_session(review.path)
    return remember()
  else
    return nil
  end
end
return {check = check, decode = decode, directory = directory, read = read, save = save, at_root = at_root, root = root, current = current, unchanged = unchanged, check_worktree = check_worktree, remember = remember, save_session = save_session}
