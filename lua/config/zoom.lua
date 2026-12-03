-- Window zoom on a hidden tab page: zooming is a :tab split of the current
-- window, so the original layout is never touched and returns exactly on
-- unzoom. 'showtabline' is 0 (ADR 0011), so the extra tab never shows.
--
-- Integrations follow zooms through a User autocmd, with `data`:
--   WindowZoom { tab, zoomed }  after a zoom tab opens (zoomed = true) or
--                               ends (false; `tab` may no longer exist)
local M = {}

local function emit(tab, zoomed)
  vim.api.nvim_exec_autocmds('User', { pattern = 'WindowZoom', data = { tab = tab, zoomed = zoomed }, modeline = false })
end

local function floating(win)
  return vim.api.nvim_win_get_config(win).relative ~= ''
end

---Whether a tab page is a zoom.
---@param tab? integer Tab page handle. Defaults to the current one.
---@return boolean
function M.is_zoom(tab)
  return vim.t[tab or 0].zoom_origin ~= nil
end

---Close a zoom tab page, carrying its window's buffer and view back to the window it zoomed.
---@param tab integer Zoom tab page handle.
local function unzoom(tab)
  local origin = vim.t[tab].zoom_origin
  local win = vim.api.nvim_tabpage_get_win(tab)
  local alive = vim.api.nvim_win_is_valid(origin)
  if alive and not floating(win) then
    local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
    vim.api.nvim_win_set_buf(origin, vim.api.nvim_win_get_buf(win))
    vim.api.nvim_win_call(origin, function() vim.fn.winrestview(view) end)
  end
  if #vim.api.nvim_list_tabpages() == 1 then
    -- the zoomed layout's tab is gone; this tab is all that is left
    vim.t[tab].zoom_origin = nil
    emit(tab, false)
    return
  end
  if alive and vim.api.nvim_get_current_tabpage() == tab then
    vim.api.nvim_set_current_win(origin)
  end
  vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
  emit(tab, false)
end

---Zoom the current window to fill the screen, or restore the layout it came from.
function M.toggle()
  if M.is_zoom() then
    unzoom(vim.api.nvim_get_current_tabpage())
    return
  end
  local win = vim.api.nvim_get_current_win()
  local tiled = vim.tbl_filter(function(w) return not floating(w) end, vim.api.nvim_tabpage_list_wins(0))
  if floating(win) or #tiled < 2 then
    return
  end
  vim.cmd('tab split')
  vim.t.zoom_origin = win
  emit(vim.api.nvim_get_current_tabpage(), true)
end

---Restore every zoomed layout.
function M.unzoom_all()
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    if vim.api.nvim_tabpage_is_valid(tab) and M.is_zoom(tab) then
      unzoom(tab)
    end
  end
end

-- A session would save the zoom as an ordinary tab page and lose the link
-- back to its layout, so zooms end before a workspace is saved.
function M.setup()
  vim.api.nvim_create_autocmd('User', {
    group = vim.api.nvim_create_augroup('config.zoom', {}),
    pattern = 'WorkspaceSave',
    callback = M.unzoom_all,
  })
  vim.api.nvim_create_user_command('Zoom', M.toggle, { desc = 'Zoom window (toggle)' })
end

return M
