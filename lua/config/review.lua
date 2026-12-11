-- Local PR reviews: preserve the PR's files while moving HEAD/index to its
-- merge base. GitHub owns stack membership/order; worktrees owns sessions.
local M = { busy = false }
local workspaces = require('config.worktrees')
local worktrunk = require('config.worktrunk')

M.stack_query = [[query($id: ID!, $after: String) {
  node(id: $id) {
    ... on PullRequestStack {
      number size
      entries(first: 100, after: $after) {
        nodes { position pullRequest { number state } }
        pageInfo { hasNextPage endCursor }
      }
    }
  }
}]]

local function check(ok, message)
  if not ok then error(message, 0) end
  return ok
end

local function integer(n)
  return type(n) == 'number' and n > 0 and n % 1 == 0
end

local function decode(raw)
  local ok, value = pcall(vim.json.decode, raw, { luanil = { object = true, array = true } })
  check(ok and type(value) == 'table', 'invalid JSON response')
  return value
end

local function git_sync_with_env(root, env, ...)
  local out = vim.system({ 'git', '-C', root, ... }, { env = env }):wait()
  if out.code == 0 then return out.stdout or '' end
  local err = vim.trim(out.stderr or '')
  return nil, err ~= '' and err or 'git ' .. select(1, ...) .. ' failed'
end

local function git_sync(root, ...)
  local out, err = git_sync_with_env(root, nil, ...)
  return out and vim.trim(out), err
end

-- Network commands yield inside a review task so editing stays responsive.
---@async
local function command(argv, cwd)
  ---@type vim.SystemCompleted?
  local result
  vim.async.await(function(done)
    local process = vim.system(argv, { cwd = cwd, text = true }, vim.schedule_wrap(function(out)
      result = out
      done()
    end))
    return process --[[@as vim.async.Closable]]
  end)
  local out = assert(result)
  check(out.code == 0, argv[1] .. ': ' .. vim.trim(out.stderr or 'command failed'))
  return vim.trim(out.stdout or '')
end

local function git(root, ...)
  return command({ 'git', '-C', root, ... })
end

local function directory(common)
  return vim.fn.stdpath('state') .. '/reviews/' .. vim.fn.sha256(common)
end

local function read(root)
  local common, err = git_sync(root, 'rev-parse', '--path-format=absolute', '--git-common-dir')
  if not common then error(err or 'not in a git repository', 0) end
  common = workspaces.canonical(common)
  local path = directory(common) .. '/state.json'
  if vim.fn.filereadable(path) == 0 then
    return { version = 1, common_dir = common, reviews = {}, stacks = {} }
  end
  local data = decode(table.concat(vim.fn.readfile(path), '\n'))
  check(data.version == 1 and data.common_dir == common
    and type(data.reviews) == 'table' and type(data.stacks) == 'table',
    'invalid review state: ' .. path)
  return data
end

local function save(data)
  local dir = directory(data.common_dir)
  vim.fn.mkdir(dir, 'p')
  local tmp = dir .. '/state.' .. vim.uv.os_getpid() .. '.tmp'
  check(vim.fn.writefile({ vim.json.encode(data) }, tmp) == 0, 'cannot write review state')
  local ok, err = vim.uv.fs_rename(tmp, dir .. '/state.json')
  check(ok, err or 'cannot save review state')
end

local function at_root(data, root)
  root = workspaces.canonical(root)
  for _, review in pairs(data.reviews) do
    if review.ready and workspaces.canonical(review.path) == root then return review end
  end
end

-- Review identity is available without gh, including after an editor restart.
function M.current()
  local root = workspaces.canonical(workspaces.current_root())
  local ok, data = pcall(read, root)
  if ok then return at_root(data, root), data end
end

function M.open()
  local current, data = M.current()
  if not current then
    return vim.notify('review: this workspace is not a PR review', vim.log.levels.ERROR)
  end
  local repo = data.github
  if not repo or type(repo.host) ~= 'string' or type(repo.name) ~= 'string' then
    return vim.notify('review: GitHub repository metadata is unavailable', vim.log.levels.ERROR)
  end
  local url = 'https://' .. repo.host .. '/' .. repo.name .. '/pull/' .. current.number
  local _, err = vim.ui.open(url)
  if err then vim.notify('review: cannot open pull request: ' .. err, vim.log.levels.ERROR) end
