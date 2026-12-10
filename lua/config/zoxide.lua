-- zoxide: terminal-style frecent directory jumping. `:Z {query}` jumps like
-- terminal z; `:Z` / Space-z offer a directory from the database. A DirChanged
-- hook feeds the database whenever Neovim changes directories.
local M = {}

local function available()
  return vim.fn.executable('zoxide') == 1
end

local function cd(dir)
  local ok = pcall(vim.cmd.cd, { args = { dir }, magic = { file = false, bar = false } })
  if not ok then
    vim.notify('zoxide could not change directory to ' .. dir, vim.log.levels.WARN)
    return false
  end
  vim.notify(vim.fn.fnamemodify(dir, ':~'))
  return true
end

function M.jump(words)
  if not available() then
    return vim.notify('zoxide not found on PATH', vim.log.levels.ERROR)
  end
  local out = vim.fn.systemlist(vim.list_extend({ 'zoxide', 'query' }, words))
  if vim.v.shell_error ~= 0 or out[1] == nil then
    return vim.notify('zoxide: no match for ' .. table.concat(words, ' '), vim.log.levels.WARN)
  end
  cd(out[1])
end

-- The single most frecent directory in the db, or nil when zoxide is absent
-- or the db is empty. `zoxide query` with no keywords ranks the whole db and
-- returns its top entry — the same one the picker floats first.
function M.top()
  if not available() then
    return nil
  end
  local out = vim.fn.systemlist({ 'zoxide', 'query' })
  if vim.v.shell_error ~= 0 or out[1] == nil or out[1] == '' then
    return nil
  end
  return out[1]
end

-- Neovide launched from the dock or an app launcher starts in $HOME with no
-- file to edit, so its cwd is incidental. Land in the top frecent directory
-- instead, where the pickers then open something useful. A file or directory
-- argument (`neovide foo.lua`) means the cwd was chosen on purpose — leave it.
function M.start_in_top()
  if not vim.g.neovide or vim.fn.argc() ~= 0 then
    return false
  end
  local dir = M.top()
  if dir == nil then
    return false
  end
  return cd(dir)
end

function M.pick()
  if not available() then
    return vim.notify('zoxide not found on PATH', vim.log.levels.ERROR)
  end
  local dirs = vim.fn.systemlist({ 'zoxide', 'query', '--list' })
  if vim.v.shell_error ~= 0 or #dirs == 0 then
    return vim.notify('zoxide: no recent directories', vim.log.levels.WARN)
  end
  local pickers = require('config.pickers')
  local preview, close_preview = pickers.path_preview()
  vim.ui.select(dirs, {
    kind = 'zoxide',
    prompt = pickers.PROMPTS.zoxide,
    format_item = function(dir)
      local path = vim.fn.fnamemodify(dir, ':~')
      local parent = vim.fs.dirname(path)
      if parent == '.' or parent == path then return path end
      return vim.fs.basename(path) .. '  ' .. parent
    end,
    preview_item = preview,
  }, function(dir)
    close_preview()
    if dir then cd(dir) end
  end)
end

function M.setup()
  vim.api.nvim_create_user_command('Z', function(cmd)
    if #cmd.fargs == 0 then
      M.pick()
    else
      M.jump(cmd.fargs)
    end
  end, { nargs = '*', desc = 'Jump to a recent directory (zoxide)' })

  local group = vim.api.nvim_create_augroup('config.zoxide', {})

  -- VimEnter, not setup time: under Neovide the UI attaches and sets
  -- g:neovide around when init runs, and argv is only fully known once
  -- startup completes.
  vim.api.nvim_create_autocmd('VimEnter', {
    group = group,
    callback = function()
      M.start_in_top()
    end,
  })

  if available() then
    vim.api.nvim_create_autocmd('DirChanged', {
      group = group,
      callback = function()
        vim.fn.system({ 'zoxide', 'add', vim.v.event.cwd })
      end,
    })
  end
end

return M
