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
  local candidates = worktrunk.complete(assert(vim.uv.cwd()), args)
  if lead ~= '' then
    local query = args[#args] or lead
    if vim.tbl_contains(vim.opt.wildoptions:get(), 'fuzzy') then
      candidates = vim.fn.matchfuzzy(candidates, query)
    else
      candidates = vim.tbl_filter(function(value) return vim.startswith(value, query) end, candidates)
    end
  end
  return vim.tbl_map(function(value) return vim.fn.escape(value, ' \t\\') end, candidates)
end

-- Worktrunk accepts global options both before and after the subcommand.
local function workspace_switch(args)
  local index = 1
  while args[index] do
    local arg = args[index]
    if arg == 'switch' then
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
    if arg == '-C' or arg == '--config' or arg == '--config-set' then
      index = index + 2
    elseif arg == '--yes' or arg == '-y' or arg == '--verbose' or arg:match('^-v+$')
      or vim.startswith(arg, '--config=') or vim.startswith(arg, '--config-set=')
      or vim.startswith(arg, '-C') then
      index = index + 1
    else
      return nil
    end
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
  local cwd = assert(vim.uv.cwd())
  local root = workspaces.canonical(workspaces.current_root())
  local switch = workspace_switch(args)
  local output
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
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  require('config.terminal').open(buf)
  vim.keymap.set('n', 'q', '<Cmd>close<CR>', { buffer = buf, desc = 'Close Worktrunk terminal' })
  local ok, job = pcall(vim.fn.jobstart, argv, {
    cwd = cwd,
    term = true,
    on_exit = vim.schedule_wrap(function(_, code)
      local visible = vim.api.nvim_buf_is_valid(buf)
      if visible and vim.api.nvim_get_current_buf() == buf then vim.cmd.stopinsert() end
      if not output then return end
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
    return notify('cannot start wt' .. (ok and '' or (' (' .. tostring(job) .. ')')), vim.log.levels.ERROR)
  end
  if switch then switch_pending = true end
  vim.cmd.startinsert()
end

local function create_args(args)
  return vim.list_extend({ 'switch', '--create' }, args)
end

---Register the worktree commands, with Worktrunk-backed completion for `:Wt` and `:WtCreate`.
---`:Worktrees`, bare `:Wt`, and bare `:Wt switch` open the workspace picker.
---`:WtCreate` is shorthand for `:Wt switch --create`.
---A successful structured switch enters the returned workspace. Worktrunk
---prompts and ordinary CLI output are shown in a floating terminal.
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
end

return M
