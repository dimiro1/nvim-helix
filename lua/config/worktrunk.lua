-- Worktrunk CLI and its structured results. Callers own workspace state.

---@class WorktrunkStatus
---@field added? integer Uncommitted lines added.
---@field deleted? integer Uncommitted lines deleted.
---@field ahead? integer Commits ahead of the default branch.
---@field behind? integer Commits behind the default branch.
---@field base? string Default branch used for the comparison.

---@class WorktrunkEntry : WorktrunkStatus
---@field path string Worktree directory.
---@field branch? string Checked-out branch.
---@field head? string Abbreviated HEAD commit.
---@field detached? boolean Whether HEAD is detached.
---@field bare? boolean Whether the entry represents a bare repository.
---@field main? boolean Whether Worktrunk treats this as the main worktree.

---@class WorktrunkSwitchResult
---@field path string Directory selected or created by Worktrunk.
---@field branch? string Checked-out branch.
---@field created_branch? boolean Whether Worktrunk created the branch.

---@class WorktrunkCreateOptions
---@field branch string Name of the branch to create.
---@field base? string Branch, commit, or Worktrunk shortcut to start from. Defaults to Worktrunk's default branch.
---@field hooks? boolean Set to false to skip Worktrunk hooks.

local M = {}

---Message for callers that check availability before starting Worktrunk.
M.missing = 'Worktrunk (wt) is required; install worktrunk and add wt to PATH'

---Check whether an executable named `wt` is on PATH.
---@return boolean available
function M.available()
  return vim.fn.executable('wt') == 1
end

---Build an argument vector for a direct process launch.
---@param args string[] CLI arguments after `wt`.
---@return string[] argv
function M.argv(args)
  return vim.list_extend({ 'wt' }, args)
end

local function start(root, args, opts, on_exit)
  if not M.available() then return nil, M.missing end
  local ok, process = pcall(vim.system, M.argv(args),
    vim.tbl_extend('force', { cwd = root, text = true }, opts), on_exit)
  if not ok then return nil, 'cannot start Worktrunk: ' .. tostring(process) end
  return process
end

-- Lifecycle operations yield in the review task while Worktrunk runs.
---@async
---@return vim.SystemCompleted? result
---@return string? err
local function await(root, args)
  ---@type vim.SystemCompleted?, string?
  local result, err
  vim.async.await(function(done)
    local process
    process, err = start(root, args, {}, vim.schedule_wrap(function(out)
      result = out
      done()
    end))
    if not process then done() end
    return process --[[@as vim.async.Closable?]]
  end)
  return result, err
end

local function failure(out)
  if out.code == 0 then return nil end
  local err = vim.trim(out.stderr or '')
  return 'Worktrunk failed: ' .. (err ~= '' and err or ('exit status ' .. out.code))
end

local function decode(raw)
  local ok, value = pcall(vim.json.decode, raw, { luanil = { object = true, array = true } })
  if ok and type(value) == 'table' then return value end
end

local invalid_json = 'invalid Worktrunk JSON response; check the installed wt version'

---Verify that `wt` identifies itself as Worktrunk.
---@async
---@param root string Directory to run Worktrunk from.
---@return true? ok
---@return string? err
function M.check(root)
  local out, err = await(root, { '--help' })
  if not out then return nil, err end
  if out.code ~= 0 then return nil, failure(out) end
  if not (out.stdout or ''):find('worktrunk.dev', 1, true) then
    return nil, 'the installed wt is not Worktrunk'
  end
  return true
end

---Decode `wt list --format=json` into entries for checked-out worktrees.
---@param raw string Worktrunk stdout.
---@return WorktrunkEntry[]? entries Nil if the response cannot be read.
function M.parse_list(raw)
  local data = decode(raw)
  if not data or type(data.items) ~= 'table' then return nil end
  local entries = {}
  local default = data.repo and data.repo.default_branch
  for _, item in ipairs(data.items) do
    local tree = item.worktree
    if tree and tree.path then
      local diff = tree.changes and tree.changes.diff or {}
      local base = item.default_branch or {}
      entries[#entries + 1] = {
        path = tree.path,
        branch = item.branch,
        head = item.head and item.head.short_sha,
        detached = tree.detached or nil,
        main = tree.main or nil,
        added = diff.added,
        deleted = diff.deleted,
        ahead = base.ahead,
        behind = base.behind,
        base = item.default_branch and default or nil,
      }
    end
  end
  return entries