end

-- Canonicalize raw GraphQL entries. Positions apply before closed/merged PRs
-- are skipped; PR numbers and the order of pages never imply stack order.
function M.order_entries(nodes, size)
  check(type(size) == 'number' and size >= 0 and size % 1 == 0
    and type(nodes) == 'table' and #nodes == size, 'incomplete stack response')
  local ordered, numbers = {}, {}
  for _, entry in ipairs(nodes) do
    local pr = entry.pullRequest
    check(integer(entry.position) and entry.position <= size and not ordered[entry.position],
      'invalid or duplicate stack position')
    check(type(pr) == 'table' and integer(pr.number) and not numbers[pr.number],
      'missing or duplicate PR in stack')
    check(pr.state == 'OPEN' or pr.state == 'CLOSED' or pr.state == 'MERGED', 'invalid PR state')
    ordered[entry.position] = { number = pr.number, state = pr.state }
    numbers[pr.number] = true
  end
  return ordered
end

function M.starting_pr(entries, requested, saved)
  local wanted = requested or saved
  ---@type integer?
  local start = 1
  if wanted then
    start = nil
    for i, pr in ipairs(entries) do
      if pr.number == wanted then start = i; break end
    end
    check(start, 'PR #' .. wanted .. ' does not belong to this stack; choose a starting PR')
    if requested then check(entries[assert(start)].state == 'OPEN', 'starting PR is not open') end
  end
  for i = assert(start), #entries do
    if entries[i].state == 'OPEN' then return entries[i].number end
  end
end

---Find the nearest open PR before or after the current one, in stack order.
---@param entries { number: integer, state: string }[] Stack entries from `order_entries`.
---@param current integer PR being reviewed.
---@param step 1|-1 1 for the next PR, -1 for the previous one.
---@return integer? number Nil when no open PR remains in that direction.
function M.adjacent_pr(entries, current, step)
  local at
  for i, pr in ipairs(entries) do
    if pr.number == current then at = i; break end
  end
  check(at, 'current PR no longer belongs to this stack; choose a starting PR')
  local i = at + step
  while entries[i] do
    if entries[i].state == 'OPEN' then return entries[i].number end
    i = i + step
  end
end

local function repository(data, root)
  if data.github then return data.github end
  local remote = git(root, 'remote', 'get-url', 'origin')
  -- Give gh the origin explicitly: its default repo may be a fork's upstream.
  local repo = decode(command({ 'gh', 'repo', 'view', remote, '--json', 'nameWithOwner,url' }, root))
  local host = type(repo.url) == 'string' and repo.url:match('^https?://([^/]+)')
  check(host and type(repo.nameWithOwner) == 'string'
    and repo.nameWithOwner:match('^[%w_.-]+/[%w_.-]+$'), 'invalid GitHub repository response')
  data.github = { host = host, name = repo.nameWithOwner }
  return data.github
end

local function api(repo, endpoint, root, ...)
  return decode(command({ 'gh', 'api', '--hostname', repo.host,
    '-H', 'Accept: application/vnd.github+json', '-H', 'X-GitHub-Api-Version: 2026-03-10',
    'repos/' .. repo.name .. '/' .. endpoint, ... }, root))
end

local function stack(data, root, number)
  local repo = repository(data, root)
  local info = api(repo, 'stacks/' .. number, root)
  check(info.number == number and type(info.node_id) == 'string', 'invalid stack response')
  local nodes, seen, cursor, size = {}, {}, nil, nil
  repeat
    local argv = { 'gh', 'api', '--hostname', repo.host, 'graphql',
      '-f', 'query=' .. M.stack_query, '-f', 'id=' .. info.node_id }
    if cursor then vim.list_extend(argv, { '-f', 'after=' .. cursor }) end
    local page = decode(command(argv, root))
    check(not page.errors, 'GitHub GraphQL returned errors')
    local value = page.data and page.data.node
    check(type(value) == 'table' and value.number == number and type(value.entries) == 'table',
      'invalid stack entries response')
    check(not size or size == value.size, 'stack changed while fetching; retry the command')
    size = value.size
    check(type(value.entries.nodes) == 'table', 'missing stack entries')
    vim.list_extend(nodes, value.entries.nodes)
    local paging = value.entries.pageInfo
    check(type(paging) == 'table' and type(paging.hasNextPage) == 'boolean', 'invalid stack pagination')
    cursor = paging.hasNextPage and paging.endCursor or nil
    if paging.hasNextPage then
      check(type(cursor) == 'string' and cursor ~= '' and not seen[cursor], 'invalid stack cursor')
      seen[assert(cursor)] = true
    end
  until not cursor
  return M.order_entries(nodes, size)
end

local function unchanged(root)
  check(workspaces.canonical(workspaces.current_root()) == root,
    'workspace changed while preparing the review; run the command again')
  check(#workspaces.modified_buffers() == 0,
    'unsaved buffers — write or discard them before switching worktrees')
end

local function sha(value)
  return type(value) == 'string' and (#value == 40 or #value == 64) and value:match('^%x+$')
end

local function check_worktree(data, review)
  local common = assert(git_sync(review.path, 'rev-parse', '--path-format=absolute', '--git-common-dir'))
  check(workspaces.canonical(common) == data.common_dir, 'review worktree belongs to another repository')
  local branch = assert(git_sync(review.path, 'rev-parse', '--abbrev-ref', 'HEAD'))
  check(branch == (review.branch or 'HEAD'), 'review worktree is now on a different branch')
end

local function pr_snapshot(data, root, number)
  local repo = repository(data, root)
  local pr = api(repo, 'pulls/' .. number, root)
  check(pr.number == number and type(pr.head) == 'table' and type(pr.base) == 'table'
    and sha(pr.head.sha) and sha(pr.base.sha), 'invalid PR response')
  return { head_sha = pr.head.sha, base_sha = pr.base.sha }
end

local function matches_snapshot(review, snapshot)
  return review.head_sha == snapshot.head_sha and review.base_sha == snapshot.base_sha
end

local function fetch_snapshot(root, snapshot)
  -- Fetch immutable commits, so a concurrent push cannot change the snapshot
  -- between metadata lookup and worktree creation. This also works for forks.
  git(root, 'fetch', '--no-tags', '--no-write-fetch-head', 'origin', snapshot.head_sha, snapshot.base_sha)
  return git(root, 'merge-base', snapshot.base_sha, snapshot.head_sha)
end

---Name the review branch for a PR, suffixing it when a local branch already
---uses the name, so a review never adopts or clobbers someone's branch.
---@param number integer PR number.
---@param existing string[] Local branch names.
---@return string
function M.branch_name(number, existing)
  local taken = {}
  for _, name in ipairs(existing) do taken[name] = true end
  local base = 'review-pr-' .. number
  local name, n = base, 1
  while taken[name] do
    n = n + 1
    name = base .. '-' .. n
  end
  return name
end

local function free_branch(root, number)
  local out = git(root, 'for-each-ref', '--format=%(refname:lstrip=2)', 'refs/heads/')
  return M.branch_name(number, vim.split(out, '\n', { trimempty = true }))
end

local function release_head(data, root, head)
  for _, other in pairs(data.reviews) do
    if other.head_sha == head then return end
  end
  local ref = 'refs/nvim-review/' .. head
  if git_sync(root, 'rev-parse', '--verify', ref) == head then
    git_sync(root, 'update-ref', '-d', ref, head)
  end
end

local function relocate_legacy(data, root, review)
  local legacy = directory(data.common_dir) .. '/worktrees/pr-' .. review.number
  if review.path ~= legacy then return end
  -- Moving an active editor's cwd would invalidate its buffers. Once the user
  -- leaves (Worktrees or ReviewDone), the next visit can relocate safely.
  if workspaces.canonical(review.path) == root then return end
  if not review.branch then
    local branch = free_branch(root, review.number)
    git(review.path, '-c', 'core.hooksPath=/dev/null', 'switch', '--create', branch)
    review.branch = branch
    save(data)
  end
  local branch = review.branch
  local result, err = worktrunk.relocate(root, branch)
  if not result then error(err, 0) end
  local entry = result.entries and result.entries[1]
  if not entry and type(result.skipped) == 'table' and #result.skipped == 0 then return end
  check(entry and entry.branch == branch and type(entry.to) == 'string',
    'cannot relocate review worktree; its target may be occupied')
  local old = review.path
  review.path = workspaces.canonical(entry.to)
  save(data)
  local moved, move_err = workspaces.move_session(old, review.path)
  check(moved, move_err)
end

local function prepare(data, root, number)
  local key = tostring(number)
  local existing = data.reviews[key]
  if existing and vim.fn.isdirectory(existing.path) == 1 then
    check(existing.ready, 'review preparation is incomplete: ' .. existing.path)
    check_worktree(data, existing)
    unchanged(root)
    relocate_legacy(data, root, existing)
    return existing
  end
  local snapshot = pr_snapshot(data, root, number)
  local base = fetch_snapshot(root, snapshot)
  unchanged(root)
  local branch = free_branch(root, number)
  local created, err = worktrunk.create(root, { branch = branch, base = snapshot.head_sha, hooks = false })
  if not created then error(err, 0) end
  check(created.created_branch == true and created.branch == branch,
    'Worktrunk did not create an isolated review branch')
  local path = workspaces.canonical(created.path)
  local review = { number = number, path = path, branch = branch, head_sha = snapshot.head_sha,
    base_sha = snapshot.base_sha, merge_base = base, ready = false }
  data.reviews[key] = review
  save(data)
  if err then error(err, 0) end
  -- Keep the original head reachable after HEAD/index move to the merge base.
  git(root, 'update-ref', 'refs/nvim-review/' .. snapshot.head_sha, snapshot.head_sha)
  git(path, 'reset', '--mixed', '--quiet', base)
  review.ready = true
  save(data)
  return review
end

local function origin(data, root)
  local current = at_root(data, root)
  return current and current.context and current.context.return_root or root
end

---Run on the first entry into a review workspace. The PR's changes are the
---worktree's uncommitted changes, so the changed-file picker lists them.
function M.on_first_visit() require('config.pickers').changed_files() end

local function enter(data, root, number, stack_number)
  local return_root = origin(data, root)
  local review = prepare(data, root, number)
  unchanged(root)
  check(workspaces.switch(review.path, function() M.on_first_visit() end), 'could not enter review workspace')
  review.context = { return_root = return_root, stack = stack_number }
  if stack_number then data.stacks[tostring(stack_number)] = { current_pr = number } end
  save(data)
end

local function run_task(fn)
  if M.busy then return vim.notify('a review command is already running', vim.log.levels.WARN) end
  M.busy = true
  vim.async.run(fn):on_complete(function(err)
    M.busy = false
    if err then vim.notify('review: ' .. tostring(err), vim.log.levels.ERROR) end
  end)
end

local function task(fn)
  run_task(function()
    local root = workspaces.canonical(workspaces.current_root())
    unchanged(root)
    local available, wt_err = worktrunk.check(root)
    check(available, wt_err)
    return fn(read(root), root)
  end)
end

function M.review_pr(number)
  task(function(data, root) enter(data, root, number) end)
end

function M.approve()
  run_task(function()
    local root = workspaces.canonical(workspaces.current_root())
    local data = read(root)
    local current = at_root(data, root)
    check(current, 'this workspace is not a PR review')
    check_worktree(data, current)
    local snapshot = pr_snapshot(data, root, current.number)
    check(matches_snapshot(current, snapshot),
      ('The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving')
        :format(current.number))

    -- Pin the review to the saved head even if someone pushes during submission.
    local approval = api(repository(data, root), 'pulls/' .. current.number .. '/reviews', root,
      '--method', 'POST', '-f', 'event=APPROVE', '-f', 'commit_id=' .. current.head_sha)
    check(approval.state == 'APPROVED' and approval.commit_id == current.head_sha,
      'GitHub did not confirm the approval for the reviewed commit')
    vim.notify('Approved PR #' .. current.number, vim.log.levels.INFO)
  end)
end

function M.review_stack(number, from)
  task(function(data, root)
    local entries = stack(data, root, number)
    local saved = data.stacks[tostring(number)]
    local pr = M.starting_pr(entries, from, saved and saved.current_pr)
    check(pr, 'no open PRs remain in this stack')
    enter(data, root, pr, number)
  end)
end

local function stack_step(step, edge)
  task(function(data, root)
    local current = at_root(data, root)
    local number = current and current.context and current.context.stack
    check(number, 'this workspace is not a stack review')
    local pr = M.adjacent_pr(stack(data, root, number), current.number, step)
    if pr then return enter(data, root, pr, number) end
    vim.notify(edge, vim.log.levels.INFO)
  end)
end

function M.stack_next() stack_step(1, 'end of review stack') end
function M.stack_prev() stack_step(-1, 'start of review stack') end

local function refresh_files(data, root, current, snapshot)
  unchanged(root)
  check_worktree(data, current)
  check(git_sync(root, 'rev-parse', 'HEAD') == current.merge_base,
    'review has local commits; restore its merge base before refreshing')
  check(git_sync(root, 'diff', '--cached', '--quiet', '--no-ext-diff',
    '--ignore-submodules=none', '--ita-visible-in-index', current.merge_base, '--'),
    'review has staged changes; unstage them before refreshing')

  -- The real index tracks the base, so PR additions look untracked. Compare
  -- and replace files using a temporary index that tracks the old PR head.
  local index = vim.fn.tempname()
  local function with_index(...)
    return git_sync_with_env(root, { GIT_INDEX_FILE = index }, ...)
  end

  local old_head = current.head_sha
  local old_base = current.merge_base
  local ok, err = pcall(function()
    assert(with_index('read-tree', old_head))
    assert(with_index('update-index', '-q', '--refresh'))

    -- Git can overwrite ignored files when a new tracked path takes their
    -- place. Check those additions against untracked files in the PR index.
    local paths = assert(with_index('diff', '--name-only', '--no-renames',
      '--diff-filter=A', '-z', old_head, snapshot.head_sha, '--'))
    if paths ~= '' then
      local untracked = assert(with_index('ls-files', '--others', '-z'))
      local new_paths, new_dirs = {}, {}
      for path in paths:gmatch('[^%z]+') do
        new_paths[path] = true
        for parent in vim.fs.parents(path) do new_dirs[parent] = true end
      end
      for entry in untracked:gmatch('[^%z]+') do
        local path = entry:gsub('/$', '')
        check(not new_paths[path] and not new_dirs[path], 'local file blocks refresh: ' .. path)
        for parent in vim.fs.parents(path) do
          check(not new_paths[parent], 'local file blocks refresh: ' .. path)
        end
      end
    end
    local new_ref = 'refs/nvim-review/' .. snapshot.head_sha
    assert(git_sync(root, 'update-ref', new_ref, snapshot.head_sha))

    -- Two-tree checkout refuses to overwrite modified tracked files.
    local updated, update_error = with_index('read-tree', '-m', '-u', '--no-sparse-checkout',
      old_head, snapshot.head_sha)
    if not updated then
      release_head(data, root, snapshot.head_sha)
      error(update_error, 0)
    end

    local reset, reset_error = git_sync(root, 'reset', '--mixed', '--quiet', snapshot.merge_base)
    local saved, save_error
    if reset then
      local replacement = vim.tbl_extend('force', current, snapshot)
      data.reviews[tostring(current.number)] = replacement
      saved, save_error = pcall(save, data)
    end
    if not saved then
      assert(with_index('read-tree', '-m', '-u', '--no-sparse-checkout', snapshot.head_sha, old_head))
      if reset then assert(git_sync(root, 'reset', '--mixed', '--quiet', old_base)) end
      data.reviews[tostring(current.number)] = current
      release_head(data, root, snapshot.head_sha)
      error(reset_error or save_error, 0)
    end
    release_head(data, root, old_head)
  end)
  vim.uv.fs_unlink(index)
  if not ok then error(err, 0) end
end

function M.refresh()
  task(function(data, root)
    local current = at_root(data, root)
    check(current, 'this workspace is not a PR review')
    local snapshot = pr_snapshot(data, root, current.number)
    if matches_snapshot(current, snapshot) then
      return vim.notify('PR #' .. current.number .. ' is already up to date')
    end
    snapshot.merge_base = fetch_snapshot(root, snapshot)

    -- Keep the latest stack progress and detect review changes made while
    -- GitHub and git fetch were running.
    data = read(root)
    local latest = at_root(data, root)
    check(latest and latest.number == current.number and latest.head_sha == current.head_sha
      and latest.base_sha == current.base_sha and latest.merge_base == current.merge_base,
      'review changed while fetching; run ReviewRefresh again')
    local buffers = {}
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == ''
        and vim.startswith(vim.api.nvim_buf_get_name(buf), root .. '/') then
        check(not vim.bo[buf].modified, 'unsaved review buffers — write or discard them before refreshing')
        buffers[#buffers + 1] = buf
      end
    end
    refresh_files(data, root, latest, snapshot)
    for _, buf in ipairs(buffers) do
      vim.cmd.checktime({ args = { tostring(buf) } })
    end
    vim.notify('Refreshed PR #' .. latest.number .. ' to ' .. snapshot.head_sha:sub(1, 7))
  end)
end

function M.done()
  task(function(data, root)
    local current = at_root(data, root)
    local target = current and current.context and current.context.return_root
    check(target and vim.fn.isdirectory(target) == 1, 'original review workspace is unavailable')
    check_worktree(data, current)
    check(workspaces.switch(target), 'could not return to original workspace')
    local removed, err = worktrunk.remove(target,
      { '--force', '--force-delete', '--delete-branch', '--no-hooks', '--yes', current.path })
    check(removed, err)
    check(vim.uv.fs_lstat(current.path) == nil, 'Worktrunk did not remove the review worktree')
    data.reviews[tostring(current.number)] = nil
    save(data)
    workspaces.delete_session(current.path)
    release_head(data, target, current.head_sha)
  end)
end

-- A normal workspace switch into an existing review also updates its stack's
-- resume point. Scheduling lets the review command finish persisting context.
function M.remember()
  local review, data = M.current()
  local number = review and review.context and review.context.stack
  if number then
    data.stacks[tostring(number)] = { current_pr = review.number }
    save(data)
  end
end

function M.save_session()
  local review = M.current()
  if review then
    workspaces.save_session(review.path)
    M.remember()
  end
end

function M.setup()
  local function arguments(opts, count)
    if #opts.fargs < 1 or #opts.fargs > count then
      vim.notify('expected ' .. (count == 1 and 'a PR number' or 'a stack number and optional PR number'),
        vim.log.levels.ERROR)
      return
    end
    local values = {}
    for _, arg in ipairs(opts.fargs) do
      local number = tonumber(arg)
      if not arg:match('^%d+$') or not integer(number) then
        vim.notify('review numbers must be positive integers', vim.log.levels.ERROR)
        return
      end
      values[#values + 1] = number
    end
    return values
  end
  vim.api.nvim_create_user_command('ReviewPR', function(opts)
    local args = arguments(opts, 1)
    if args then M.review_pr(args[1]) end
  end, { nargs = '+', desc = 'Review a GitHub PR as uncommitted changes' })
  vim.api.nvim_create_user_command('ReviewApprove', M.approve,
    { desc = 'Approve the current review pull request without comments' })
  vim.api.nvim_create_user_command('ReviewStack', function(opts)
    local args = arguments(opts, 2)
    if args then M.review_stack(args[1], args[2]) end
  end, { nargs = '+', desc = 'Review a GitHub stack, optionally starting at a PR' })
  vim.api.nvim_create_user_command('ReviewStackNext', M.stack_next,
    { desc = 'Save this review and open the next open PR in its stack' })
  vim.api.nvim_create_user_command('ReviewStackPrev', M.stack_prev,
    { desc = 'Save this review and open the previous open PR in its stack' })
  vim.api.nvim_create_user_command('ReviewOpen', M.open,
    { desc = 'Open the current review pull request in the browser' })
  vim.api.nvim_create_user_command('ReviewRefresh', M.refresh,
    { desc = 'Fetch and refresh the current PR review snapshot' })
  vim.api.nvim_create_user_command('ReviewDone', M.done,
    { desc = 'Return to the original workspace and remove this PR review worktree' })
  local group = vim.api.nvim_create_augroup('review_sessions', { clear = true })
  vim.api.nvim_create_autocmd('DirChanged', { group = group, callback = function()
    vim.schedule(function()
      local ok, err = pcall(M.remember)
      if not ok then vim.notify('review: ' .. tostring(err), vim.log.levels.ERROR) end
    end)
  end })
  vim.api.nvim_create_autocmd('VimLeavePre', { group = group, callback = function()
    local ok, err = pcall(M.save_session)
    if not ok then vim.notify('review: ' .. tostring(err), vim.log.levels.ERROR) end
  end })
end

return M
