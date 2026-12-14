-- Generated from fnl/tests/test_keymaps.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local eventually = _local_1_.eventually
local function _2_()
  local function _3_()
    local generated = assert(package.loaded["config.keymap_specs"])
    assert((require("config.keymaps").specs == generated))
    local seen = {}
    for _, spec in ipairs(generated) do
      local mode = spec[1]
      local modes
      if (type(mode) == "table") then
        modes = mode
      else
        modes = {mode}
      end
      for _0, mode0 in ipairs(modes) do
        local key = (mode0 .. " " .. spec[2])
        assert(not seen[key], ("Duplicate mapping: " .. key))
        seen[key] = true
        local info = vim.fn.maparg(spec[2], mode0, false, true)
        assert(((info.callback or info.rhs) == spec[3]), key)
        assert(((info.desc == spec[4]) and (info.silent == 1)), key)
        assert((info.expr == ((spec.expr and 1) or 0)), key)
        assert((info.noremap == ((spec.remap and 0) or 1)), key)
        assert((info.replace_keycodes == ((spec.expr and (spec.replace_keycodes ~= false) and 1) or 0)), key)
      end
    end
    return nil
  end
  child.lua_func(_3_)
  return nil
end
T["the generated declarations own every global spec and its mapping options"] = _2_
local function _5_()
  local unmapped
  local function _6_()
    local out = {}
    for _, spec in ipairs(require("config.keymaps").specs) do
      local mode = spec[1]
      local modes
      if (type(mode) == "table") then
        modes = mode
      else
        modes = {mode}
      end
      for _0, m in ipairs(modes) do
        if vim.tbl_isempty(vim.fn.maparg(spec[2], m, false, true)) then
          table.insert(out, (m .. " " .. spec[2]))
        else
        end
      end
    end
    return out
  end
  unmapped = child.lua_func(_6_)
  eq(unmapped, {})
  return nil
end
T["every spec in the keymap data is mapped"] = _5_
local function _9_()
  local missing
  local function _10_()
    local out = {}
    for _, spec in ipairs(require("config.keymaps").specs) do
      local mode = spec[1]
      local modes
      if (type(mode) == "table") then
        modes = mode
      else
        modes = {mode}
      end
      for _0, m in ipairs(modes) do
        local info = vim.fn.maparg(spec[2], m, false, true)
        if ((info.desc == nil) or (info.desc == "")) then
          table.insert(out, (m .. " " .. spec[2]))
        else
        end
      end
    end
    return out
  end
  missing = child.lua_func(_10_)
  eq(missing, {})
  return nil
end
T["every mapping has a description for the infobox"] = _9_
local function _13_()
  for _, lhs in ipairs({"grr", "grn", "gri", "grt", "grx"}) do
    local function _14_(lhs0)
      return vim.fn.maparg(lhs0, "n")
    end
    eq(child.lua_func(_14_, lhs), "", lhs)
  end
  eq(child.fn.maparg("gra", "n"), "")
  eq(child.fn.maparg("gra", "x"), "")
  return nil
end
T["neovim default gr-family is removed so gr fires instantly"] = _13_
local function _15_()
  local leftovers
  local function _16_()
    local out = {}
    for _, mode in ipairs({"n", "x"}) do
      for _0, map in ipairs(vim.api.nvim_get_keymap(mode)) do
        if (vim.startswith(map.lhs, "gr") and (#map.lhs > 2)) then
          table.insert(out, (mode .. " " .. map.lhs))
        else
        end
      end
    end
    return out
  end
  leftovers = child.lua_func(_16_)
  eq(leftovers, {})
  return nil
end
T["nothing gr-prefixed shadows gr \226\128\148 in any mode, ever"] = _15_
local function _18_()
  for _, lhs in ipairs({"gd", "gy", "gi", "gr"}) do
    local function _19_(lhs0)
      return vim.tbl_isempty(vim.fn.maparg(lhs0, "n", false, true))
    end
    eq(child.lua_func(_19_, lhs), false)
  end
  return nil
end
T["LSP jumps are mapped"] = _18_
local function _20_()
  for _, mode in ipairs({"n", "x"}) do
    local function _21_(mode0)
      return vim.fn.maparg("gw", mode0, false, true).desc
    end
    eq(child.lua_func(_21_, mode), "Jump (flash)", mode)
  end
  eq(child.fn.maparg("gW", "n"), "")
  return nil
end
T["gw jumps with flash labels in normal and visual mode"] = _20_
local function _22_()
  child.o.lines = 20
  child.o.columns = 80
  local function _23_()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"start", "", "  needle here", "", "end"})
    vim.api.nvim_win_set_cursor(0, {1, 0})
    return nil
  end
  child.lua_func(_23_)
  child.type_keys(25, "gw", "needle", "<CR>")
  eventually(child.is_blocked, false, 2000)
  eq(child.api.nvim_win_get_cursor(0), {3, 2})
  local function _24_()
    return string.find(vim.fn.execute("messages"), "Flash error", 1, true)
  end
  eq(child.lua_func(_24_), vim.NIL)
  return nil