end

---List worktrees synchronously from a repository directory.
---@param root string Directory to run Worktrunk from.
---@return WorktrunkEntry[]? entries An empty list is a successful response.
---@return string? err Dependency, process, or response failure.
function M.list(root)
  local process, err = start(root, { 'list', '--format=json' }, {})
  if not process then return nil, err end
  local out = process:wait()
  if out.code ~= 0 then return nil, failure(out) end
  local entries = M.parse_list(out.stdout or '')
  if not entries then return nil, invalid_json end
  return entries
end

---Build the arguments for a machine-readable switch without shell cd.
---@param args string[] Switch arguments after the subcommand. The wrapper supplies `--no-cd` and `--format=json`.
---@return string[] args
function M.switch_args(args)
  return vim.list_extend({ 'switch', '--no-cd', '--format=json' }, args)
end

---Interpret the output of a structured switch.
---A failed hook or `--execute` can leave a worktree on disk. Callers may
---receive both a result and an error and should check both.
---@param out { code: integer, stdout: string?, stderr: string? }? Process result, if it started.
---@param err? string Error from attempting to start the process.
---@return WorktrunkSwitchResult? result
---@return string? err
function M.switch_result(out, err)
  if not out then return nil, err end
  err = failure(out)
  local result = decode(out.stdout or '')
  if not result or type(result.path) ~= 'string' or result.path == '' then
    return nil, err or invalid_json
  end
  return result, err
end

