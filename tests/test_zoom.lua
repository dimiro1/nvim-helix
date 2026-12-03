local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.o.lines, child.o.columns = 40, 120
    end,
    post_once = child.stop,
  },
})

local eq = MiniTest.expect.equality

-- Three tiled windows with a resized column, focus in the top right one.
local function three_splits()
  child.lua([[
    vim.cmd.edit('init.lua')
    vim.cmd('vsplit | split')
    vim.cmd('vertical resize 30')
    _G.origin = vim.api.nvim_get_current_win()
  ]])
end

local function layout()
  return child.lua_get([[{
    tree = vim.fn.winlayout(),
    widths = vim.tbl_map(vim.api.nvim_win_get_width, vim.api.nvim_tabpage_list_wins(0)),
    heights = vim.tbl_map(vim.api.nvim_win_get_height, vim.api.nvim_tabpage_list_wins(0)),
  }]])
end

local function tabs()
  return child.lua_get([[#vim.api.nvim_list_tabpages()]])
end

T['Ctrl-w m zooms the current window to the only one on screen'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 2)
  eq(child.lua_get([[#vim.api.nvim_tabpage_list_wins(0)]]), 1)
  eq(child.lua_get([[vim.api.nvim_buf_get_name(0):match('[^/]+$')]]), 'init.lua')
  eq(child.lua_get([[require('config.zoom').is_zoom()]]), true)
end

T['the zoom tab stays hidden'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  eq(child.o.showtabline, 0)
end

T['Ctrl-w m again restores the exact layout and focus'] = function()
  three_splits()
  local before = layout()
  child.type_keys('<C-w>', 'm')
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
  eq(layout(), before)
  eq(child.lua_get([[vim.api.nvim_get_current_win() == _G.origin]]), true)
end

T['Space w m toggles zoom through the window menu'] = function()
  three_splits()
  child.type_keys('<Space>', 'w', 'm')
  eq(tabs(), 2)
  child.type_keys('<Space>', 'w', 'm')
  eq(tabs(), 1)
end

T['unzoom carries the cursor back to the original window'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.api.nvim_win_set_cursor(0, { 20, 4 })]])
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[vim.api.nvim_win_get_cursor(_G.origin)]]), { 20, 4 })
end

T['unzoom carries a buffer switched to while zoomed'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd.edit('Makefile')]])
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(_G.origin)):match('[^/]+$')]]), 'Makefile')
end

T['unzoom leaves the other windows on their buffers'] = function()
  three_splits()
  local others = child.lua_get([[(function()
    local out = {}
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if w ~= _G.origin then out[#out + 1] = vim.api.nvim_win_get_buf(w) end
    end
    return out
  end)()]])
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd.edit('Makefile')]])
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[(function()
    local out = {}
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if w ~= _G.origin then out[#out + 1] = vim.api.nvim_win_get_buf(w) end
    end
    return out
  end)()]]), others)
end

T['unzoom carries the focused window when the zoom was split'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('split | edit Makefile')]])
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
  eq(child.lua_get([[vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(_G.origin)):match('[^/]+$')]]), 'Makefile')
end

T['a lone window does not zoom'] = function()
  child.lua([[vim.cmd.edit('init.lua')]])
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
  eq(child.lua_get([[require('config.zoom').is_zoom()]]), false)
end

T['a lone window beside a float does not zoom'] = function()
  child.lua([[
    vim.cmd.edit('init.lua')
    vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false,
      { relative = 'editor', row = 1, col = 1, width = 10, height = 3 })
  ]])
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
end

T['a floating window does not zoom'] = function()
  three_splits()
  child.lua([[
    vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true,
      { relative = 'editor', row = 1, col = 1, width = 10, height = 3 })
  ]])
  child.lua([[require('config.zoom').toggle()]])
  eq(tabs(), 1)
end

T['unzoom from a float inside the zoom closes it without carrying the float'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[
    local scratch = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_open_win(scratch, true, { relative = 'editor', row = 1, col = 1, width = 10, height = 3 })
    require('config.zoom').toggle()
  ]])
  eq(tabs(), 1)
  eq(child.lua_get([[vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(_G.origin)):match('[^/]+$')]]), 'init.lua')
end

T['unzoom survives the original window closing while zoomed'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.api.nvim_win_close(_G.origin, true)]])
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
  eq(child.lua_get([[#vim.api.nvim_tabpage_list_wins(0)]]), 2)
end

T['unzoom keeps the zoom as a plain tab once its layout tab is gone'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('tabonly')]])
  child.type_keys('<C-w>', 'm')
  eq(tabs(), 1)
  eq(child.lua_get([[require('config.zoom').is_zoom()]]), false)
end

T['a workspace save ends every zoom before the session is written'] = function()
  three_splits()
  local before = layout()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.api.nvim_exec_autocmds('User', { pattern = 'WorkspaceSave', data = { root = vim.fn.getcwd() } })]])
  eq(tabs(), 1)
  eq(layout(), before)
  eq(child.lua_get([[vim.api.nvim_get_current_win() == _G.origin]]), true)
end

T['a workspace save also ends a zoom on a tab not in view'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('tabnew')]])
  eq(tabs(), 3)
  child.lua([[vim.api.nvim_exec_autocmds('User', { pattern = 'WorkspaceSave', data = { root = vim.fn.getcwd() } })]])
  eq(tabs(), 2)
  eq(child.lua_get([[require('config.zoom').is_zoom()]]), false)
  eq(child.lua_get([[#vim.api.nvim_tabpage_list_wins(0)]]), 1)
end

T['Ctrl-w m is mapped with a description for the window infobox'] = function()
  eq(child.lua_get([[vim.fn.maparg('<C-w>m', 'n', false, true).desc]]), 'Zoom window (toggle)')
end

T['Ctrl-w m shadows no native window command'] = function()
  local tags = child.lua_get([[vim.fn.getcompletion('CTRL-W_', 'help')]])
  eq(vim.tbl_contains(tags, 'CTRL-W_o'), true)
  eq(vim.tbl_contains(tags, 'CTRL-W_m'), false)
end

return T