end
T["gw searches and jumps to a visible match"] = _22_
local function _25_()
  for _, mode in ipairs({"n", "x", "o"}) do
    for _0, lhs in ipairs({"f", "t", "F", "T", ";", ","}) do
      local function _26_(lhs0, mode0)
        return vim.fn.maparg(lhs0, mode0)
      end
      eq(child.lua_func(_26_, lhs, mode), "", (mode .. " " .. lhs))
    end
  end
  return nil
end
T["flash leaves the f/t/F/T and / search grammar stock"] = _25_
local function _27_()
  local function _28_()
    local map = vim.fn.maparg("<Leader>w", "n", false, true)
    return {rhs = map.rhs, callback = type(map.callback), remap = (map.noremap == 0)}
  end
  eq(child.lua_func(_28_), {callback = "function", remap = false})
  local function _29_()
    return vim.fn.maparg("<Leader>w", "n", false, true).desc
  end
  eq(child.lua_func(_29_), "Window mode")
  return nil
end
T["space-w opens the window infobox, not a remap to a bare <C-w>"] = _27_
local function _30_()
  local function _31_()
    local function _32_()
      local text = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if (vim.bo[buf].filetype == "wk") then
          vim.list_extend(text, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
        else
        end
      end
      _G.infobox_text = table.concat(text, "\n")
      vim.api.nvim_input("<Esc>")
      return nil
    end
    vim.defer_fn(_32_, 600)
    return nil
  end
  child.lua_func(_31_)
  child.type_keys("<Space>w")
  local function _34_()
    local and_35_ = not child.is_blocked()
    if and_35_ then
      local function _36_()
        return (_G.infobox_text ~= nil)
      end
      and_35_ = child.lua_func(_36_)
    end
    return and_35_
  end
  eventually(_34_, true, 2000)
  local text
  local function _37_()
    return _G.infobox_text
  end
  text = child.lua_func(_37_)
  contains(text, "Zoom window")
  contains(text, "Move vertical separator left")
  return nil
end
T["space-w shows the window infobox even when typed quickly"] = _30_
local function _38_()
  child.cmd("edit init.lua")
  child.type_keys("<Space>w", "v")
  eq(#child.api.nvim_tabpage_list_wins(0), 2)
  child.type_keys("<Space>w", "o")
  eq(#child.api.nvim_tabpage_list_wins(0), 1)
  return nil
end
T["space-w runs native window commands"] = _38_
local function _39_()
  local cmd
  local function _40_(key, has_right, count)
    local function _41_(key0, has_right0, count0)
      return require("config.keymaps").width_resize_cmd(key0, has_right0, count0)
    end
    return child.lua_func(_41_, key, has_right, count)
  end
  cmd = _40_
  eq(cmd(">", true, 1), "vertical resize +1")
  eq(cmd("<", true, 1), "vertical resize -1")
  eq(cmd(">", false, 1), "vertical resize -1")
  eq(cmd("<", false, 1), "vertical resize +1")
  eq(cmd("<", false, 7), "vertical resize +7")
  return nil
end
T["width resize command follows the key as a separator arrow"] = _39_
local function _42_()
  local function _43_()
    return vim.fn.maparg("<C-w><", "n", false, true).desc
  end
  eq(child.lua_func(_43_), "Move vertical separator left")
  local function _44_()
    return vim.fn.maparg("<C-w>>", "n", false, true).desc
  end
  eq(child.lua_func(_44_), "Move vertical separator right")
  return nil
end
T["width resize keys replace the native grow/shrink"] = _42_
local function _45_()
  for _, layout in ipairs({"vsplit | split | wincmd h | split", "split | vsplit | wincmd k | vsplit"}) do
    child.cmd("only")
    child.cmd(layout)
    local corners
    local function _46_()
      local wins = vim.api.nvim_tabpage_list_wins(0)
      local function _47_(a, b)
        local x = vim.api.nvim_win_get_position(a)
        local y = vim.api.nvim_win_get_position(b)
        if (x[1] == y[1]) then
          return (x[2] < y[2])
        else
          return (x[1] < y[1])
        end
      end
      table.sort(wins, _47_)
      return wins
    end
    corners = child.lua_func(_46_)
    for _0, prefix in ipairs({"<C-w>", "<Space>w"}) do
      for _1, index in ipairs({4, 1, 3, 2}) do
        child.type_keys(prefix, tostring(index))
        eq(child.api.nvim_get_current_win(), corners[index])
      end
    end
  end
  return nil
end
T["number keys select windows in screen order through either prefix"] = _45_
local function _49_()
  for index = 1, 4 do
    local function _50_(index0)
      return vim.fn.maparg(("<C-w>" .. index0), "n", false, true).desc
    end
    eq(child.lua_func(_50_, index), ("Go to window " .. index))
  end
  for index = 5, 9 do
    eq(child.fn.maparg(("<C-w>" .. index), "n"), "")
  end
  child.cmd("split")
  local height = child.api.nvim_win_get_height(0)
  child.type_keys("<C-w>", "5", "-")
  eq(child.api.nvim_win_get_height(0), (height - 5))
  return nil
end
T["number keys stop at four so higher digits stay native counts"] = _49_
local function _51_()
  for index = 1, 4 do
    for _, mode in ipairs({"n", "i", "t"}) do
      local function _52_(index0, mode0)
        return vim.fn.maparg(("<C-" .. index0 .. ">"), mode0, false, true).desc
      end
      eq(child.lua_func(_52_, index, mode), ("Go to window " .. index))
    end
  end
  for index = 5, 9 do
    eq(child.fn.maparg(("<C-" .. index .. ">"), "n"), "")
  end
  local left = child.api.nvim_get_current_win()
  child.cmd("vsplit")
  local right = child.api.nvim_get_current_win()
  for index, win in ipairs({left, right, right, right}) do
    child.type_keys(("<C-" .. index .. ">"))
    eq(child.api.nvim_get_current_win(), win)
  end
  child.type_keys("<C-1>", "i", "<C-2>")
  eq(child.api.nvim_get_current_win(), right)
  eq(child.fn.mode(), "i")
  child.type_keys("<Esc>")
  child.api.nvim_set_current_win(left)
  child.cmd("terminal")
  child.cmd("startinsert")
  eq(child.fn.mode(), "t")
  child.type_keys("<C-2>")
  eq(child.api.nvim_get_current_win(), right)
  return nil
end
T["ctrl-digit selects windows in normal, insert, and terminal mode"] = _51_
local function _53_()
  local top = child.api.nvim_get_current_win()
  for index = 1, 4 do
    child.type_keys("<C-w>", tostring(index))
    eq(child.api.nvim_get_current_win(), top)
  end
  child.cmd("split")
  local left = child.api.nvim_get_current_win()
  child.cmd("vsplit")
  local right = child.api.nvim_get_current_win()
  for index, win in ipairs({top, left, right, right}) do
    child.type_keys("<C-w>", tostring(index))
    eq(child.api.nvim_get_current_win(), win)
  end
  return nil
end
T["number keys handle a single window and spanning windows"] = _53_
local function _54_()
  child.o.lines = 40
  local top_left = child.api.nvim_get_current_win()
  child.cmd("vsplit")
  local top_right = child.api.nvim_get_current_win()
  child.cmd("split")
  local bottom_right = child.api.nvim_get_current_win()
  child.api.nvim_set_current_win(top_left)
  child.cmd("split")
  local bottom_left = child.api.nvim_get_current_win()
  child.cmd("resize 8")
  for _, prefix in ipairs({"<C-w>", "<Space>w"}) do
    for index, win in ipairs({top_left, top_right, bottom_right, bottom_left}) do
      child.type_keys(prefix, tostring(index))
      eq(child.api.nvim_get_current_win(), win)
    end
  end
  return nil
end
T["number keys read across before wrapping in uneven layouts"] = _54_
local function _55_()
  local left = child.api.nvim_get_current_win()
  child.cmd("vsplit")
  local right = child.api.nvim_get_current_win()
  child.cmd("tabnew | tabprevious")
  local function _56_()
    vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {relative = "editor", row = 0, col = 0, width = 10, height = 3})
    return nil
  end
  child.lua_func(_56_)
  for _, prefix in ipairs({"<C-w>", "<Space>w"}) do
    for index, win in ipairs({left, right, right, right}) do
      child.type_keys(prefix, tostring(index))
      eq(child.api.nvim_get_current_win(), win)
    end
  end
  return nil
end
T["number keys ignore floats and windows in other tabs"] = _55_
local function split_side_by_side()
  child.o.columns = 101
  local function _57_()
    vim.cmd("vsplit")
    vim.cmd("1wincmd w")
    vim.cmd("vertical resize 50")
    return nil
  end
  child.lua_func(_57_)
  return nil
end
local function left_width()
  local function _58_()
    return vim.api.nvim_win_get_width(vim.fn.win_getid(1))
  end
  return child.lua_func(_58_)
end
local function _59_()
  split_side_by_side()
  eq(child.fn.winnr(), 1)
  child.type_keys("<C-w>", ">")
  eq(left_width(), 51)
  child.type_keys("<C-w>", "<")
  child.type_keys("<C-w>", "<")
  eq(left_width(), 49)
  return nil
end
T["in the left window the separator follows the key"] = _59_
local function _60_()
  split_side_by_side()
  child.cmd("wincmd l")
  eq(child.fn.winnr(), 2)
  child.type_keys("<C-w>", ">")
  eq(left_width(), 51)
  child.type_keys("<C-w>", "<")
  child.type_keys("<C-w>", "<")
  eq(left_width(), 49)
  eq(child.fn.winnr(), 2)
  return nil
end
T["in the rightmost window the separator still follows the key"] = _60_
local function _61_()
  child.o.columns = 152
  local function _62_()
    vim.cmd("vsplit | vsplit")
    vim.cmd("wincmd =")
    vim.cmd("2wincmd w")
    return nil
  end
  child.lua_func(_62_)
  local right_edge
  local function _63_()
    local function _64_()
      return (vim.fn.win_screenpos(0)[2] + vim.api.nvim_win_get_width(0))
    end
    return child.lua_func(_64_)
  end
  right_edge = _63_
  local before = right_edge()
  local left_before = left_width()
  child.type_keys("<C-w>", ">")
  eq(right_edge(), (before + 1))
  child.type_keys("<C-w>", "<")
  eq(right_edge(), before)
  eq(left_width(), left_before)
  return nil
end
T["in a middle window the right separator follows the key"] = _61_
local function _65_()
  split_side_by_side()
  child.cmd("wincmd l")
  child.type_keys("5", "<C-w>", "<")
  eq(left_width(), 45)
  return nil
end
T["width resize honors a count"] = _65_
local function _66_()
  local cols = child.o.columns
  child.type_keys("<C-w>", "<")
  child.type_keys("<C-w>", ">")
  eq(child.api.nvim_win_get_width(0), cols)
  return nil
end
T["width resize is a no-op without a vertical split"] = _66_
local function _67_()
  split_side_by_side()
  child.cmd("wincmd l")
  child.type_keys("<Space>", "w", "<")
  eq(left_width(), 49)
  return nil
end
T["space-w resizes through the same separator-arrow mapping"] = _67_
local function _68_()
  split_side_by_side()
  child.cmd("wincmd l")
  child.type_keys("5", "<Space>w", "<")
  eq(left_width(), 45)
  return nil
end
T["space-w passes a count through"] = _68_
local function open_completion()
  child.api.nvim_buf_set_lines(0, 0, -1, false, {"alphabet alphanumeric", ""})
  child.type_keys("Gi", "alph")
  eventually(child.fn.pumvisible, 1, 1000)
  local info = child.fn.complete_info({"selected", "items"})
  eq(info.selected, -1)
  return info.items
end
local function _69_()
  local items = open_completion()
  child.type_keys("<Tab>")
  eq(child.api.nvim_get_current_line(), items[1].word)
  eq(child.fn.pumvisible(), 0)
  return nil
end
T["Tab accepts the first suggestion without a selection"] = _69_
for _, key in ipairs({"<Tab>", "<CR>"}) do
  local function _70_()
    local items = open_completion()
    child.type_keys("<Down>", "<Down>")
    eq(child.fn.complete_info({"selected"}).selected, 1)
    child.type_keys(key)
    eq(child.api.nvim_buf_get_lines(0, 1, -1, false), {items[2].word})
    eq(child.fn.pumvisible(), 0)
    return nil
  end
  T[(key .. " accepts the highlighted suggestion without inserting extra text")] = _70_
end
local function _71_()
  open_completion()
  child.type_keys("<CR>")
  eq(child.api.nvim_buf_get_lines(0, 1, -1, false), {"alph", ""})
  return nil
end
T["Enter starts a new line when the menu has no selection"] = _71_
local function _72_()
  child.type_keys("i(", "<CR>")
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), {"(", "", ")"})
  return nil
