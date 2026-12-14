-- Generated from fnl/scripts/test_review_live.fnl by make fennel. Edit the Fennel source.
local repo = vim.env.NVIM_REVIEW_TEST_REPO
local stack = tonumber(vim.env.NVIM_REVIEW_TEST_STACK)
local expected = vim.split((vim.env.NVIM_REVIEW_TEST_PRS or ""), ",", {trimempty = true})
local function fail(message)
  io.stderr:write((tostring(message) .. "\n"))
  return vim.cmd("cquit 1")
end
if (not repo or not stack or (0 == #expected)) then
  fail(("Set NVIM_REVIEW_TEST_REPO=owner/repo, NVIM_REVIEW_TEST_STACK, and " .. "NVIM_REVIEW_TEST_PRS (open PR numbers in known bottom-to-top order)."))
else
end
local review = require("config.review")
local state = require("config.review.state")
local git = require("config.git")
local workspaces = require("config.worktrees")
local wt = require("config.worktrunk")
local initial = assert(vim.uv.cwd())
local root = vim.fn.tempname()
local notify = vim.notify
local workspace_visit = workspaces.on_first_visit
local review_visit = review.on_first_visit
local failures = {}
local function capture_notice(message, level)
  if (level == vim.log.levels.ERROR) then
    table.insert(failures, message)
  else
  end
  return notify(message, level)
end
local function execute(cmd)
  failures = {}
  vim.cmd(cmd)
  local function _3_()
    return not review.busy
  end
  assert(vim.wait(60000, _3_, 10), "review command timed out")
  return assert((0 == #failures), table.concat(failures, "\n"))
end
local function verify()
  local cloned = vim.system({"gh", "repo", "clone", repo, root, "--", "--quiet", "--single-branch"}, {text = true}):wait(60000)
  assert((0 == cloned.code), cloned.stderr)
  vim.cmd.cd(root)
  execute(("ReviewStack " .. stack .. " " .. assert(tonumber(expected[1]))))
  for i, number in ipairs(expected) do
    if (i > 1) then
      execute("ReviewStackNext")
    else
    end
    local current = assert(review.current(), "not in a review workspace")
    assert((current.number == tonumber(number)), ("unexpected stack order at position " .. i))
    assert((assert(git.head(current.path)) == current.merge_base), "HEAD is not the merge base")
  end
  execute("ReviewStackNext")
  assert((review.current().number == tonumber(expected[#expected])), "expected the end of the stack")
  execute("ReviewDone")
  return assert((workspaces.canonical(assert(vim.uv.cwd())) == workspaces.canonical(root)), "return workspace mismatch")
end
local function cleanup()
  vim.cmd("silent! %bdelete!")
  vim.cmd.cd(initial)
  if vim.uv.fs_stat((root .. "/.git")) then
    local data = state.read(root)
    for _, item in pairs(data.reviews) do
      if vim.uv.fs_stat(item.path) then
        state.check_worktree(data, item)
        local args = {"--force", "--force-delete", "--delete-branch", "--no-hooks", "--yes", item.path}
        local function _5_()
          return wt.remove(root, args)
        end
        assert(vim.async.run(_5_):wait(60000))
      else
      end
      workspaces.delete_session(item.path)
    end
    vim.fn.delete(state.directory(data.common_dir), "rf")
  else
  end
  workspaces.delete_session(root)
  return vim.fn.delete(root, "rf")
end
vim.notify = capture_notice
local function _8_()
  return nil
end
workspaces.on_first_visit = _8_
local function _9_()
  return nil
end
review.on_first_visit = _9_
local ok, err = xpcall(verify, debug.traceback)
local cleaned, cleanup_err = xpcall(cleanup, debug.traceback)
vim.notify = notify
workspaces.on_first_visit = workspace_visit
review.on_first_visit = review_visit
if not cleaned then
  local _10_
  if ok then
    _10_ = ""
  else
    _10_ = (err .. "\n")
  end
  return fail((_10_ .. "Cleanup failed for " .. root .. ": " .. cleanup_err))
elseif not ok then
  return fail(err)
else
  print(("Live stack review passed against " .. repo .. " stack " .. stack))
  return vim.cmd("qall!")
end
