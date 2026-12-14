-- Picker entry points and shared fzf-lua configuration. The keymap `pick`
-- helper reaches both the pickers defined here and those re-exported below.
local M = {}

local function fzf()
  return require('fzf-lua')
end

local function root()
  return require('config.worktrees').workspace_root()
end

local function preview_contents(path)
  local stat = vim.uv.fs_stat(path)
  if not stat then return end
  if stat.type == 'directory' then
    local ok, names = pcall(vim.fn.readdir, path)
    if ok then return vim.tbl_map(vim.fn.strtrans, names) end
    return
  end
  if stat.type ~= 'file' or stat.size > 10 * 1024 * 1024 then return end
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then return end
  for _, line in ipairs(lines) do
    if line:find('\n', 1, true) then return end
  end
  return lines, vim.filetype.match({ filename = path })
end

-- Keep one scratch buffer per picker. Terminal previews copy its contents,
-- so their picker callbacks also dispose of it explicitly.
function M.path_preview()
  local buf
  local function preview(path)
    local lines, filetype = preview_contents(path)
    if not lines then return {} end
    if not buf or not vim.api.nvim_buf_is_loaded(buf) then
      buf = vim.api.nvim_create_buf(false, true)
      vim.bo[buf].bufhidden = 'wipe'
    end

    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    filetype = filetype or ''
    if vim.bo[buf].filetype ~= filetype then
      vim.treesitter.stop(buf)
      vim.bo[buf].syntax = ''
      vim.bo[buf].filetype = filetype
    end
    return { buf = buf }
  end

  local function close()
    if buf and vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
    buf = nil
  end

  return preview, close
end

-- Prompt labels: every name-driven picker announces itself with a `Name> `
-- prompt so the surface reads the same everywhere. The modules that build their
-- own picker calls (commands, zoxide) read their label from
-- here too, so this table is the one place the standard lives. Contextual
-- pickers opt out — the explorer shows its directory and the port picker its
-- port — and `resume` inherits the prompt of whatever it reopens.
M.PROMPTS = {
  files = 'Files> ',
  files_cwd = 'Files (cwd)> ',
  buffers = 'Buffers> ',
  jumps = 'Jumps> ',
  changed_files = 'Changed files> ',
  document_symbols = 'Symbols> ',
  workspace_symbols = 'Workspace symbols> ',
  diagnostics_buffer = 'Diagnostics> ',
  diagnostics_workspace = 'Workspace diagnostics> ',
  global_search = 'Search> ',
  command_palette = 'Commands> ',
  definitions = 'Definitions> ',
  type_definitions = 'Type definitions> ',
  implementations = 'Implementations> ',
  references = 'References> ',
  zoxide = 'Zoxide> ',
  worktrees = 'Worktrees> ',
}

-- Space mode pickers; hidden = true shows dotfiles while .gitignore is still
-- respected.
function M.files() fzf().files({ cwd = root(), hidden = true, prompt = M.PROMPTS.files }) end
function M.files_cwd() fzf().files({ cwd = vim.uv.cwd(), hidden = true, prompt = M.PROMPTS.files_cwd }) end
function M.buffers() fzf().buffers({ prompt = M.PROMPTS.buffers }) end
function M.jumps() fzf().jumps({ prompt = M.PROMPTS.jumps }) end
function M.changed_files() fzf().git_status({ cwd = root(), prompt = M.PROMPTS.changed_files }) end
function M.document_symbols() fzf().lsp_document_symbols({ prompt = M.PROMPTS.document_symbols }) end
function M.workspace_symbols() fzf().lsp_live_workspace_symbols({ prompt = M.PROMPTS.workspace_symbols }) end
function M.diagnostics_buffer() fzf().diagnostics_document({ prompt = M.PROMPTS.diagnostics_buffer }) end
function M.diagnostics_workspace() fzf().diagnostics_workspace({ prompt = M.PROMPTS.diagnostics_workspace }) end
function M.global_search() fzf().live_grep({ cwd = root(), prompt = M.PROMPTS.global_search }) end
function M.command_palette() require('config.commands').pick() end
function M.resume() fzf().resume() end

