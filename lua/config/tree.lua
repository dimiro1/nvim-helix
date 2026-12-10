-- Persistent project tree, separate from the fzf-lua directory pickers.
-- Only tree buffers override / and the width keys; editing grammar stays native.
local M = {}

function M.toggle()
  local api = require('nvim-tree.api')
  if api.tree.is_visible() then
    api.tree.close()
  else
    api.tree.open({ path = require('config.worktrees').workspace_root(), find_file = true })
  end
end

function M.start_filter()
  local api = require('nvim-tree.api')
  -- Live filtering only sees loaded nodes. Discover nested files before
  -- filtering so a collapsed directory does not conceal a matching file.
  api.tree.expand_all()
  api.filter.live.start()
end

function M.on_attach(buf)
  local api = require('nvim-tree.api')
  api.map.on_attach.default(buf)
  local function map(key, callback, desc)
    vim.keymap.set('n', key, callback, {
      buffer = buf, silent = true, nowait = true, desc = desc,
    })
  end
  map('/', M.start_filter, 'Filter tree by filename')
  map('>', function() api.tree.resize({ relative = 5 * vim.v.count1 }) end, 'Widen tree')
  map('<', function() api.tree.resize({ relative = -5 * vim.v.count1 }) end, 'Narrow tree')
end

-- Sessions cannot restore the tree's scratch buffers, and its root belongs to
-- the workspace being left, so it closes before either and reopens at the
-- new root if it was showing.
function M.follow_workspaces()
  local group = vim.api.nvim_create_augroup('config.tree.workspaces', {})
  local reopen = false
  local pending
  local function close() require('nvim-tree.api').tree.close_in_all_tabs() end
  vim.api.nvim_create_autocmd('User', { group = group, pattern = 'WorkspaceSave', callback = close })
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = 'WorkspaceLeave',
    callback = function()
      reopen = pending ~= nil or require('nvim-tree.api').tree.is_visible({ any_tabpage = true })
      pending = nil
      close()
    end,
  })
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = 'WorkspaceEnter',
    callback = function(args)
      if not reopen then return end
      reopen = false
      local entry = args.data
      pending = entry
      -- SessionLoadPost schedules nvim-tree's own restore ahead of this reopen.
      vim.schedule(function()
        if pending ~= entry then return end
        pending = nil
        local tree = require('nvim-tree.api').tree
        if not tree.is_visible() then
          tree.toggle({ path = entry.to, find_file = true, focus = false })
        end
      end)
    end,
  })
end

function M.setup()
  M.follow_workspaces()
  require('nvim-tree').setup({
    on_attach = M.on_attach,
    view = { width = 40 },
    sync_root_with_cwd = true,
    update_focused_file = { enable = true },
    actions = { change_dir = { enable = false } },
    renderer = { group_empty = true, icons = { show = { file = false } } },
    filters = { git_ignored = true, dotfiles = false, custom = { '^\\.git$' } },
    live_filter = { always_show_folders = false },
  })
end

return M
