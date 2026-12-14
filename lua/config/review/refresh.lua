-- Generated from fnl/config/review/refresh.fnl by make fennel. Edit the Fennel source.
local git = require("config.git")
local _local_1_ = require("config.review.git")
local fetch_snapshot = _local_1_.fetch_snapshot
local release = _local_1_.release
local github = require("config.review.github")
local state = require("config.review.state")
local check = state.check
local function check_additions(index, old, head)
  local paths = assert(index("diff", "--name-only", "--no-renames", "--diff-filter=A", "-z", old, head, "--"))
  if (paths ~= "") then
    local untracked = assert(index("ls-files", "--others", "-z"))
    local files = {}
    local dirs = {}
    for path in paths:gmatch("[^%z]+") do
      files[path] = true
      for parent in vim.fs.parents(path) do
        dirs[parent] = true
      end
    end
    for entry in untracked:gmatch("[^%z]+") do
      local path = entry:gsub("/$", "")
      local message = ("local file blocks refresh: " .. path)
      check(not (files[path] or dirs[path]), message)
      for parent in vim.fs.parents(path) do
        check(not files[parent], message)
      end
    end
    return nil
  else
    return nil
  end
end
local function replace_files(index, data, root, current, snapshot)
  local old = current.head_sha
  local head = snapshot.head_sha
  local key = tostring(current.number)
  assert(index("read-tree", old))
  assert(index("update-index", "-q", "--refresh"))
  check_additions(index, old, head)
  assert(git.sync(root, "update-ref", ("refs/nvim-review/" .. head), head))
  local function checkout(from, to)
    return index("read-tree", "-m", "-u", "--no-sparse-checkout", from, to)
  end
  local function reset(base)
    return git.sync(root, "reset", "--mixed", "--quiet", base)
  end
  local updated, update_error = checkout(old, head)
  if not updated then
    release(data, root, head)
    error(update_error, 0)
  else
  end
  local moved, reset_error = reset(snapshot.merge_base)
  local saved, save_error
  if moved then
    data.reviews[key] = vim.tbl_extend("force", current, snapshot)
    saved, save_error = pcall(state.save, data)
  else
    saved, save_error = nil, reset_error
  end
  if not saved then
    assert(checkout(head, old))
    if moved then
      assert(reset(current.merge_base))
    else
    end
    data.reviews[key] = current
    release(data, root, head)
    error(save_error, 0)
  else
  end
  return release(data, root, old)
end
local function refresh_files(data, root, current, snapshot)
  state.unchanged(root)
  state.check_worktree(data, current)
  check((git.head(root) == current.merge_base), "review has local commits; restore its merge base before refreshing")
  check(git.sync(root, "diff", "--cached", "--quiet", "--no-ext-diff", "--ignore-submodules=none", "--ita-visible-in-index", current.merge_base, "--"), "review has staged changes; unstage them before refreshing")
  local path = vim.fn.tempname()
  local function index(...)
    return git.raw(root, {GIT_INDEX_FILE = path}, ...)
  end
  local ok, err = pcall(replace_files, index, data, root, current, snapshot)
  vim.uv.fs_unlink(path)
  if not ok then
    return error(err, 0)
  else
    return nil
  end
end
local function review_buffers(root)
  local tbl_26_ = {}
  local i_27_ = 0
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local val_28_
    if (vim.api.nvim_buf_is_loaded(buf) and ("" == vim.bo[buf].buftype) and vim.startswith(vim.api.nvim_buf_get_name(buf), (root .. "/"))) then
      check(not vim.bo[buf].modified, "unsaved review buffers \226\128\148 write or discard them before refreshing")
      val_28_ = buf
    else
      val_28_ = nil
    end
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
local function refresh(data, root)
  local current = check(state.at_root(data, root), "this workspace is not a PR review")
  local snapshot = github.snapshot(data, root, current.number)
  if github.matches(current, snapshot) then
    return vim.notify(("PR #" .. current.number .. " is already up to date"))
  else
    snapshot.merge_base = vim.async.await(fetch_snapshot(root, snapshot))
    local fresh = state.read(root)
    local latest = state.at_root(fresh, root)
    check((latest and (latest.number == current.number) and github.matches(latest, current) and (latest.merge_base == current.merge_base)), "review changed while fetching; run ReviewRefresh again")
    local buffers = review_buffers(root)
    refresh_files(fresh, root, latest, snapshot)
    for _, buf in ipairs(buffers) do
      vim.cmd.checktime({args = {tostring(buf)}})
    end
    return vim.notify(("Refreshed PR #" .. latest.number .. " to " .. snapshot.head_sha:sub(1, 7)))
  end
end
return refresh
