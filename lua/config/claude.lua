-- Generated from fnl/config/claude.fnl by make fennel. Edit the Fennel source.
local function running()
  local ok, terminal = pcall(require, "claudecode.terminal")
  if (ok and terminal.get_active_terminal_bufnr()) then
    return terminal
  else
    return nil
  end
end
local resume = false
local function setup()
  local group_2_ = vim.api.nvim_create_augroup("config.claude", {clear = true})
  local function _3_()
    local terminal = running()
    resume = (terminal ~= nil)
    if terminal then
      terminal.close()
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WorkspaceLeave", callback = _3_, group = group_2_})
  local function _5_()
    if resume then
      resume = false
      local terminal = require("claudecode.terminal")
      terminal.ensure_visible(nil, "--continue")
      terminal.simple_toggle()
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WorkspaceEnter", callback = _5_, group = group_2_})
  return nil
end
return {setup = setup, running = running}