---Create a branch and worktree using Worktrunk's configured path.
---@async
---@param root string Directory to run Worktrunk from.
---@param opts WorktrunkCreateOptions
---@return WorktrunkSwitchResult? result May accompany an error if creation partially succeeded.
---@return string? err
function M.create(root, opts)
  local args = { '--create', opts.branch }
  if opts.base then vim.list_extend(args, { '--base', opts.base }) end
  if opts.hooks == false then args[#args + 1] = '--no-hooks' end
  return M.switch_result(await(root, M.switch_args(args)))
end

---Move a worktree to the path configured by Worktrunk.
---@async
---@param root string Directory to run Worktrunk from.
---@param branch string Checked-out branch whose worktree should move.
---@return table? result Worktrunk's relocation report, including destination paths and skipped entries.
---@return string? err
function M.relocate(root, branch)
  local out, err = await(root, { 'step', 'relocate', branch, '--yes', '--format=json' })
  if not out then return nil, err end
  if out.code ~= 0 then return nil, failure(out) end
  local result = decode(out.stdout or '')
  if not result then return nil, invalid_json end
  return result
end

---Remove a worktree in the foreground.
---@async
---@param root string Directory to run Worktrunk from.
---@param args string[] Removal targets and options after the subcommand.
---@return true? removed
---@return string? err
function M.remove(root, args)
  local out, err = await(root, vim.list_extend({ 'remove', '--foreground' }, args))
  if not out then return nil, err end
  if out.code ~= 0 then return nil, failure(out) end
  return true
end

local switch_flags = {
  ['--cd'] = true,
  ['--clobber'] = true,
  ['--no-cd'] = true,
  ['--no-hooks'] = true,
  ['--no-verify'] = true,
  ['--verbose'] = true,
  ['--yes'] = true,
  ['-y'] = true,
}

local switch_value_flags = {
  ['--base'] = true,
  ['--config'] = true,
  ['--config-set'] = true,
  ['--execute'] = true,
  ['--format'] = true,
  ['--path'] = true,
  ['-b'] = true,
  ['-C'] = true,
  ['-x'] = true,
}

-- Recognize the target slot for an existing checkout. Worktrunk handles
-- flag values, new branch names, and explicit requests for more candidates.
local function switch_target_root(root, args)
  if #args < 2 or vim.startswith(args[#args], '-') then return end
  local switch, i = false, 1
  while i < #args do
    local arg = args[i]
    local option, value = arg:match('^([^=]+)=(.*)$')
    option = option or arg
    if arg == 'switch' and not switch then
      switch = true
    elseif switch_value_flags[option] then
      if not value then
        i = i + 1
        if i == #args then return end
        value = args[i]
      end
      if option == '-C' then
        local path = vim.fs.normalize(value)
        root = (vim.startswith(path, '/') or path:match('^%a:/')) and path or vim.fs.joinpath(root, path)
      end
    elseif not switch_flags[arg] and not arg:match('^-v+$') then
      return
    end
    i = i + 1
  end
  if switch then return root end
end

---@class WorktreeCheckout
---@field path string Worktree directory.
---@field branch? string Checked-out branch.

---List live checkouts from Git's worktree registry.
---Worktrunk deregisters a worktree before it finishes deleting the directory
---in the background, so the registry is the reliable signal for removal.
---@param root string Directory inside the repository.
---@param timeout? integer Milliseconds to wait for Git. Waits indefinitely when omitted.
---@return WorktreeCheckout[]? checkouts Existing, non-bare, non-prunable worktrees. Nil if Git fails or times out.
---@return string? primary First registry entry: the main worktree, or the bare repository.
function M.checkouts(root, timeout)
  -- The Git registry provides paths and branch names without computing
  -- the status and divergence that the worktree picker displays.
  local ok, process = pcall(vim.system, { 'git', 'worktree', 'list', '--porcelain', '-z' }, { cwd = root })
  if not ok then return nil end
  local out = process:wait(timeout)
  if out.code ~= 0 then return nil end
  local checkouts, primary = {}, nil
  for _, record in ipairs(vim.split(out.stdout or '', '\0\0', { plain = true, trimempty = true })) do
    local path = record:match('^worktree ([^%z]+)')
    primary = primary or path
    if path and not record:find('\0bare', 1, true) and not record:find('\0prunable', 1, true)
      and vim.fn.isdirectory(path) == 1 then
      checkouts[#checkouts + 1] = { path = path, branch = record:match('%zbranch refs/heads/([^%z]+)') }
    end
  end
  return checkouts, primary
end

local function checkout_targets(root)
  local checkouts = M.checkouts(root, 150) or {}
  local branches = {}
  for _, entry in ipairs(checkouts) do
    if entry.branch then branches[entry.branch] = (branches[entry.branch] or 0) + 1 end
  end
  return vim.tbl_map(function(entry)
    if entry.branch and branches[entry.branch] == 1 then return entry.branch end
    return entry.path
  end, checkouts)
end

---Complete existing switch targets from Git and other arguments from Worktrunk.
---@param root string Directory used to resolve repository-specific candidates.
---@param args string[] Arguments through the word being completed. End with an empty string to complete a new word.
---@return string[] candidates Empty if there are no matches or the query fails or times out.
function M.complete(root, args)
  local target_root = switch_target_root(root, args)
  if target_root then
    if not M.available() or vim.fn.isdirectory(target_root) ~= 1 then return {} end
    return checkout_targets(target_root)
  end
  -- Worktrunk's fish protocol returns one value and optional description
  -- per line. Query the binary directly, with no dependency on fish.
  local words = vim.list_extend({ '--', 'wt' }, args)
  local process = start(root, words, { env = { COMPLETE = 'fish' } })
  if not process then return {} end
  local out = process:wait(150)
  if out.code ~= 0 then return {} end
  local candidates = {}
  for _, line in ipairs(vim.split(out.stdout or '', '\n', { plain = true, trimempty = true })) do
    local value = line:match('^[^\t]+')
    if value then candidates[#candidates + 1] = value end
  end
  return candidates
end

return M
