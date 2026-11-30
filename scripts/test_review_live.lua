-- Explicit, read-only GitHub smoke test. Routine tests use API fixtures.
local repo = vim.env.NVIM_REVIEW_TEST_REPO
local stack = tonumber(vim.env.NVIM_REVIEW_TEST_STACK)
local expected = vim.split(vim.env.NVIM_REVIEW_TEST_PRS or '', ',', { trimempty = true })
if not repo or not stack or #expected == 0 then
  io.stderr:write('Set NVIM_REVIEW_TEST_REPO=owner/repo, NVIM_REVIEW_TEST_STACK, and '
    .. 'NVIM_REVIEW_TEST_PRS (open PR numbers in known bottom-to-top order).\n')
  vim.cmd('cquit 1')
  return
end

local root = vim.fn.tempname()
local review = require('config.review')
local workspaces = require('config.worktrees')
local initial = assert(vim.uv.cwd())
local state_dir
local failures = {}
local notify = vim.notify
local function capture_notice(message, level)
  if level == vim.log.levels.ERROR then failures[#failures + 1] = message end
  notify(message, level)
end
vim.notify = capture_notice
local function first_visit() end

local function execute(cmd)
  failures = {}
  vim.cmd(cmd)
  assert(vim.wait(60000, function() return not review.busy end, 10), 'review command timed out')
  assert(#failures == 0, table.concat(failures, '\n'))
end

local ok, err = xpcall(function()
  local cloned = vim.system({ 'gh', 'repo', 'clone', repo, root, '--', '--quiet', '--single-branch' },
    { text = true }):wait(60000)
  assert(cloned.code == 0, cloned.stderr)
  local common = assert(vim.uv.fs_realpath(root .. '/.git'))
  state_dir = vim.fn.stdpath('state') .. '/reviews/' .. vim.fn.sha256(common)
  -- A smoke test controls its initial layout instead of opening a picker.
  workspaces.on_first_visit = first_visit
  vim.cmd.cd(root)
  execute('ReviewStack ' .. stack .. ' ' .. assert(tonumber(expected[1])))
  for i, number in ipairs(expected) do
    if i > 1 then execute('ReviewStackNext') end
    local current = assert(review.current(), 'not in a review workspace')
    assert(current.number == tonumber(number), 'unexpected stack order at position ' .. i)
    local head = vim.system({ 'git', '-C', current.path, 'rev-parse', 'HEAD' }, { text = true }):wait()
    assert(head.code == 0 and vim.trim(head.stdout) == current.merge_base, 'HEAD is not the merge base')
  end
  execute('ReviewStackNext')
  assert(review.current().number == tonumber(expected[#expected]), 'expected the end of the stack')
  execute('ReviewDone')
  assert(workspaces.canonical(assert(vim.uv.cwd())) == workspaces.canonical(root), 'return workspace mismatch')
end, debug.traceback)

-- All local paths belong to this throwaway clone. GitHub is never modified.
vim.cmd('silent! %bdelete!')
vim.cmd.cd(initial)
if state_dir then
  local path = state_dir .. '/state.json'
  if vim.fn.filereadable(path) == 1 then
    local data = vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
    for _, item in pairs(data.reviews) do
      vim.system({ 'wt', '-C', root, 'remove', '--foreground', '--force', '--force-delete',
        '--delete-branch', '--no-hooks', '--yes', item.path }, { text = true }):wait()
      vim.fn.delete(workspaces.session_file(item.path))
    end
  end
  vim.fn.delete(state_dir, 'rf')
end
vim.fn.delete(workspaces.session_file(root))
vim.fn.delete(root, 'rf')
vim.notify = notify
if ok then
  print('Live stack review passed against ' .. repo .. ' stack ' .. stack)
  vim.cmd('qall!')
else
  io.stderr:write(tostring(err) .. '\n')
  vim.cmd('cquit 1')
end
