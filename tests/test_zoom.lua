-- Verify that zooming a split preserves its view and surrounding layout.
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
  child.lua([[
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.fn['repeat']({ 'cursor target' }, 30))
    vim.api.nvim_set_current_buf(buf)
  ]])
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

T[':Zoom toggles zoom like Ctrl-w m'] = function()
  three_splits()
  local before = layout()
  child.cmd('Zoom')
  eq(tabs(), 2)
  eq(child.lua_get([[require('config.zoom').is_zoom()]]), true)
  child.cmd('Zoom')
  eq(tabs(), 1)
  eq(layout(), before)
end

T[':Zoom takes no arguments'] = function()
  eq(child.lua_get([[vim.api.nvim_get_commands({}).Zoom.nargs]]), '0')
  eq(child.lua_get([[pcall(vim.cmd, 'Zoom now')]]), false)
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

T['saving a real workspace session stores the layout, not the zoom'] = function()
  three_splits()
  local before = layout()
  child.type_keys('<C-w>', 'm')
  child.lua([[
    _G.root = vim.fn.tempname()
    vim.fn.mkdir(_G.root, 'p')
    require('config.worktrees').save_session(_G.root)
  ]])
  eq(tabs(), 1)
  eq(layout(), before)
  local session = child.lua_get([[table.concat(vim.fn.readfile(require('config.worktrees').session_file(_G.root)), '\n')]])
  eq(session:find('tabnew', 1, true), nil)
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

T['repeating setup while zoomed preserves the view and one save hook'] = function()
  three_splits()
  local before = layout()
  child.cmd('Zoom')
  child.lua([[
    local zoom = require('config.zoom')
    zoom.setup()
    zoom.setup()
    assert(zoom.is_zoom())
    local hooks = vim.api.nvim_get_autocmds({ group = 'config.zoom', event = 'User', pattern = 'WorkspaceSave' })
    assert(#hooks == 1)
    vim.api.nvim_exec_autocmds('User', { pattern = 'WorkspaceSave' })
  ]])
  eq(tabs(), 1)
  eq(layout(), before)
end

T['switching away while zoomed restores the split and latest file on return'] = function()
  eq(child.lua([[
    local workspaces = require('config.worktrees')
    local base = vim.fn.tempname()
    local home, away = base .. '/home', base .. '/away'
    vim.fn.mkdir(home, 'p')
    vim.fn.mkdir(away, 'p')
    for _, name in ipairs({ 'left.txt', 'right.txt', 'latest.txt' }) do
      vim.fn.writefile({ name, 'second line' }, home .. '/' .. name)
    end
    vim.cmd.cd(vim.fn.fnameescape(home))
    vim.cmd('edit left.txt | vsplit right.txt')
    vim.cmd.Zoom()
    assert(require('config.zoom').is_zoom())
    vim.cmd.edit('latest.txt')
    vim.api.nvim_win_set_cursor(0, { 2, 1 })
    assert(workspaces.switch(away, function() end))
    assert(workspaces.switch(home))
    local files = vim.tbl_map(function(win)
      return vim.fs.basename(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)))
    end, vim.api.nvim_tabpage_list_wins(0))
    workspaces.delete_session(workspaces.canonical(home))
    workspaces.delete_session(workspaces.canonical(away))
    return { #vim.api.nvim_list_tabpages(), vim.fn.winlayout()[1], files,
      vim.fn.expand('%:t'), vim.fn.line('.'), require('config.zoom').is_zoom() }
  ]]), { 1, 'row', { 'left.txt', 'latest.txt' }, 'latest.txt', 2, false })
end

-- Records every User WindowZoom as { zoomed, tab is the zoom tab }.
local function record_events()
  child.lua([[
    _G.events = {}
    vim.api.nvim_create_autocmd('User', {
      pattern = 'WindowZoom',
      callback = function(args)
        table.insert(_G.events, { zoomed = args.data.zoomed, tab = args.data.tab })
      end,
    })
  ]])
end

T['zooming announces the zoom tab'] = function()
  three_splits()
  record_events()
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[#_G.events]]), 1)
  eq(child.lua_get([[_G.events[1].zoomed]]), true)
  eq(child.lua_get([[_G.events[1].tab == vim.api.nvim_get_current_tabpage()]]), true)
end

T['unzooming announces the end of the zoom tab'] = function()
  three_splits()
  record_events()
  child.type_keys('<C-w>', 'm')
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[#_G.events]]), 2)
  eq(child.lua_get([[_G.events[2].zoomed]]), false)
  eq(child.lua_get([[_G.events[2].tab == _G.events[1].tab]]), true)
  eq(child.lua_get([[vim.api.nvim_tabpage_is_valid(_G.events[2].tab)]]), false)
end

T['a zoom kept as a plain tab is announced as ended'] = function()
  three_splits()
  record_events()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('tabonly')]])
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[_G.events[2].zoomed]]), false)
  eq(child.lua_get([[_G.events[2].tab == vim.api.nvim_get_current_tabpage()]]), true)
end

T['a workspace save announces each zoom it ends'] = function()
  three_splits()
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('tabnew')]])
  record_events()
  child.lua([[vim.api.nvim_exec_autocmds('User', { pattern = 'WorkspaceSave', data = { root = vim.fn.getcwd() } })]])
  eq(child.lua_get([[vim.tbl_map(function(e) return e.zoomed end, _G.events)]]), { false })
end

T['a refused zoom announces nothing'] = function()
  child.lua([[vim.cmd.edit('init.lua')]])
  record_events()
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get([[#_G.events]]), 0)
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
