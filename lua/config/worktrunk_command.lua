-- Generated from fnl/config/worktrunk_command.fnl by make fennel. Edit the Fennel source.
local wt = require("config.worktrunk")
local workspaces = require("config.worktrees")
local picker = require("config.worktree_picker")
local float = require("config.float")
local api = vim.api
local levels = vim.log.levels
local switch_pending = false
local function notify(message, level)
  return vim.notify(("Worktrunk: " .. message), level)
end
local function create_args(args)
  return vim.list_extend({"switch", "--create"}, args)
end
local function remove_args(args, force)
  local _1_
  if force then
    _1_ = {"remove", "--force"}
  else
    _1_ = {"remove"}
  end
  return vim.list_extend(_1_, args)
end
local function candidates(lead, args)
  local names = wt.complete(workspaces.workspace_cwd(), args)
  local query = (args[#args] or lead)
  if (lead == "") then
    return names
  elseif vim.tbl_contains(vim.split(vim.o.wildoptions, ",", {plain = true}), "fuzzy") then
    return vim.fn.matchfuzzy(names, query)
  else
    local function _3_(_241)
      return vim.startswith(_241, query)
    end
    return vim.tbl_filter(_3_, names)
  end
end
local function complete(expand)
  local function _5_(lead, line, cursor)
    local case_6_, case_7_ = pcall(api.nvim_parse_cmd, line:sub(1, cursor), {})
    if ((case_6_ == true) and (nil ~= case_7_)) then
      local command = case_7_
      local args = (command.args or {})
      if (lead == "") then
        table.insert(args, "")
      else
      end
      local words
      if expand then
        words = expand(args)
      else
        words = args
      end
      local function _10_(_241)
        return vim.fn.escape(_241, " \t\\")
      end
      return vim.tbl_map(_10_, candidates(lead, words))
    else
      local _ = case_6_
      return {}
    end
  end
  return _5_
end
local function subcommand(args)
  local i = 1
  local found = nil
  while (not found and args[i]) do
    local arg = args[i]
    if ((arg == "-C") or (arg == "--config") or (arg == "--config-set")) then
      i = (i + 2)
    elseif ((arg == "--yes") or (arg == "-y") or (arg == "--verbose") or arg:match("^-v+$") or vim.startswith(arg, "--config=") or vim.startswith(arg, "--config-set=") or vim.startswith(arg, "-C")) then
      i = (i + 1)
    else
      found = i
    end
  end
  return found
end
local function managed_switch_3f(args, index)
  local i = (index + 1)
  local managed = true
  while (managed and args[i] and (args[i] ~= "--")) do
    local opt = args[i]
    if ((opt == "-h") or (opt == "--help") or (opt == "--no-cd") or (opt == "--format") or vim.startswith(opt, "--format=")) then
      managed = false
    else
    end
    i = (i + 1)
  end
  return managed
end
local function removes_worktrees_3f(args, index)
  local case_14_ = (index and args[index])
  if (case_14_ == "merge") then
    return not vim.tbl_contains(args, "--no-remove")
  elseif (case_14_ == "remove") then
    return true
  elseif (case_14_ == "step") then
    return (args[(index + 1)] == "prune")
  else
    local _ = case_14_
    return false
  end
end
local function main_worktree(primary, checkouts)
  local entries = (wt.list(primary) or {})
  local entry
  local function _16_(_241)
    return (_241.main and (1 == vim.fn.isdirectory(_241.path)))
  end
  entry = vim.iter(entries):find(_16_)
  local _18_
  do
    local t_17_ = entry
    if (nil ~= t_17_) then
      t_17_ = t_17_.path
    else
    end
    _18_ = t_17_
  end
  local or_20_ = _18_
  if not or_20_ then
    local t_21_ = checkouts
    if (nil ~= t_21_) then
      t_21_ = t_21_[1]
    else
    end
    if (nil ~= t_21_) then
      t_21_ = t_21_.path
    else
    end
    or_20_ = t_21_
  end
  return or_20_
end
local function watch(cwd, root)
  local checkouts, primary = wt.checkouts(cwd)
  if (checkouts and primary) then
    local function _24_(_241)
      return workspaces.canonical(_241.path)
    end
    return {root = root, primary = primary, paths = vim.tbl_map(_24_, checkouts)}
  else
    return nil
  end
end
local function directed(file, live)
  local lines
  if (vim.fn.filereadable(file) == 1) then
    lines = vim.fn.readfile(file, "", 1)
  else
    lines = {}
  end
  vim.fn.delete(file)
  local path = vim.trim((lines[1] or ""))
  if ((path ~= "") and (1 == vim.fn.isdirectory(path)) and live[workspaces.canonical(path)]) then
    return path
  else
    return nil
  end
end
local function open_float(buf, desc)
  vim.bo[buf]["bufhidden"] = "wipe"
  float.open(buf)
  return vim.keymap.set("n", "q", "<Cmd>close<CR>", {buffer = buf, desc = desc})
end
local function take_output(buf)
  if api.nvim_buf_is_valid(buf) then
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    while ("" == lines[#lines]) do
      table.remove(lines)
    end
    api.nvim_buf_delete(buf, {force = true})
    return lines
  else
    return nil
  end
end
local function evacuate(root, target, buf)
  vim.uv.chdir(target)
  local lines = take_output(buf)
  if workspaces.evacuate(root, target) then
    notify(("removed the current worktree; entered " .. target), levels.INFO)
  else
    notify("the current worktree was removed; open another with :Worktrees", levels.WARN)
  end
  if lines then
    local log = api.nvim_create_buf(false, true)
    api.nvim_buf_set_lines(log, 0, -1, false, lines)
    vim.bo[log]["modifiable"] = false
    return open_float(log, "Close Worktrunk output")
  else
    return nil
  end
end
local function reconcile(before, buf, file)
  local checkouts = (before and wt.checkouts(before.primary))
  if not checkouts then
    return vim.fn.delete(file)
  else
    local live
    do
      local tbl_21_ = {}
      for _, entry in ipairs(checkouts) do
        local k_22_, v_23_ = workspaces.canonical(entry.path), true
        if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
          tbl_21_[k_22_] = v_23_
        else
        end
      end
      live = tbl_21_
    end
    for _, path in ipairs(before.paths) do
      if (not live[path] and (path ~= before.root)) then
        workspaces.delete_session(path)
      else
      end
    end
    local target = directed(file, live)
    if (not live[before.root] and vim.tbl_contains(before.paths, before.root)) then
      local destination = (target or main_worktree(before.primary, checkouts))
      if destination then
        return evacuate(before.root, destination, buf)
      else
        return notify("the current worktree was removed and no other worktree remains", levels.ERROR)
      end
    else
      return nil
    end
  end
end
local function enter(buf, root, path)
  api.nvim_buf_delete(buf, {force = true})
  if (workspaces.canonical(workspaces.current_root()) ~= root) then
    return notify(("workspace changed while running wt; open " .. path .. " with :Worktrees"), levels.WARN)
  elseif (1 ~= vim.fn.isdirectory(path)) then
    return notify(("worktree directory is unavailable at " .. path), levels.ERROR)
  elseif not workspaces.switch(path) then
    return notify(("worktree is ready at " .. path), levels.INFO)
  else
    return nil
  end
end
local function switch_path(code, stdout)
  local result, err = wt.switch_result({code = code, stdout = stdout})
  return (result and result.path), err
end
local function finish_switch(root, output, buf, code)
  switch_pending = false
  local stdout
  if (vim.fn.filereadable(output) == 1) then
    stdout = table.concat(vim.fn.readfile(output), "\n")
  else
    stdout = ""
  end
  vim.fn.delete(output)
  local visible = api.nvim_buf_is_valid(buf)
  if ((code == 0) and ("" == vim.trim(stdout))) then
    if visible then
      return api.nvim_buf_delete(buf, {force = true})
    else
      return nil
    end
  else
    local case_39_, case_40_ = switch_path(code, stdout)
    local and_41_ = (nil ~= case_39_)
    if and_41_ then
      local path = case_39_
      and_41_ = not visible
    end
    if and_41_ then
      local path = case_39_
      return notify(("worktree available at " .. path), levels.INFO)
    elseif ((nil ~= case_39_) and (case_40_ == nil)) then
      local path = case_39_
      return enter(buf, root, path)
    elseif ((nil ~= case_39_) and (nil ~= case_40_)) then
      local path = case_39_
      local err = case_40_
      return notify((err .. "\nWorktree available at " .. path), levels.ERROR)
    elseif ((case_39_ == nil) and (nil ~= case_40_)) then
      local err = case_40_
      if (visible and (code == 0)) then
        return notify(err, levels.ERROR)
      else
        return nil
      end
    else
      return nil
    end
  end
end
local function launch(cwd, argv, env, file, finish)
  local buf = api.nvim_create_buf(false, true)
  open_float(buf, "Close Worktrunk terminal")
  local function on_exit(_, code)
    if (api.nvim_buf_is_valid(buf) and (api.nvim_get_current_buf() == buf)) then
      vim.cmd.stopinsert()
    else
    end
    return finish(buf, code)
  end
  local ok, job = pcall(vim.fn.jobstart, argv, {cwd = cwd, env = env, term = true, on_exit = vim.schedule_wrap(on_exit)})
  if (ok and (job > 0)) then
    vim.cmd.startinsert()
    return true
  else
    api.nvim_buf_delete(buf, {force = true})
    vim.fn.delete(file)
    local _47_
    if ok then
      _47_ = ""
    else
      _47_ = (" (" .. tostring(job) .. ")")
    end
    notify(("cannot start wt" .. _47_), levels.ERROR)
    return false
  end
end
local function start_switch(cwd, root, args, index)
  local managed = vim.list_slice(args, 1, (index - 1))
  vim.list_extend(managed, wt.switch_args(vim.list_slice(args, (index + 1))))
  local output = vim.fn.tempname()
  local argv = vim.list_extend({"sh", "-c", "output=$1; shift; exec \"$@\" > \"$output\"", "wt", output}, wt.argv(managed))
  local function _50_(_241, _242)
    return finish_switch(root, output, _241, _242)
  end
  switch_pending = launch(cwd, argv, nil, output, _50_)
  return nil
end
local function start_terminal(cwd, root, args)
  local before = watch(cwd, root)
  local file = vim.fn.tempname()
  vim.fn.writefile({}, file)
  local function _51_(_241)
    return reconcile(before, _241, file)
  end
  return launch(cwd, wt.argv(args), {WORKTRUNK_DIRECTIVE_CD_FILE = file}, file, _51_)
end
local function run(args)
  if ((0 == #args) or ((1 == #args) and ("switch" == args[1]))) then
    return picker.pick()
  elseif not wt.available() then
    return vim.notify(wt.missing, levels.ERROR)
  else
    local cwd = workspaces.workspace_cwd()
    local root = workspaces.canonical(workspaces.current_root())
    local index = subcommand(args)
    local switch = (index and ("switch" == args[index]) and managed_switch_3f(args, index))
    if (switch and switch_pending) then
      return notify("a workspace switch is already running", levels.WARN)
    elseif (switch and (#workspaces.modified_buffers() > 0)) then
      return notify("write or discard unsaved buffers before switching worktrees", levels.ERROR)
    elseif switch then
      return start_switch(cwd, root, args, index)
    elseif (removes_worktrees_3f(args, index) and (#workspaces.modified_buffers() > 0)) then
      return notify("write or discard unsaved buffers before removing worktrees", levels.ERROR)
    else
      return start_terminal(cwd, root, args)
    end
  end
end
local function setup()
  vim.api.nvim_create_user_command("Worktrees", picker.pick, {desc = "Switch git worktree (swaps workspaces)"})
  local function _55_(_54_)
    local fargs = _54_.fargs
    return run(fargs)
  end
  vim.api.nvim_create_user_command("Wt", _55_, {nargs = "*", complete = complete(nil), desc = "Run Worktrunk and open the workspace after a switch"})
  local function _57_(_56_)
    local fargs = _56_.fargs
    return run(create_args(fargs))
  end
  vim.api.nvim_create_user_command("WtCreate", _57_, {nargs = "+", complete = complete(create_args), desc = "Create a branch and open its worktree workspace"})
  local function _59_(_58_)
    local fargs = _58_.fargs
    local bang = _58_.bang
    return run(remove_args(fargs, bang))
  end
  return vim.api.nvim_create_user_command("WtRemove", _59_, {nargs = "*", bang = true, complete = complete(remove_args), desc = "Remove worktrees, the current one by default (! discards uncommitted changes)"})
end
return {setup = setup}
