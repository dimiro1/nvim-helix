-- File explorer (Space-e / Space-.): a picker over one directory's entries —
-- `../` first, then directories, then files; Enter descends into directories
-- or opens files. No file operations: those belong to the terminal, like git.
local M = {}

-- Names in `dir` that .gitignore rules ignore (empty outside git repos;
-- check-ignore's "not a repository" stderr never matches real names).
local function gitignored(dir, names)
  if #names == 0 then
    return {}
  end
  local out = vim.fn.systemlist({ 'git', '-C', dir, 'check-ignore', '--stdin' }, names)
  local ignored = {}
  for _, name in ipairs(out) do
    ignored[name] = true
  end
  return ignored
end

-- Listing: { '../', dirs…/, files… }, each group alphabetical. `.git` and
-- anything .gitignore ignores is hidden, like the pickers.
function M.dir_entries(dir)
  local names = {}
  for name in vim.fs.dir(dir) do
    if name ~= '.git' then
      names[#names + 1] = name
    end
  end
  local ignored = gitignored(dir, names)
  local dirs, files = {}, {}
  for _, name in ipairs(names) do
    if not ignored[name] then
      if vim.fn.isdirectory(dir .. '/' .. name) == 1 then
        dirs[#dirs + 1] = name .. '/'
      else
        files[#files + 1] = name
      end
    end
  end
  table.sort(dirs)
  table.sort(files)
  local out = { '../' }
  vim.list_extend(out, dirs)
  return vim.list_extend(out, files)
end

function M.explorer(dir)
  dir = vim.fs.normalize(dir, { plain = true })
  local preview, close_preview = require('config.pickers').path_preview()
  vim.ui.select(M.dir_entries(dir), {
    prompt = vim.fn.fnamemodify(dir, ':~') .. '/',
    kind = 'explorer',
    format_item = vim.fn.strtrans,
    preview_item = function(entry) return preview(vim.fs.joinpath(dir, entry)) end,
  }, function(entry)
    close_preview()
    if not entry then return end
    local path = vim.fs.joinpath(dir, entry)
    if entry:sub(-1) == '/' then
      M.explorer(path)
    else
      vim.cmd.edit({ args = { path }, magic = { file = false, bar = false } })
    end
  end)
end

-- Recursive directory list for the whole workspace, derived from rg's
-- gitignore-respecting file walk ('.' = the root itself; empty dirs and
-- dirs with only ignored files don't appear).
function M.directory_entries(root)
  local files = vim.system({ 'rg', '--files', '--hidden', '-g', '!.git', '-0' }, { cwd = root }):wait()
  local dirs = {}
  for path in vim.gsplit(files.stdout or '', '\0', { plain = true, trimempty = true }) do
    dirs[vim.fs.dirname(path)] = true
  end
  local entries = vim.tbl_keys(dirs)
  table.sort(entries)
  return entries
end

-- Space-e: fuzzy search over every directory under the workspace root;
-- Enter lands in the level explorer at the chosen directory.
function M.directories()
  local root = require('config.worktrees').workspace_root()
  local entries = M.directory_entries(root)
  if #entries == 0 then return end
  vim.ui.select(entries, {
    prompt = vim.fn.fnamemodify(root, ':~') .. '/**/',
    kind = 'directories',
    format_item = vim.fn.strtrans,
  }, function(dir)
    if dir then M.explorer(vim.fs.joinpath(root, dir)) end
  end)
end

function M.explorer_buffer_dir()
  M.explorer(require('config.worktrees').buffer_dir())
end

function M.browse_workspace()
  vim.cmd.edit({
    args = { require('config.worktrees').workspace_root() },
    magic = { file = false, bar = false },
  })
end

return M
