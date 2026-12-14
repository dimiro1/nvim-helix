-- Generated from fnl/config/autocmds.fnl by make fennel. Edit the Fennel source.
local function statusline(line, paint, update_branch, zoomed_tabs)
  do
    local group_1_ = vim.api.nvim_create_augroup("config.statusline.modes", {clear = true})
    local function _2_()
      paint()
      return nil
    end
    vim.api.nvim_create_autocmd("ColorScheme", {callback = _2_, group = group_1_})
  end
  do
    local group_3_ = vim.api.nvim_create_augroup("config.statusline", {clear = true})
    local function _4_(ev)
      update_branch(ev.buf)
      return nil
    end
    vim.api.nvim_create_autocmd({"BufEnter", "FocusGained", "DirChanged"}, {callback = _4_, group = group_3_})
  end
  local group_5_ = vim.api.nvim_create_augroup("config.statusline.redraw", {clear = true})
  local function _6_(ev)
    line.track_progress(ev.data)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspProgress", {callback = _6_, group = group_5_})
  local function _7_(ev)
    line.forget_client(ev.data.client_id)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspDetach", {callback = _7_, group = group_5_})
  vim.api.nvim_create_autocmd("User", {pattern = "MiniDiffUpdated", command = "redrawstatus", group = group_5_})
  local function _8_(ev)
    zoomed_tabs[ev.data.tab] = (ev.data.zoomed or nil)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _8_, group = group_5_})
  return nil
end
return {statusline = statusline}
