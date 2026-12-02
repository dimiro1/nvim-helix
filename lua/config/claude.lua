-- Claude Code follows workspace switches. Its working directory is fixed
-- when it starts and conversations are stored per directory, so a running
-- Claude stops with the workspace it belongs to and restarts in the next
-- one, continuing that directory's latest conversation.
local M = {}

---Return claudecode.nvim's terminal module if a Claude terminal is running.
---@return table? terminal
function M.running()
  local ok, terminal = pcall(require, 'claudecode.terminal')
  if ok and terminal.get_active_terminal_bufnr() then return terminal end
end

function M.setup()
  local group = vim.api.nvim_create_augroup('config.claude', {})
  local resume = false
  -- Stopping before the session is saved also keeps the terminal out of it.
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = 'WorkspaceLeave',
    callback = function()
      local terminal = M.running()
      resume = terminal ~= nil
      if terminal then terminal.close() end
    end,
  })
  vim.api.nvim_create_autocmd('User', {
    group = group,
    pattern = 'WorkspaceEnter',
    callback = function()
      if not resume then return end
      resume = false
      local terminal = require('claudecode.terminal')
      -- Starts hidden: the toggle closes the window and keeps Claude running
      -- for :ClaudeCode to show.
      terminal.ensure_visible(nil, '--continue')
      terminal.simple_toggle()
    end,
  })
end

return M