-- Goto-mode LSP jumps: jump straight to a single result and open the picker
-- only when there are several.
function M.definitions() fzf().lsp_definitions({ jump1 = true, prompt = M.PROMPTS.definitions }) end
function M.type_definitions() fzf().lsp_typedefs({ jump1 = true, prompt = M.PROMPTS.type_definitions }) end
function M.implementations() fzf().lsp_implementations({ jump1 = true, prompt = M.PROMPTS.implementations }) end
function M.references() fzf().lsp_references({ jump1 = false, prompt = M.PROMPTS.references }) end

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

---Format uncommitted line counts and divergence from the default branch.
---@param wt WorktrunkStatus
---@return string status Empty when there are no nonzero counts.
function M.worktree_status(wt)
  local parts = {}
  local diff = {}
  if (wt.added or 0) > 0 then
    diff[#diff + 1] = '+' .. wt.added
  end
  if (wt.deleted or 0) > 0 then
    diff[#diff + 1] = '-' .. wt.deleted
  end
  if #diff > 0 then
    parts[#parts + 1] = table.concat(diff, ' ') .. ' uncommitted'
  end
  local ahead, behind = wt.ahead or 0, wt.behind or 0
  local base = wt.base or 'the default branch'
  if ahead > 0 and behind > 0 then
    parts[#parts + 1] = ('%d ahead, %d behind %s'):format(ahead, behind, base)
  elseif ahead > 0 then
    parts[#parts + 1] = ('%d ahead of %s'):format(ahead, base)
  elseif behind > 0 then
    parts[#parts + 1] = ('%d behind %s'):format(behind, base)
  end
  return table.concat(parts, ' · ')
end

---Format one picker row per entry, preserving order and aligning the columns.
---@param entries WorktrunkEntry[]
---@param current? string Canonical root to mark as the current workspace.
---@return string[] labels
function M.worktree_labels(entries, current)
  local workspaces = require('config.worktrees')
  local rows, widths = {}, { 0, 0 }
  for i, wt in ipairs(entries) do
    rows[i] = { wt.branch or wt.head or 'detached', vim.fn.fnamemodify(wt.path, ':~') }
    for col = 1, 2 do
      widths[col] = math.max(widths[col], vim.fn.strdisplaywidth(rows[i][col]))
    end
  end
  local out = {}
  for i, wt in ipairs(entries) do
    local cells = {}
    for col = 1, 2 do
      cells[col] = rows[i][col] .. (' '):rep(widths[col] - vim.fn.strdisplaywidth(rows[i][col]))
    end
    if current and workspaces.canonical(wt.path) == current then
      cells[#cells + 1] = '(current)'
    end
    local status = M.worktree_status(wt)
    if status ~= '' then
      cells[#cells + 1] = status
    end
    out[i] = vim.trim(table.concat(cells, '  '))
  end
  return out
end

---Open the worktree picker and switch workspaces when an entry is selected.
function M.worktrees()
  local workspaces = require('config.worktrees')
  local listed, err = require('config.worktrunk').list(workspaces.workspace_cwd())
  if not listed then return vim.notify(err or 'cannot list worktrees', vim.log.levels.ERROR) end
  local entries = vim.tbl_filter(function(wt)
    return not wt.bare
  end, listed)
  if #entries == 0 then
    return vim.notify('no git worktrees here', vim.log.levels.WARN)
  end
  local current = workspaces.canonical(workspaces.current_root())
  local labels = M.worktree_labels(entries, current)
  local items = {}
  for i, wt in ipairs(entries) do
    items[i] = { path = wt.path, label = labels[i] }
  end
  vim.ui.select(items, {
    kind = 'worktree',
    prompt = M.PROMPTS.worktrees,
    format_item = function(item) return item.label end,
  }, function(item)
    if item then workspaces.switch(item.path) end
  end)
end

-- Pickers implemented in their own modules, re-exported under their picker name
-- so the keymap `pick` helper reaches them the same way it reaches the core set.
function M.directories() require('config.explorer').directories() end
function M.explorer_buffer_dir() require('config.explorer').explorer_buffer_dir() end
function M.zoxide() require('config.zoxide').pick() end

return M