end
T["Enter still splits paired brackets"] = _72_
local function _73_()
  child.type_keys("i", "<Tab>")
  eq(child.api.nvim_get_current_line(), "\t")
  local function _74_()
    vim.snippet.expand("$1 + $2")
    return nil
  end
  child.lua_func(_74_)
  eq(child.api.nvim_win_get_cursor(0), {1, 1})
  child.type_keys("<Tab>")
  eq(child.api.nvim_win_get_cursor(0), {1, 4})
  return nil
end
T["Tab still indents and jumps between snippet fields without a menu"] = _73_
local function _75_()
  child.type_keys(":", "ech")
  eq(child.fn.wildmenumode(), 1)
  local function _76_()
    return vim.fn.cmdcomplete_info().selected
  end
  eq(child.lua_func(_76_), -1)
  child.type_keys("<C-n>")
  local first
  local function _77_()
    return vim.fn.cmdcomplete_info().selected
  end
  first = child.lua_func(_77_)
  eq((first >= 0), true)
  eq(child.fn.wildmenumode(), 1)
  child.type_keys("<C-n>")
  local function _78_()
    return vim.fn.cmdcomplete_info().selected
  end
  eq((child.lua_func(_78_) ~= first), true)
  child.type_keys("<C-p>")
  local function _79_()
    return vim.fn.cmdcomplete_info().selected
  end
  eq(child.lua_func(_79_), first)
  child.type_keys("<Esc>")
  return nil
