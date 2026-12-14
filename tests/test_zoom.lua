-- Generated from fnl/tests/test_zoom.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local eq = test.expect.equality
local function restart()
  child.restart({"-u", "init.lua"})
  child.o.lines = 40
  child.o.columns = 120
  return nil
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local api = child.api
local function splits()
  child.cmd("edit init.lua")
  child.cmd("vsplit | split | vertical resize 30")
  return api.nvim_get_current_win()
end
local function layout()
  local wins = api.nvim_tabpage_list_wins(0)
  return {tree = child.fn.winlayout(), widths = vim.tbl_map(api.nvim_win_get_width, wins), heights = vim.tbl_map(api.nvim_win_get_height, wins)}
end
local function tabs()
  return #api.nvim_list_tabpages()
end
local function toggle()
  return child.type_keys("<C-w>", "m")
end
local function zoomed_3f()
  local function _1_()
    return require("config.zoom").is_zoom()
  end
  return child.lua_func(_1_)
end
local function file(win)
  return vim.fs.basename(api.nvim_buf_get_name(api.nvim_win_get_buf(win)))
end
local function float(focus)
  return api.nvim_open_win(api.nvim_create_buf(false, true), focus, {relative = "editor", row = 1, col = 1, width = 10, height = 3})
end
local function save()
  return api.nvim_exec_autocmds("User", {pattern = "WorkspaceSave", data = {root = child.fn.getcwd()}})
