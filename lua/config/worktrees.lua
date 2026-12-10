-- Worktree workspaces: each git worktree owns a saved editing
-- state — buffers, windows, tabs (a Workspace, see CONTEXT.md). Switching
-- saves the current workspace via :mksession and restores the target's;
-- first visit opens the file picker.
--
-- Integrations follow switches through User autocmds, all with `data`:
--   WorkspaceSave  { root }      before a session is written; drop anything
--                                a session cannot restore
--   WorkspaceLeave { from, to }  before leaving; `from` may no longer exist
--   WorkspaceEnter { from, to }  after the target's session or first visit
local M = {}

local function emit(event, data)
  vim.api.nvim_exec_autocmds('User', { pattern = event, data = data, modeline = false })
end

---Return the directory represented by a named buffer, or the cwd for a nameless buffer.
---@param buf? integer Buffer handle. Defaults to the current buffer.
---@return string directory
function M.buffer_dir(buf)
  buf = buf or 0
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then return assert(vim.uv.cwd()) end
  if vim.bo[buf].filetype == 'directory' then
    return vim.fs.normalize(name, { plain = true })
  end
  return vim.fs.dirname(name)
end

---Return the workspace root for pickers relative to the focused buffer.
---@return string root Git root, browsed directory, or process cwd.
function M.workspace_root()
  local dir = M.buffer_dir()
  return vim.fs.root(dir, '.git') or (vim.bo.filetype == 'directory' and dir or assert(vim.uv.cwd()))
end

---Use the window cwd for workspace operations while browsing a directory.
---The directory buffer has its own cwd for file navigation.
---@return string cwd
function M.workspace_cwd()
  return vim.bo.filetype == 'directory' and vim.fn.getcwd(0) or assert(vim.uv.cwd())
end

---Return the workspace root that a switch will save and leave.
---@return string root Git root containing the workspace cwd, or the cwd itself.
function M.current_root()
  local cwd = M.workspace_cwd()
  return vim.fs.root(cwd, '.git') or cwd
end

---Normalize paths and resolve symlinks so a worktree has one workspace identity.
---@param path string
---@return string path Normalized path when it cannot be resolved on disk.
function M.canonical(path)
  local normalized = vim.fs.normalize(path)
  return vim.uv.fs_realpath(normalized) or normalized
end

---Return the path for a workspace's session, creating its state directory as needed.
---@param root string Worktree directory.
---@return string path Session file path, including for a first visit.
function M.session_file(root)
  local dir = vim.fn.stdpath('state') .. '/worktrees'
  vim.fn.mkdir(dir, 'p')
  return dir .. '/' .. M.canonical(root):gsub('[/\\:]', '%%') .. '.vim'
end

---Save the current layout for its workspace, after `WorkspaceSave` lets integrations drop what a session cannot restore.
---@param root string Root of the workspace being saved.
function M.save_session(root)
  emit('WorkspaceSave', { root = M.canonical(root) })
  vim.cmd('mksession! ' .. vim.fn.fnameescape(M.session_file(root)))
end

---Move a saved session and update its file paths after a worktree has moved.
---@param old string Previous workspace root.
---@param new string New workspace root.
---@return true? moved True if the session moved or there was nothing to move.
---@return string? err
function M.move_session(old, new)
  local source, target = M.session_file(old), M.session_file(new)
  if source == target or vim.fn.filereadable(source) == 0 then return true end
  local content = table.concat(vim.fn.readfile(source), '\n')
  local pairs_to_replace = {
    { vim.fn.fnameescape(old), vim.fn.fnameescape(new) },
    { old, new },
    { vim.fn.fnameescape(vim.fn.fnamemodify(old, ':~')), vim.fn.fnameescape(vim.fn.fnamemodify(new, ':~')) },
  }
  for _, pair in ipairs(pairs_to_replace) do
    content = content:gsub(pair[1]:gsub('(%W)', '%%%1'), function() return pair[2] end)
  end
  if vim.fn.writefile(vim.split(content, '\n', { plain = true }), target) ~= 0 then
    return nil, 'cannot relocate workspace session'
  end
  vim.fn.delete(source)
  return true
end

---Delete the saved session for a workspace.
---@param root string Workspace root.
function M.delete_session(root)
  vim.fn.delete(M.session_file(root))
end

---Find the listed buffers that would block a workspace switch.
---@return integer[] buffers Handles of listed, modified buffers.
function M.modified_buffers()
  return vim.tbl_filter(function(buf)
    return vim.bo[buf].buflisted and vim.bo[buf].modified
  end, vim.api.nvim_list_bufs())
end

---Run after entering a workspace that has no saved session.
---The default action opens the file picker at the new root.
function M.on_first_visit()
  require('config.pickers').files()
end

local function blocked()
  if #M.modified_buffers() == 0 then return false end
  vim.notify('unsaved buffers — write or discard them before switching worktrees', vim.log.levels.ERROR)
  return true
end

-- Leave `from` with `leave`, then restore the target's session, or run
-- `first_visit` when it has none.
local function enter(from, target, leave, first_visit)
  local data = { from = from, to = target }
  emit('WorkspaceLeave', data)
  leave()
  vim.cmd('silent! %bdelete')
  vim.cmd.cd(vim.fn.fnameescape(target)) -- feeds zoxide, refreshes branch

  local session = M.session_file(target)
  if vim.fn.filereadable(session) == 1 then
    vim.cmd('silent! source ' .. vim.fn.fnameescape(session))
  else
    (first_visit or M.on_first_visit)()
  end
  emit('WorkspaceEnter', data)
end

---Save the current workspace and restore the target workspace, or open the file picker on its first visit.
---@param target string Existing worktree directory.
---@param first_visit? fun() Runs instead of `on_first_visit` when the target has no saved session.
---@return boolean switched True if entered or already current, false if unsaved buffers blocked the switch.
function M.switch(target, first_visit)
  target = M.canonical(target)
  local current = M.canonical(M.current_root())
  if target == current then
    return true
  end
  if blocked() then return false end
  enter(current, target, function() M.save_session(current) end, first_visit)
  return true
end

---Enter another workspace after the current worktree was removed.
---The removed workspace's layout is discarded instead of saved.
---@param gone string Root of the removed workspace.
---@param target string Existing worktree directory.
---@return boolean entered False if unsaved buffers blocked leaving.
function M.evacuate(gone, target)
  if blocked() then return false end
  enter(M.canonical(gone), M.canonical(target), function() M.delete_session(gone) end)
  return true
end

return M