end
T["cmdline Ctrl-N and Ctrl-P select from the auto-opened menu"] = _75_
local function _80_()
  child.type_keys(":", "ech")
  local function _81_()
    return vim.fn.cmdcomplete_info().selected
  end
  eq(child.lua_func(_81_), -1)
  child.type_keys("<C-p>")
  local function _82_()
    return (vim.fn.cmdcomplete_info().selected >= 0)
  end
  eq(child.lua_func(_82_), true)
  eq(child.fn.wildmenumode(), 1)
  child.type_keys("<Esc>")
  return nil
end
T["cmdline Ctrl-P can select backward from an unselected menu"] = _80_
local function _83_()
  child.type_keys(":", "echo 42", "<CR>")
  eq(child.fn.histget(":", -1), "echo 42")
  child.type_keys(":", "ech")
  eq(child.fn.wildmenumode(), 1)
  child.type_keys("<Up>")
  eq(child.fn.getcmdline(), "echo 42")
  child.type_keys("<Down>")
  eq(child.fn.getcmdline(), "ech")
  child.type_keys("<Esc>")
  return nil
end
T["cmdline arrows recall full history past the completion menu"] = _83_
local function _84_()
  child.type_keys(":", "echo abc", "<C-a>", "<Right><Right><Right><Right>")
  eq(child.fn.getcmdpos(), 5)
  child.type_keys("<C-k>")
  eq(child.fn.getcmdline(), "echo")
  child.type_keys("<Esc>")
  return nil
