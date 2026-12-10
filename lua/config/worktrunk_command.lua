-- Neovim command-line and terminal integration for worktrees.
local pickers = require('config.pickers')
local worktrunk = require('config.worktrunk')
local workspaces = require('config.worktrees')
local M = {}
local switch_pending = false

local function notify(message, level)
  vim.notify('Worktrunk: ' .. message, level)
end

local function complete(lead, line, cursor, build_args)
  local ok, command = pcall(vim.api.nvim_parse_cmd, line:sub(1, cursor), {})
  if not ok then return {} end
  local args = command.args or {}
  if lead == '' then args[#args + 1] = '' end
  if build_args then args = build_args(args) end
  local candidates = worktrunk.complete(workspaces.workspace_cwd(), args)
  if lead ~= '' then
    local query = args[#args] or lead
    if vim.tbl_contains(vim.split(vim.o.wildoptions, ',', { plain = true }), 'fuzzy') then
      candidates = vim.fn.matchfuzzy(candidates, query)
    else
      candidates = vim.tbl_filter(function(value) return vim.startswith(value, query) end, candidates)
    end
  end
  return vim.tbl_map(function(value) return vim.fn.escape(value, ' \t\\') end, candidates)
end

-- Worktrunk accepts global options both before and after the subcommand.
local function subcommand(args)
  local index = 1
  while args[index] do
    local arg = args[index]
    if arg == '-C' or arg == '--config' or arg == '--config-set' then
      index = index + 2
    elseif arg == '--yes' or arg == '-y' or arg == '--verbose' or arg:match('^-v+$')
      or vim.startswith(arg, '--config=') or vim.startswith(arg, '--config-set=')
      or vim.startswith(arg, '-C') then
      index = index + 1
    else
      return index
    end
  end
end

local function workspace_switch(args)
  local index = subcommand(args)
  if not index or args[index] ~= 'switch' then return nil end
  for i = index + 1, #args do
    local option = args[i]
    if option == '--' then break end
    -- Leave explicit output/help requests and create-without-entering
    -- to the ordinary terminal command.
    if option == '-h' or option == '--help' or option == '--no-cd'
      or option == '--format' or vim.startswith(option, '--format=') then
      return nil
    end
  end
  return index
end

-- Subcommands that can delete the current worktree. The registry check after
-- every command handles anything else, such as aliases, that removes it.
local function removes_worktrees(args)
  local index = subcommand(args)
  local name = index and args[index]
  if name == 'merge' then return not vim.tbl_contains(args, '--no-remove') end
  return name == 'remove' or (name == 'step' and args[index + 1] == 'prune')
end

local function main_worktree(primary, checkouts)
  for _, entry in ipairs(worktrunk.list(primary) or {}) do
    if entry.main and vim.fn.isdirectory(entry.path) == 1 then return entry.path end
  end
  return checkouts[1] and checkouts[1].path
end

-- Record the registry before a command so its removals can be reconciled.
local function watch(cwd, root)
  local checkouts, primary = worktrunk.checkouts(cwd)
  if not checkouts or not primary then return nil end
  local paths = vim.tbl_map(function(entry) return workspaces.canonical(entry.path) end, checkouts)
  return { root = root, paths = paths, primary = primary }
end

-- The worktree Worktrunk sent the shell to through its cd directive, when
-- that is still a live checkout.
local function directed(cd_file, live)
  local lines = vim.fn.filereadable(cd_file) == 1 and vim.fn.readfile(cd_file, '', 1) or {}
  vim.fn.delete(cd_file)
  local path = vim.trim(lines[1] or '')
  if path ~= '' and vim.fn.isdirectory(path) == 1 and live[workspaces.canonical(path)] then return path end
end

-- Drop sessions of removed worktrees, and leave the current one if it went,
-- for the worktree Worktrunk directed the shell to, else the main one.
local function reconcile(before, buf, cd_file)
  local checkouts = worktrunk.checkouts(before.primary)
  if not checkouts then
    vim.fn.delete(cd_file)
    return
  end
  local live = {}
  for _, entry in ipairs(checkouts) do live[workspaces.canonical(entry.path)] = true end
  for _, path in ipairs(before.paths) do
    if not live[path] and path ~= before.root then workspaces.delete_session(path) end
  end
  local target = directed(cd_file, live)
  if live[before.root] or not vim.tbl_contains(before.paths, before.root) then return end

  target = target or main_worktree(before.primary, checkouts)
  if not target then
    return notify('the current worktree was removed and no other worktree remains', vim.log.levels.ERROR)
  end
  -- Worktrunk may already have deleted the old cwd, and every cwd lookup
  -- (statusline BufEnter, vim.fs.root, ui2) fails until we leave it. The :cd
  -- in evacuate still fires DirChanged for the same directory.
  vim.uv.chdir(target)
  -- Leaving a workspace deletes every buffer, the finished terminal included,
  -- so its rendered text is replayed in a scratch float afterwards.
  local lines
  if vim.api.nvim_buf_is_valid(buf) then
    lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    while lines[#lines] == '' do lines[#lines] = nil end
    vim.api.nvim_buf_delete(buf, { force = true })
  end
  if workspaces.evacuate(before.root, target) then
    notify('removed the current worktree; entered ' .. target, vim.log.levels.INFO)
  else
    notify('the current worktree was removed; open another with :Worktrees', vim.log.levels.WARN)
  end
  if lines then
    local log = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(log, 0, -1, false, lines)
    vim.bo[log].modifiable = false
    vim.bo[log].bufhidden = 'wipe'
    require('config.terminal').open(log)
    vim.keymap.set('n', 'q', '<Cmd>close<CR>', { buffer = log, desc = 'Close Worktrunk output' })
  end
end

local function enter(buf, root, result)
  vim.api.nvim_buf_delete(buf, { force = true })
  if workspaces.canonical(workspaces.current_root()) ~= root then
    return notify('workspace changed while running wt; open ' .. result.path .. ' with :Worktrees',
      vim.log.levels.WARN)
  end
  if vim.fn.isdirectory(result.path) ~= 1 then
    return notify('worktree directory is unavailable at ' .. result.path, vim.log.levels.ERROR)
  end
  if not workspaces.switch(result.path) then
    notify('worktree is ready at ' .. result.path, vim.log.levels.INFO)
  end
end

local function run(args)
  if #args == 0 or (#args == 1 and args[1] == 'switch') then return pickers.worktrees() end
  if not worktrunk.available() then return vim.notify(worktrunk.missing, vim.log.levels.ERROR) end
  local cwd = workspaces.workspace_cwd()
  local root = workspaces.canonical(workspaces.current_root())
  local switch = workspace_switch(args)
  local output, before, cd_file
  local env
  local argv = worktrunk.argv(args)
  if switch then
    if switch_pending then
      return notify('a workspace switch is already running', vim.log.levels.WARN)
    end
    if #workspaces.modified_buffers() > 0 then
      return notify('write or discard unsaved buffers before switching worktrees', vim.log.levels.ERROR)
    end
    local managed = vim.list_slice(args, 1, switch - 1)
    vim.list_extend(managed, worktrunk.switch_args(vim.list_slice(args, switch + 1)))
    output = vim.fn.tempname()
    -- Keep a PTY for Worktrunk's prompts and diagnostics, and save only its
    -- stdout as JSON. The shell receives the file and argv as literal args.
    argv = vim.list_extend({ 'sh', '-c', 'output=$1; shift; exec "$@" > "$output"', 'wt', output },
      worktrunk.argv(managed))
  else
    if removes_worktrees(args) and #workspaces.modified_buffers() > 0 then
      return notify('write or discard unsaved buffers before removing worktrees', vim.log.levels.ERROR)
    end
    before = watch(cwd, root)
    -- Stand in for Worktrunk's shell integration: given an existing directive
    -- file, wt writes the directory it would cd to there instead of warning
    -- that it cannot change directory.
    cd_file = vim.fn.tempname()
    vim.fn.writefile({}, cd_file)
    env = { WORKTRUNK_DIRECTIVE_CD_FILE = cd_file }
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  require('config.terminal').open(buf)
  vim.keymap.set('n', 'q', '<Cmd>close<CR>', { buffer = buf, desc = 'Close Worktrunk terminal' })
  local ok, job = pcall(vim.fn.jobstart, argv, {
    cwd = cwd,
    env = env,
    term = true,
    on_exit = vim.schedule_wrap(function(_, code)
      local visible = vim.api.nvim_buf_is_valid(buf)
      if visible and vim.api.nvim_get_current_buf() == buf then vim.cmd.stopinsert() end
      if not output then
        if before then reconcile(before, buf, cd_file) else vim.fn.delete(cd_file) end
        return
      end
      switch_pending = false
      local stdout = vim.fn.filereadable(output) == 1 and table.concat(vim.fn.readfile(output), '\n') or ''
      vim.fn.delete(output)
      local result, err = worktrunk.switch_result({ code = code, stdout = stdout })
      if not visible then
        if result then notify('worktree available at ' .. result.path, vim.log.levels.INFO) end
      elseif result and not err then
        enter(buf, root, result)
      elseif code == 0 and vim.trim(stdout) == '' then
        -- The Worktrunk picker can exit without a selection.
        vim.api.nvim_buf_delete(buf, { force = true })
      elseif result then
        notify(err .. '\nWorktree available at ' .. result.path, vim.log.levels.ERROR)
      elseif code == 0 then
        notify(err, vim.log.levels.ERROR)
      end
      -- On failure the terminal stays open with Worktrunk's diagnostics.
    end),
  })
  if not ok or job <= 0 then
    vim.api.nvim_buf_delete(buf, { force = true })
    if cd_file then vim.fn.delete(cd_file) end
    return notify('cannot start wt' .. (ok and '' or (' (' .. tostring(job) .. ')')), vim.log.levels.ERROR)
  end
  if switch then switch_pending = true end
  vim.cmd.startinsert()
end

local function create_args(args)
  return vim.list_extend({ 'switch', '--create' }, args)
end

local function remove_args(args, force)
  return vim.list_extend(force and { 'remove', '--force' } or { 'remove' }, args)
end

---Register the worktree commands, with Worktrunk-backed completion for `:Wt`, `:WtCreate`, and `:WtRemove`.
---`:Worktrees`, bare `:Wt`, and bare `:Wt switch` open the workspace picker.
---`:WtCreate` is shorthand for `:Wt switch --create`.
---`:WtRemove` is shorthand for `:Wt remove`; with a bang it adds `--force`.
---A successful structured switch enters the returned workspace. Worktrunk
---prompts and ordinary CLI output are shown in a floating terminal. When a
---command removes the current worktree, its session is discarded and the
---workspace Worktrunk directs to (else the main worktree's) is entered.
function M.setup()
  vim.api.nvim_create_user_command('Worktrees', pickers.worktrees, {
    desc = 'Switch git worktree (swaps workspaces)',
  })
  vim.api.nvim_create_user_command('Wt', function(opts) run(opts.fargs) end, {
    nargs = '*',
    complete = complete,
    desc = 'Run Worktrunk and open the workspace after a switch',
  })
  vim.api.nvim_create_user_command('WtCreate', function(opts) run(create_args(opts.fargs)) end, {
    nargs = '+',
    complete = function(lead, line, cursor) return complete(lead, line, cursor, create_args) end,
    desc = 'Create a branch and open its worktree workspace',
  })
  vim.api.nvim_create_user_command('WtRemove', function(opts) run(remove_args(opts.fargs, opts.bang)) end, {
    nargs = '*',
    bang = true,
    complete = function(lead, line, cursor) return complete(lead, line, cursor, remove_args) end,
    desc = 'Remove worktrees, the current one by default (! discards uncommitted changes)',
  })
end

return M
