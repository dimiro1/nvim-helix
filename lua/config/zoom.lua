-- Generated from fnl/config/zoom.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local function announce(tab, zoomed)
  return api.nvim_exec_autocmds("User", {pattern = "WindowZoom", data = {tab = tab, zoomed = zoomed}, modeline = false})
end
local function tiled_3f(win)
  return ("" == api.nvim_win_get_config(win).relative)
end
local function zoom_3f(tab)
  return (nil ~= vim.t[(tab or 0)].zoom_origin)
end
local function restore_view(win, origin)
  local view = api.nvim_win_call(win, vim.fn.winsaveview)
  api.nvim_win_set_buf(origin, api.nvim_win_get_buf(win))
  local function _1_()
    return vim.fn.winrestview(view)
  end
  return api.nvim_win_call(origin, _1_)
end
local function unzoom(tab)
  local origin = vim.t[tab].zoom_origin
  local win = api.nvim_tabpage_get_win(tab)
  local alive = api.nvim_win_is_valid(origin)
  if (alive and tiled_3f(win)) then
    restore_view(win, origin)
  else
  end
  if (1 == #api.nvim_list_tabpages()) then
    vim.t[tab]["zoom_origin"] = nil
  else
    if (alive and (tab == api.nvim_get_current_tabpage())) then
      api.nvim_set_current_win(origin)
    else
    end
    vim.cmd.tabclose(api.nvim_tabpage_get_number(tab))
  end
  return announce(tab, false)
end
local function toggle()
  if zoom_3f() then
    return unzoom(api.nvim_get_current_tabpage())
  else
    local win = api.nvim_get_current_win()
    if (tiled_3f(win) and (#vim.tbl_filter(tiled_3f, api.nvim_tabpage_list_wins(0)) > 1)) then
      vim.cmd("tab split")
      vim.t.zoom_origin = win
      return announce(api.nvim_get_current_tabpage(), true)
    else
      return nil
    end
  end
end
local function unzoom_all()
  for _, tab in ipairs(api.nvim_list_tabpages()) do
    if (api.nvim_tabpage_is_valid(tab) and zoom_3f(tab)) then
      unzoom(tab)
    else
    end
  end
  return nil
end
local function setup()
  api.nvim_create_user_command("Zoom", toggle, {desc = "Zoom window (toggle)"})
  local group_8_ = vim.api.nvim_create_augroup("config.zoom", {clear = true})
  local function _9_()
    unzoom_all()
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WorkspaceSave", callback = _9_, group = group_8_})
  return nil
end
return {setup = setup, toggle = toggle, is_zoom = zoom_3f, unzoom_all = unzoom_all}
