-- Generated from fnl/config/review/worktree.fnl by make fennel. Edit the Fennel source.
local workspaces = require("config.worktrees")
local git = require("config.git")
local _local_1_ = require("config.review.state")
local check = _local_1_.check
local save = _local_1_.save
local directory = _local_1_.directory
local unchanged = _local_1_.unchanged
local check_worktree = _local_1_.check_worktree
local at_root = _local_1_.at_root
local function branch_name(number, existing)
  local taken
  do
    local tbl_21_ = {}
    for _, name in ipairs(existing) do
      local k_22_, v_23_ = name, true
      if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
        tbl_21_[k_22_] = v_23_
      else
      end
    end
    taken = tbl_21_
  end
  local base = ("review-pr-" .. number)
  local name = base
  local n = 1
  while taken[name] do
    n = (n + 1)
    name = (base .. "-" .. n)
  end
  return name
end
local function checked_worktrunk(root)
  local wt = require("config.worktrunk")
  check(wt.check(root))
  unchanged(root)
  return wt
end
local function free_branch(root, number)
  local out = git.run(root, "for-each-ref", "--format=%(refname:lstrip=2)", "refs/heads/")
  return branch_name(number, vim.split(out, "\n", {trimempty = true}))
end
local function relocate_legacy(data, root, review)
  local legacy = (directory(data.common_dir) .. "/worktrees/pr-" .. review.number)
  if ((review.path == legacy) and (workspaces.canonical(review.path) ~= root)) then
    local worktrunk = checked_worktrunk(root)
    if not review.branch then
      local branch = free_branch(root, review.number)
      git.run(review.path, "-c", "core.hooksPath=/dev/null", "switch", "--create", branch)
      review.branch = branch
      save(data)
    else
    end
    local result, err = worktrunk.relocate(root, review.branch)
    if not result then
      error(err, 0)
    else
    end
    local entry = (result.entries and result.entries[1])
    if (entry or (type(result.skipped) ~= "table") or (#result.skipped > 0)) then
      if (not entry or (entry.branch ~= review.branch) or ("string" ~= type(entry.to))) then
        error("cannot relocate review worktree; its target may be occupied", 0)
      else
      end
      local old = review.path
      review.path = workspaces.canonical(entry.to)
      save(data)
      return check(workspaces.move_session(old, review.path))
    else
      return nil
    end
  else
    return nil
  end
end
local function create(data, root, number)
  local worktrunk = checked_worktrunk(root)
  local github = require("config.review.github")
  local _local_8_ = require("config.review.git")
  local fetch_snapshot = _local_8_.fetch_snapshot
  local snapshot = github.snapshot(data, root, number)
  local base = vim.async.await(fetch_snapshot(root, snapshot))
  unchanged(root)
  local branch = free_branch(root, number)
  local created, err = worktrunk.create(root, {branch = branch, base = snapshot.head_sha, hooks = false})
  if not created then
    error(err, 0)
  else
  end
  check(((true == created.created_branch) and (branch == created.branch)), "Worktrunk did not create an isolated review branch")
  local review = {number = number, path = workspaces.canonical(created.path), branch = branch, head_sha = snapshot.head_sha, base_sha = snapshot.base_sha, merge_base = base, ready = false}
  data.reviews[tostring(number)] = review
  save(data)
  if err then
    error(err, 0)
  else
  end
  git.run(root, "update-ref", ("refs/nvim-review/" .. snapshot.head_sha), snapshot.head_sha)
  git.run(review.path, "reset", "--mixed", "--quiet", base)
  review.ready = true
  save(data)
  return review
end
local function prepare(data, root, number)
  local existing = data.reviews[tostring(number)]
  if (existing and (1 == vim.fn.isdirectory(existing.path))) then
    check(existing.ready, ("review preparation is incomplete: " .. existing.path))
    check_worktree(data, existing)
    unchanged(root)
    relocate_legacy(data, root, existing)
    return existing
  else
    return create(data, root, number)
  end
end
local function enter(data, root, number, stack, first_visit)
  local origin
  local _13_
  do
    local t_12_ = at_root(data, root)
    if (nil ~= t_12_) then
      t_12_ = t_12_.context
    else
    end
    if (nil ~= t_12_) then
      t_12_ = t_12_.return_root
    else
    end
    _13_ = t_12_
  end
  origin = (_13_ or root)
  local review = prepare(data, root, number)
  unchanged(root)
  check(workspaces.switch(review.path, first_visit), "could not enter review workspace")
  review.context = {return_root = origin, stack = stack}
  if stack then
    data.stacks[tostring(stack)] = {current_pr = number}
  else
  end
  save(data)
  return nil
end
local function done(data, root)
  local current = at_root(data, root)
  local target
  do
    local t_17_ = current
    if (nil ~= t_17_) then
      t_17_ = t_17_.context
    else
    end
    if (nil ~= t_17_) then
      t_17_ = t_17_.return_root
    else
    end
    target = t_17_
  end
  check((target and (1 == vim.fn.isdirectory(target))), "original review workspace is unavailable")
  local worktrunk = checked_worktrunk(root)
  local _local_20_ = require("config.review.git")
  local release = _local_20_.release
  check_worktree(data, current)
  check(workspaces.switch(target), "could not return to original workspace")
  check(worktrunk.remove(target, {"--force", "--force-delete", "--delete-branch", "--no-hooks", "--yes", current.path}))
  check((nil == vim.uv.fs_lstat(current.path)), "Worktrunk did not remove the review worktree")
  data.reviews[tostring(current.number)] = nil
  save(data)
  workspaces.delete_session(current.path)
  release(data, target, current.head_sha)
  return nil
end
return {branch_name = branch_name, enter = enter, done = done}