end
local function _2_()
  splits()
  toggle()
  eq(tabs(), 2)
  eq(#api.nvim_tabpage_list_wins(0), 1)
  eq(file(0), "init.lua")
  eq(zoomed_3f(), true)
  return nil
end
T["Ctrl-w m zooms the current window to the only one on screen"] = _2_
local function _3_()
  splits()
  toggle()
  eq(child.o.showtabline, 0)
  return nil
end
T["the zoom tab stays hidden"] = _3_
local function _4_()
  local origin = splits()
  local before = layout()
  toggle()
  toggle()
  eq(tabs(), 1)
  eq(layout(), before)
  eq(api.nvim_get_current_win(), origin)
  return nil
end
T["Ctrl-w m again restores the exact layout and focus"] = _4_
local function _5_()
  splits()
  child.type_keys("<Space>", "w", "m")
  eq(tabs(), 2)
  child.type_keys("<Space>", "w", "m")
  eq(tabs(), 1)
  return nil
end
T["Space w m toggles zoom through the window menu"] = _5_
local function _6_()
  local origin = splits()
  local buf = api.nvim_create_buf(false, true)
  api.nvim_buf_set_lines(buf, 0, -1, false, vim.fn["repeat"]({"cursor target"}, 30))
  api.nvim_set_current_buf(buf)
  toggle()
  api.nvim_win_set_cursor(0, {20, 4})
  toggle()
  eq(api.nvim_win_get_cursor(origin), {20, 4})
  return nil
end
T["unzoom carries the cursor back to the original window"] = _6_
local function _7_()
  local origin = splits()
  toggle()
  child.cmd("edit Makefile")
  toggle()
  eq(file(origin), "Makefile")
  return nil
end
T["unzoom carries a buffer switched to while zoomed"] = _7_
local function _8_()
  local origin = splits()
  local function others()
    local tbl_26_ = {}
    local i_27_ = 0
    for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
      local val_28_
      if (win ~= origin) then
        val_28_ = api.nvim_win_get_buf(win)
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
  local before = others()
  toggle()
  child.cmd("edit Makefile")
  toggle()
  eq(others(), before)
  return nil
end
T["unzoom leaves the other windows on their buffers"] = _8_
local function _11_()
  local origin = splits()
  toggle()
  child.cmd("split | edit Makefile")
  toggle()
  eq(tabs(), 1)
  eq(file(origin), "Makefile")
  return nil
end
T["unzoom carries the focused window when the zoom was split"] = _11_
local function _12_()
  splits()
  local before = layout()
  child.cmd("Zoom")
  eq(tabs(), 2)
  eq(zoomed_3f(), true)
  child.cmd("Zoom")
  eq(tabs(), 1)
  eq(layout(), before)
  return nil
end
T[":Zoom toggles zoom like Ctrl-w m"] = _12_
local function _13_()
  local function _14_()
    return vim.api.nvim_get_commands({}).Zoom.nargs
  end
  eq(child.lua_func(_14_), "0")
  local function _15_()
    local function _16_()
      return vim.cmd("Zoom now")
    end
    return pcall(_16_)
  end
  eq(child.lua_func(_15_), false)
  return nil
end
T[":Zoom takes no arguments"] = _13_
local function _17_()
  child.cmd("edit init.lua")
  toggle()
  eq(tabs(), 1)
  eq(zoomed_3f(), false)
  return nil
end
T["a lone window does not zoom"] = _17_
local function _18_()
  child.cmd("edit init.lua")
  float(false)
  toggle()
  eq(tabs(), 1)
  return nil
end
T["a lone window beside a float does not zoom"] = _18_
local function _19_()
  splits()
  float(true)
  local function _20_()
    return require("config.zoom").toggle()
  end
  child.lua_func(_20_)
  eq(tabs(), 1)
  return nil
end
T["a floating window does not zoom"] = _19_
local function _21_()
  local origin = splits()
  toggle()
  float(true)
  local function _22_()
    return require("config.zoom").toggle()
  end
  child.lua_func(_22_)
  eq(tabs(), 1)
  eq(file(origin), "init.lua")
  return nil
end
T["unzoom from a float inside the zoom closes it without carrying the float"] = _21_
local function _23_()
  local origin = splits()
  toggle()
  api.nvim_win_close(origin, true)
  toggle()
  eq(tabs(), 1)
  eq(#api.nvim_tabpage_list_wins(0), 2)
  return nil
end
T["unzoom survives the original window closing while zoomed"] = _23_
local function _24_()
  splits()
  toggle()
  child.cmd("tabonly")
  toggle()
  eq(tabs(), 1)
  eq(zoomed_3f(), false)
  return nil
end
T["unzoom keeps the zoom as a plain tab once its layout tab is gone"] = _24_
local function _25_()
  local origin = splits()
  local before = layout()
  toggle()
  save()
  eq(tabs(), 1)
  eq(layout(), before)
  eq(api.nvim_get_current_win(), origin)
  return nil
end
T["a workspace save ends every zoom before the session is written"] = _25_
local function _26_()
  splits()
  local before = layout()
  toggle()
  local session
  local function _27_()
    local wt = require("config.worktrees")
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, "p")
    wt.save_session(root)
    return table.concat(vim.fn.readfile(wt.session_file(root)), "\n")
  end
  session = child.lua_func(_27_)
  eq(tabs(), 1)
  eq(layout(), before)
  eq(session:find("tabnew", 1, true), nil)
  return nil
end
T["saving a real workspace session stores the layout, not the zoom"] = _26_
local function _28_()
  splits()
  toggle()
  child.cmd("tabnew")
  eq(tabs(), 3)
  save()
  eq(tabs(), 2)
  eq(zoomed_3f(), false)
  eq(#api.nvim_tabpage_list_wins(0), 1)
  return nil
end
T["a workspace save also ends a zoom on a tab not in view"] = _28_
local function _29_()
  splits()
  local before = layout()
  child.cmd("Zoom")
  local function _30_()
    local zoom = require("config.zoom")
    zoom.setup()
    return zoom.setup()
  end
  child.lua_func(_30_)
  eq(zoomed_3f(), true)
  eq(#api.nvim_get_autocmds({group = "config.zoom", event = "User", pattern = "WorkspaceSave"}), 1)
  api.nvim_exec_autocmds("User", {pattern = "WorkspaceSave"})
  eq(tabs(), 1)
  eq(layout(), before)
  return nil
end
T["repeating setup while zoomed preserves the view and one save hook"] = _29_
local function _31_()
  local function round_trip()
    local wt = require("config.worktrees")
    local base = vim.fn.tempname()
    local home = (base .. "/home")
    local away = (base .. "/away")
    vim.fn.mkdir(home, "p")
    vim.fn.mkdir(away, "p")
    for _, name in ipairs({"left.txt", "right.txt", "latest.txt"}) do
      vim.fn.writefile({name, "second line"}, (home .. "/" .. name))
    end
    vim.cmd.cd(vim.fn.fnameescape(home))
    vim.cmd("edit left.txt | vsplit right.txt")
    vim.cmd.Zoom()
    assert(require("config.zoom").is_zoom())
    vim.cmd.edit("latest.txt")
    vim.api.nvim_win_set_cursor(0, {2, 1})
    local function _32_()
      return nil
    end
    assert(wt.switch(away, _32_))
    assert(wt.switch(home))
    wt.delete_session(wt.canonical(home))
    return wt.delete_session(wt.canonical(away))
  end
  child.lua_func(round_trip)
  eq(tabs(), 1)
  eq(child.fn.winlayout()[1], "row")
  eq(vim.tbl_map(file, api.nvim_tabpage_list_wins(0)), {"left.txt", "latest.txt"})
  eq(child.fn.expand("%:t"), "latest.txt")
  eq(child.fn.line("."), 2)
  eq(zoomed_3f(), false)
  return nil
end
T["switching away while zoomed restores the split and latest file on return"] = _31_
local function record_events()
  local function _33_()
    local events = {}
    vim.g.zoom_events = events
    local function _34_(ev)
      table.insert(events, {zoomed = ev.data.zoomed, tab = ev.data.tab})
      vim.g.zoom_events = events
      return nil
    end
    return vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _34_})
  end
  return child.lua_func(_33_)
end
local function _35_()
  splits()
  record_events()
  toggle()
  eq(child.g.zoom_events, {{zoomed = true, tab = api.nvim_get_current_tabpage()}})
  return nil
end
T["zooming announces the zoom tab"] = _35_
local function _36_()
  splits()
  record_events()
  toggle()
  local tab = api.nvim_get_current_tabpage()
  toggle()
  eq(child.g.zoom_events, {{zoomed = true, tab = tab}, {tab = tab, zoomed = false}})
  eq(api.nvim_tabpage_is_valid(tab), false)
  return nil
end
T["unzooming announces the end of the zoom tab"] = _36_
local function _37_()
  splits()
  record_events()
  toggle()
  child.cmd("tabonly")
  toggle()
  eq(child.g.zoom_events[2], {tab = api.nvim_get_current_tabpage(), zoomed = false})
  return nil
end
T["a zoom kept as a plain tab is announced as ended"] = _37_
local function _38_()
  splits()
  toggle()
  local tab = api.nvim_get_current_tabpage()
  child.cmd("tabnew")
  record_events()
  save()
  eq(child.g.zoom_events, {{tab = tab, zoomed = false}})
  return nil
end
T["a workspace save announces each zoom it ends"] = _38_
local function _39_()
  child.cmd("edit init.lua")
  record_events()
  toggle()
  eq(#child.g.zoom_events, 0)
  return nil
end
T["a refused zoom announces nothing"] = _39_
local function _40_()
  local function _41_()
    return vim.fn.maparg("<C-w>m", "n", false, true).desc
  end
  eq(child.lua_func(_41_), "Zoom window (toggle)")
  return nil
end
T["Ctrl-w m is mapped with a description for the window infobox"] = _40_
local function _42_()
  local tags = child.fn.getcompletion("CTRL-W_", "help")
  eq(vim.tbl_contains(tags, "CTRL-W_o"), true)
  eq(vim.tbl_contains(tags, "CTRL-W_m"), false)
  return nil
end
T["Ctrl-w m shadows no native window command"] = _42_
return T
