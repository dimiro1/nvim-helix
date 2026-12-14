-- Generated from fnl/config/worktrees.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local escape = vim.fn.fnameescape
local function emit(event, data)
  return api.nvim_exec_autocmds("User", {pattern = event, data = data, modeline = false})
end
local function buffer_dir(handle)
  local buf = (handle or 0)
  local name = api.nvim_buf_get_name(buf)
  if (name == "") then
    return assert(vim.uv.cwd())
  elseif (vim.bo[buf].filetype == "directory") then
    return vim.fs.normalize(name, {plain = true})
  else
    return vim.fs.dirname(name)
  end
end
local function workspace_root()
  local dir = buffer_dir()
  return (vim.fs.root(dir, ".git") or ((vim.bo.filetype == "directory") and dir) or assert(vim.uv.cwd()))
end
local function workspace_cwd()
  if (vim.bo.filetype == "directory") then
    return vim.fn.getcwd(0)
  else
    return assert(vim.uv.cwd())
  end
end
local function current_root()
  local cwd = workspace_cwd()
  return (vim.fs.root(cwd, ".git") or cwd)
end
local function canonical(path)
  local normalized = vim.fs.normalize(path)
  return (vim.uv.fs_realpath(normalized) or normalized)
end
local function session_file(root)
  local dir = (vim.fn.stdpath("state") .. "/worktrees")
  vim.fn.mkdir(dir, "p")
  return (dir .. "/" .. string.gsub(canonical(root), "[/\\:]", "%%") .. ".vim")
end
local function save_session(root)
  emit("WorkspaceSave", {root = canonical(root)})
  vim.cmd(("mksession! " .. escape(session_file(root))))
  return nil
end
local function delete_session(root)
  vim.fn.delete(session_file(root))
  return nil
end
local function home_path(path)
  return escape(vim.fn.fnamemodify(path, ":~"))
end
local function relocate_paths(content, old, new)
  local paths = {{escape(old), escape(new)}, {old, new}, {home_path(old), home_path(new)}}
  local function rewrite(text, index)
    local case_3_ = paths[index]
    if ((_G.type(case_3_) == "table") and (nil ~= case_3_[1]) and (nil ~= case_3_[2])) then
      local before = case_3_[1]
      local after = case_3_[2]
      local parts = vim.split(text, before, {plain = true})
      local function _4_(_241)
        return rewrite(_241, (index + 1))
      end
      return table.concat(vim.tbl_map(_4_, parts), after)
    else
      local _ = case_3_
      return text
    end
  end
  return rewrite(content, 1)
end
local function move_session(old, new)
  local source = session_file(old)
  local target = session_file(new)
  if ((source == target) or (0 == vim.fn.filereadable(source))) then
    return true
  else
    local content = table.concat(vim.fn.readfile(source), "\n")
    local lines = vim.split(relocate_paths(content, old, new), "\n", {plain = true})
    local case_6_, case_7_ = pcall(vim.fn.writefile, lines, target)
    if ((case_6_ == true) and (case_7_ == 0)) then
      vim.fn.delete(source)
      return true
    else
      local _ = case_6_
      return nil, "cannot relocate workspace session"
    end
  end
end
local function modified_buffers()
  local tbl_26_ = {}
  local i_27_ = 0
  for _, buf in ipairs(api.nvim_list_bufs()) do
    local val_28_
    do
      local opts = vim.bo[buf]
      if (opts.buflisted and opts.modified) then
        val_28_ = buf
      else
        val_28_ = nil
      end
    end
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
local workspaces = {buffer_dir = buffer_dir, workspace_root = workspace_root, workspace_cwd = workspace_cwd, current_root = current_root, canonical = canonical, session_file = session_file, save_session = save_session, move_session = move_session, delete_session = delete_session, modified_buffers = modified_buffers, on_first_visit = nil}
local function setup(opts)
  local _13_
  do
    local t_12_ = opts
    if (nil ~= t_12_) then
      t_12_ = t_12_.on_first_visit
    else
    end
    _13_ = t_12_
  end
  if _13_ then
    workspaces.on_first_visit = opts.on_first_visit
    return nil
  else
    return nil
  end
end
local function refuse(message)
  vim.notify(message, vim.log.levels.ERROR)
  return false
end
local function enter(from, target, leave, visit)
  if (#modified_buffers() > 0) then
    return refuse("unsaved buffers \226\128\148 write or discard them before switching worktrees")
  elseif (1 ~= vim.fn.isdirectory(target)) then
    return refuse(("worktree directory is unavailable at " .. target))
  else
    local data = {from = from, to = target}
    emit("WorkspaceLeave", data)
    leave(from)
    vim.cmd("silent! %bdelete")
    vim.cmd.cd(escape(target))
    local session = session_file(target)
    local first_visit = (visit or workspaces.on_first_visit)
    if (1 == vim.fn.filereadable(session)) then
      vim.cmd(("silent! source " .. escape(session)))
    elseif first_visit then
      first_visit()
    else
    end
    emit("WorkspaceEnter", data)
    return true
  end
end
local function switch(target, visit)
  local from = canonical(current_root())
  local to = canonical(target)
  return ((from == to) or enter(from, to, save_session, visit))
end
local function evacuate(gone, target)
  return enter(canonical(gone), canonical(target), delete_session, nil)
end
workspaces["setup"] = setup
workspaces["switch"] = switch
workspaces["evacuate"] = evacuate
return workspaces