end
T["cmdline Ctrl-K deletes from the cursor through the right edge"] = _84_
local function _85_()
  child.type_keys(":", "echo")
  child.type_keys("<C-a>")
  eq(child.fn.getcmdpos(), 1)
  child.type_keys("<C-e>")
  eq(child.fn.getcmdpos(), 5)
  eq(child.fn.getcmdline(), "echo")
  child.type_keys("<Esc>")
  return nil
end
T["cmdline ctrl-a/ctrl-e jump to start and end"] = _85_
local function _86_()
  local function _87_()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"foo bar foo", "baz"})
    vim.o.hlsearch = true
    return nil
  end
  child.lua_func(_87_)
  child.type_keys("/foo<CR>")
  eq(child.v.hlsearch, 1)
  child.type_keys("<Esc><Esc>")
  eq(child.v.hlsearch, 0)
  return nil
end
T["double Esc clears search highlights"] = _86_
local function _88_()
  eq(child.fn.maparg("m", "n"), "")
  return nil
end
T["marks survive: m is not remapped"] = _88_
local function _89_()
  eq(child.fn.maparg("ge", "n"), "")
  local function _90_()
    return (vim.fn.maparg("]b", "n") ~= "")
  end
  eq(child.lua_func(_90_), true)
  local function _91_()
    return (vim.fn.maparg("[b", "n") ~= "")
  end
  eq(child.lua_func(_91_), true)
  return nil
end
T["vim grammar survives: ge and native brackets stay stock"] = _89_
local function _92_()
  eq(child.fn.maparg("<Leader><Space>", "n"), "")
  local function _93_()
    return vim.fn.maparg("<Leader>b", "n", false, true).desc
  end
  eq(child.lua_func(_93_), "Open buffer picker")
  return nil
end
T["Space Space is unmapped and Space b opens the buffer picker"] = _92_
return T
