-- Generated from fnl/config/autocmds.fnl by make fennel. Edit the Fennel source.
local function annotate(render, unload, restore, persist)
  local group_1_ = vim.api.nvim_create_augroup("config.annotate", {clear = true})
  local function _2_(ev)
    if render.state[ev.buf] then
      render.refresh(0)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("CursorMoved", {callback = _2_, group = group_1_})
  local function _4_(ev)
    if ((ev.win ~= 0) and vim.api.nvim_win_is_valid(ev.win) and render.state[vim.api.nvim_win_get_buf(ev.win)]) then
      render.refresh(ev.win)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinScrolled", {callback = _4_, group = group_1_})
  local function _6_()
    render.highlights()
    return nil
  end
  vim.api.nvim_create_autocmd("ColorScheme", {callback = _6_, group = group_1_})
  local function _7_(ev)
    unload(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd({"BufUnload", "BufWipeout"}, {callback = _7_, group = group_1_})
  local function _8_(ev)
    unload(ev.buf)
    restore(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadPost", {callback = _8_, group = group_1_})
  local function _9_(ev)
    persist(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufWritePost", {callback = _9_, group = group_1_})
  return nil
end
local function statusline(line, paint, update_branch, zoomed_tabs)
  do
    local group_10_ = vim.api.nvim_create_augroup("config.statusline.modes", {clear = true})
    local function _11_()
      paint()
      return nil
    end
    vim.api.nvim_create_autocmd("ColorScheme", {callback = _11_, group = group_10_})
  end
  do
    local group_12_ = vim.api.nvim_create_augroup("config.statusline", {clear = true})
    local function _13_(ev)
      update_branch(ev.buf)
      return nil
    end
    vim.api.nvim_create_autocmd({"BufEnter", "FocusGained", "DirChanged"}, {callback = _13_, group = group_12_})
  end
  local group_14_ = vim.api.nvim_create_augroup("config.statusline.redraw", {clear = true})
  local function _15_(ev)
    line.track_progress(ev.data)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspProgress", {callback = _15_, group = group_14_})
  local function _16_(ev)
    line.forget_client(ev.data.client_id)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspDetach", {callback = _16_, group = group_14_})
  vim.api.nvim_create_autocmd("User", {pattern = "MiniDiffUpdated", command = "redrawstatus", group = group_14_})
  local function _17_(ev)
    zoomed_tabs[ev.data.tab] = (ev.data.zoomed or nil)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _17_, group = group_14_})
  return nil
end
return {annotate = annotate, statusline = statusline}
