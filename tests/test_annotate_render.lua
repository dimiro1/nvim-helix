-- Generated from fnl/tests/test_annotate_render.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local R = require("config.annotate.render")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local neq = _local_1_.neq
local child = test.new_child_neovim()
local function restart()
  child.restart({"-u", "init.lua"})
  local function _2_()
    _G.R = require("config.annotate.render")
    _G.buf = vim.api.nvim_create_buf(false, true)
    local lines = {}
    for i = 1, 10 do
      lines[i] = ("line " .. i)
    end
    vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, lines)
    return nil
  end
  child.lua_func(_2_)
  return nil
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local function marks()
  local function _3_()
    return vim.api.nvim_buf_get_extmarks(_G.buf, _G.R.ns, 0, -1, {details = true})
  end
  return child.lua_func(_3_)
end
local function _4_()
  eq((require("config.annotate_render") == R), true)
  return nil
end
T["both module paths share the renderer"] = _4_
local function _5_()
  child.restart({"-u", "NONE", "-n"})
  local function _6_()
    local render = dofile("lua/config/annotate/render.lua")
    local api = vim.api
    local first = api.nvim_get_current_buf()
    local range = {start_row = 0, end_row = 0}
    render.place(0, {line = 1, summary = "first", detail = "a"}, range)
    render.attach(0)
    assert((render.attached[first] and (#render.notes(first) == 1)))
    api.nvim_set_current_buf(api.nvim_create_buf(false, true))
    assert((#render.notes(0) == 0))
    render.place(0, {line = 1, summary = "second", detail = "b"}, range)
    render.clear(0)
    assert((render.notes(first)[1].summary == "first"))
    api.nvim_buf_delete(first, {force = true})
    assert(((render.attached[first] == nil) and (render.state[first] == nil)))
    return nil
  end
  child.lua_func(_6_)
  return nil
end
T["standalone renderer resolves buffer zero before switching buffers"] = _5_
local function _7_()
  child.restart({"-u", "NONE", "-n"})
  local function _8_()
    local render = dofile("lua/config/annotate/render.lua")
    vim.cmd.edit("tests/test_annotate_render.lua")
    local file = vim.api.nvim_get_current_buf()
    render.place(file, {line = 1, summary = "note", detail = "detail"}, {start_row = 0, end_row = 1})
    render.attach(file)
    vim.cmd("edit!")
    assert(((render.state[file] == nil) and (render.attached[file] == nil)))
    assert((#vim.api.nvim_buf_get_extmarks(file, render.ns, 0, -1, {}) == 0))
    return nil
  end
  child.lua_func(_8_)
  return nil
end
T["standalone renderer clears both marks and state on reload"] = _7_
T.virt_lines = test.new_set()
local base = {line = 3, symbol = "f", summary = "S", detail = "D"}
local compact = {indent = 4, expanded = false}
local function _9_()
  eq(R.virt_lines(base, compact), {{{"    \226\148\138 S", "AnnotateNote"}}})
  return nil
end
T.virt_lines["compact renders the summary"] = _9_
local function _10_()
  local note = vim.tbl_extend("force", base, {stale = true})
  eq(R.virt_lines(note, compact)[1][1][2], "AnnotateStale")
  return nil
end
T.virt_lines["stale uses the stale group"] = _10_
local function _11_()
  local note = vim.tbl_extend("force", base, {line = 0})
  eq(R.virt_lines(note, compact)[1][1][2], "AnnotateOverview")
  return nil
end
T.virt_lines["overview uses the overview group"] = _11_
local function _12_()
  local detail = (string.rep("word ", 40) .. "end")
  local note = vim.tbl_extend("force", base, {detail = detail})
  eq(R.virt_lines(note, {expanded = true, indent = 2}), {{{("  \226\148\138 " .. detail), "AnnotateNote"}}})
  return nil
end
T.virt_lines["expanded supplies the full indented detail to the window"] = _12_
local function _13_()
  local note = vim.tbl_extend("force", base, {summary = "one\ntwo\n\n  three"})
  eq(R.virt_lines(note, compact), {{{"    \226\148\138 one two three", "AnnotateNote"}}})
  return nil
end
T.virt_lines["collapses newlines in the summary"] = _13_
local function _14_()
  local note = vim.tbl_extend("force", base, {detail = "one\ntwo"})
  eq(R.virt_lines(note, {expanded = true, indent = 0}), {{{"\226\148\138 one two", "AnnotateNote"}}})
  return nil
end
T.virt_lines["collapses newlines in the detail"] = _14_
T.anchor = test.new_set()
local function _15_()
  eq(R.anchor({"x", "", "def place_order():"}, {line = 1, symbol = "place_order", summary = "", detail = ""}), 2)
  return nil
end
T.anchor["finds the symbol near the reported line"] = _15_
local function _16_()
  eq(R.anchor({"x", "", "def place_order():"}, {line = 3, symbol = "order", summary = "", detail = ""}), nil)
  return nil
end
T.anchor["rejects a partial-word match"] = _16_
local function _17_()
  eq(R.anchor({"a", "b", "c"}, {line = 99, symbol = "a", summary = "", detail = ""}), nil)
  return nil
end
T.anchor["returns nil past the end of the buffer"] = _17_
local function _18_()
  eq(R.anchor({"a", "b"}, {line = 0, symbol = "zzz", summary = "", detail = ""}), 0)
  return nil
end
T.anchor["overview anchors at row 0"] = _18_
local function _19_()
  local lines = {"foo", "x", "x", "x", "foo", "x"}
  eq(R.anchor(lines, {line = 4, symbol = "foo", summary = "", detail = ""}), 4)
  return nil
end
T.anchor["prefers the closest row"] = _19_
local function _20_()
  local lines = {"(async-fn one [])", "(asyncfn two [])", "(async-fn three [])"}
  eq(R.anchor(lines, {line = 2, symbol = "async-fn"}), 0)
  return nil
end
T.anchor["matches punctuation literally and breaks ties toward the earlier row"] = _20_
local function _21_()
  local lines = {"foo", "x", "x", "x", "x", "x"}
  eq(R.anchor(lines, {line = 6, symbol = "foo", summary = "", detail = ""}), nil)
  return nil
end
T.anchor["ignores matches more than 3 rows away"] = _21_
T.place = test.new_set()
local function _22_()
  local function _23_()
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "A", detail = "a"}, {start_row = 2, end_row = 3})
    _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "B", detail = "b"}, {start_row = 5, end_row = 6})
    return nil
  end
  child.lua_func(_23_)
  local m = marks()
  eq(#m, 2)
  eq(m[1][2], 2)
  eq(m[1][4].virt_lines_above, true)
  eq(m[1][4].end_row, 3)
  eq(m[2][4].virt_lines_above, true)
  return nil
end
T.place["sets virt_lines_above marks"] = _22_
local function _24_()
  local function _25_()
    vim.api.nvim_buf_set_lines(_G.buf, 2, 3, false, {"    indented"})
    _G.R.place(_G.buf, {line = 3, symbol = "indented", summary = "A", detail = "a"}, {start_row = 2, end_row = 2})
    return nil
  end
  child.lua_func(_25_)
  eq(marks()[1][4].virt_lines[1][1][1], "    \226\148\138 A")
  return nil
end
T.place["uses the indent of the start row"] = _24_
local function _26_()
  local id
  local function _27_()
    return _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "A", detail = "a"}, {start_row = 2, end_row = 2})
  end
  id = child.lua_func(_27_)
  local function _28_(id0)
    return _G.R.state[_G.buf].notes[id0].summary
  end
  eq(child.lua_func(_28_, id), "A")
  return nil
end
T.place["keeps state by mark id"] = _26_
local function _29_()
  local function _30_()
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "A", detail = "a"}, {start_row = 2, end_row = 3})
    vim.api.nvim_buf_set_lines(_G.buf, 0, 0, false, {"n1", "n2"})
    return nil
  end
  child.lua_func(_30_)
  local n
  local function _31_()
    return _G.R.notes(_G.buf)
  end
  n = child.lua_func(_31_)
  eq(n[1].line, 5)
  eq(n[1].end_line, 6)
  return nil
end
T.place["notes follow edits above them"] = _29_
local function _32_()
  local res
  local function _33_()
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "deep", detail = "d", scope = "deep"}, {start_row = 2, end_row = 2})
    local second = _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "file", detail = "f", scope = "file"}, {start_row = 2, end_row = 2})
    return {second = (second == nil), summary = _G.R.notes(_G.buf)[1].summary, count = #_G.R.notes(_G.buf)}
  end
  res = child.lua_func(_33_)
  eq(res, {second = true, summary = "deep", count = 1})
  return nil
end
T.place["a file note does not replace a deep note"] = _32_
local function _34_()
  local res
  local function _35_()
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "old", detail = "d", scope = "file"}, {start_row = 2, end_row = 2})
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "new", detail = "d", scope = "deep"}, {start_row = 2, end_row = 2})
    return {summary = _G.R.notes(_G.buf)[1].summary, count = #_G.R.notes(_G.buf), marks = #vim.api.nvim_buf_get_extmarks(_G.buf, _G.R.ns, 0, -1, {})}
  end
  res = child.lua_func(_35_)
  eq(res, {summary = "new", count = 1, marks = 1})
  return nil
end
T.place["another note replaces an older one on the row"] = _34_
local function _36_()
  local got
  local function _37_()
    local range = {start_row = 2, end_row = 2}
    local old = _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "old", detail = "d", scope = "file"}, range)
    vim.api.nvim_buf_set_text(_G.buf, 2, 0, 2, 0, {"  "})
    local col = vim.api.nvim_buf_get_extmark_by_id(_G.buf, _G.R.ns, old, {})[2]
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "new", detail = "d", scope = "file"}, range)
    local notes = _G.R.notes(_G.buf)
    return {col, #notes, notes[1].summary}
  end
  got = child.lua_func(_37_)
  eq(got, {2, 1, "new"})
  return nil
end
T.place["replaces an older note whose extmark moved away from column zero"] = _36_
local function _38_()
  local function _39_()
    vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, {"a", "b", "c"})
    _G.R.place(_G.buf, {line = 2, symbol = "b", summary = "A", detail = "a"}, {start_row = 1, end_row = 9})
    return nil
  end
  child.lua_func(_39_)
  eq(marks()[1][4].end_row, 2)
  return nil
end
T.place["clamps an out-of-range end_row"] = _38_
local function _40_()
  local res
  local function _41_()
    local function count()
      return #vim.api.nvim_buf_get_extmarks(_G.buf, _G.R.ns, 0, -1, {})
    end
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "sym", detail = "d"}, {start_row = 0, end_row = 0})
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "ov1", detail = "d"}, {start_row = 0, end_row = 0})
    local c1 = count()
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "ov2", detail = "d"}, {start_row = 0, end_row = 0})
    local sums
    local function _42_(x)
      return x.summary
    end
    sums = vim.tbl_map(_42_, _G.R.notes(_G.buf))
    table.sort(sums)
    return {c1 = c1, c2 = count(), sums = sums}
  end
  res = child.lua_func(_41_)
  eq(res, {c1 = 2, c2 = 2, sums = {"ov2", "sym"}})
  return nil
end
T.place["overview and a row-0 symbol note coexist"] = _40_
local function _43_()
  local out = R.virt_lines({line = 3, symbol = "f", summary = "Sum", detail = "  \n "}, {expanded = true, indent = 0})
  eq(#out, 1)
  eq(out[1][1][1], "\226\148\138 Sum")
  return nil
end
T.virt_lines["expanded falls back to the summary when the detail is blank"] = _43_
T.finish = test.new_set()
local function _44_()
  local function _45_()
    local range = {start_row = 2, end_row = 4}
    local function place(text, provisional)
      return _G.R.place(_G.buf, {line = 3, summary = text, detail = "d", scope = "file"}, range, provisional)
    end
    _G.original = place("saved")
    _G.R.attach(_G.buf)
    place("draft", true)
    place("later", true)
    assert(((#_G.R.notes(_G.buf) == 1) and (_G.R.notes(_G.buf)[1].summary == "later")))
    vim.api.nvim_buf_set_lines(_G.buf, 0, 0, false, {"inserted"})
    _G.R.finish(_G.buf, false)
    return nil
  end
  child.lua_func(_45_)
  local m = marks()
  eq(#m, 1)
  local function _46_()
    return _G.original
  end
  eq(m[1][1], child.lua_func(_46_))
  eq(m[1][4].virt_lines[1][1][1], "\226\148\138 saved")
  local note
  local function _47_()
    return _G.R.notes(_G.buf)[1]
  end
  note = child.lua_func(_47_)
  eq({note.line, note.end_line}, {4, 6})
  return nil
end
T.finish["rolls back successive replacements to the original mark after an edit"] = _44_
local function _48_()
  local function _49_()
    local function place(row, scope, text, provisional)
      _G.R.place(_G.buf, {line = (row + 1), scope = scope, summary = text, detail = "d"}, {start_row = row, end_row = row}, provisional)
      return nil
    end
    place(1, "file", "omitted")
    place(2, "file", "old")
    place(3, "deep", "deep")
    place(2, "file", "new", true)
    _G.R.finish(_G.buf, true, true)
    _G.R.finish(_G.buf, false)
    return nil
  end
  child.lua_func(_49_)
  eq(#marks(), 2)
  local function _50_()
    local function _51_(n)
      return n.summary
    end
    return vim.tbl_map(_51_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_50_), {"new", "deep"})
  return nil
end
T.finish["a complete file run drops omitted file notes and keeps deep notes"] = _48_
T.refresh = test.new_set()
local function setup_win(nlines)
  child.o.lines = 40
  child.o.columns = 80
  local function _52_(line_count)
    local lines = {}
    for i = 1, line_count do
      lines[i] = ("line " .. i)
    end
    vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, lines)
    vim.api.nvim_set_current_buf(_G.buf)
    return nil
  end
  child.lua_func(_52_, (nlines or 30))
  return nil
end
local LONG = string.rep("detail words ", 15)
local function place_nested()
  local function _53_(detail)
    local o = _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "outer", detail = detail}, {start_row = 2, end_row = 20})
    local i = _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "inner", detail = detail}, {start_row = 5, end_row = 8})
    return {o, i}
  end
  return child.lua_func(_53_, LONG)
end
local function vcount(row)
  local function _54_(row0)
    return vim.api.nvim_win_text_height(0, {start_row = row0, end_row = row0, end_vcol = 0}).fill
  end
  return child.lua_func(_54_, row)
end
local function cursor_refresh(row)
  local function _55_(row0)
    vim.api.nvim_win_set_cursor(0, {row0, 0})
    _G.R.refresh(0)
    return nil
  end
  child.lua_func(_55_, row)
  return nil
end
local function _56_()
  setup_win()
  local ids = place_nested()
  cursor_refresh(6)
  eq((vcount(5) > 1), true)
  eq(vcount(2), 1)
  local function _57_()
    return _G.R.state[_G.buf].expanded
  end
  eq(child.lua_func(_57_), ids[2])
  return nil
end
T.refresh["expands the innermost note under the cursor"] = _56_
local function _58_()
  setup_win()
  place_nested()
  cursor_refresh(6)
  cursor_refresh(15)
  eq((vcount(2) > 1), true)
  eq(vcount(5), 1)
  return nil
end
T.refresh["moving to the outer range swaps the expansion"] = _58_
local function _59_()
  setup_win()
  place_nested()
  cursor_refresh(6)
  cursor_refresh(25)
  eq(vcount(2), 1)
  eq(vcount(5), 1)
  local function _60_()
    return _G.R.state[_G.buf].expanded
  end
  eq(child.lua_func(_60_), vim.NIL)
  return nil
end
T.refresh["outside every note collapses all"] = _59_
local function _61_()
  setup_win()
  local counts
  local function _62_()
    local wide = vim.api.nvim_get_current_win()
    vim.cmd.vsplit()
    local narrow = vim.api.nvim_get_current_win()
    vim.cmd("vertical resize 18")
    vim.wo[narrow]["wrap"] = false
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "S", detail = string.rep("word ", 28)}, {start_row = 0, end_row = 9})
    local result = {}
    for _, win in ipairs({wide, narrow}) do
      _G.R.refresh(win)
      local height = vim.api.nvim_win_text_height(win, {start_row = 0, end_row = 0, end_vcol = 0}).fill
      table.insert(result, {height, vim.api.nvim_win_call(win, vim.fn.winsaveview).topfill})
    end
    return result
  end
  counts = child.lua_func(_62_)
  eq((counts[1][1] > 1), true)
  eq((counts[2][1] > counts[1][1]), true)
  eq(counts[1][2], counts[1][1])
  eq(counts[2][2], counts[2][1])
  return nil
end
T.refresh["wraps a note above line 1 to each split width even with nowrap"] = _61_
local function _63_()
  setup_win()
  local function _64_()
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "S", detail = (string.rep("\230\151\165", 85) .. "end")}, {start_row = 0, end_row = 9})
    return nil
  end
  child.lua_func(_64_)
  cursor_refresh(1)
  local height = vcount(0)
  eq((height > 2), true)
  local rows = child.get_screenshot().text
  local count = 0
  for i = 1, height do
    local _, characters = string.gsub(table.concat(rows[i]), "\230\151\165", "")
    count = (count + characters)
  end
  eq(count, 85)
  eq((string.find(table.concat(rows[height]), "end", 1, true) ~= nil), true)
  eq((string.find(table.concat(rows[(height + 1)]), "line 1", 1, true) ~= nil), true)
  return nil
end
T.refresh["shows a long multibyte word across the screen rows above line 1"] = _63_
local function _65_()
  setup_win()
  local function _66_()
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "OV", detail = "OVERVIEW detail"}, {start_row = 0, end_row = 0})
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "SYMBOL", detail = "sd"}, {start_row = 0, end_row = 10})
    vim.cmd("normal! gg")
    _G.R.refresh(0)
    return nil
  end
  child.lua_func(_66_)
  local rows = child.get_screenshot().text
  eq((string.find(table.concat(rows[1]), "OVERVIEW", 1, true) ~= nil), true)
  eq((string.find(table.concat(rows[2]), "SYMBOL", 1, true) ~= nil), true)
  eq((string.find(table.concat(rows[3]), "line 1", 1, true) ~= nil), true)
  return nil
end
T.refresh["reveals the overview then the symbol note above line 1"] = _65_
local function _67_()
  setup_win()
  local function _68_()
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "SYMBOL", detail = "sd"}, {start_row = 0, end_row = 10})
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "OVERVIEW", detail = "od"}, {start_row = 0, end_row = 0})
    vim.cmd("normal! gg")
    vim.api.nvim_win_set_cursor(0, {5, 0})
    _G.R.refresh(0)
    return nil
  end
  child.lua_func(_68_)
  local rows = child.get_screenshot().text
  eq((string.find(table.concat(rows[1]), "OVERVIEW", 1, true) ~= nil), true)
  eq(((string.find(table.concat(rows[2]), "SYMBOL", 1, true) ~= nil) or (string.find(table.concat(rows[2]), "sd", 1, true) ~= nil)), true)
  return nil
end
T.refresh["keeps the overview on top when the symbol note was placed first"] = _67_
local function _69_()
  setup_win(100)
  local function _70_()
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "OV", detail = "od"}, {start_row = 0, end_row = 0})
    _G.R.place(_G.buf, {line = 1, symbol = "line", summary = "SYM", detail = "sd"}, {start_row = 0, end_row = 3})
    vim.api.nvim_win_set_cursor(0, {1, 0})
    _G.R.refresh(0)
    return nil
  end
  child.lua_func(_70_)
  local function view()
    local function _71_()
      local v = vim.fn.winsaveview()
      return {v.topline, v.topfill}
    end
    return child.lua_func(_71_)
  end
  eq(view(), {1, 2})
  local seen = {}
  for _ = 1, 3 do
    child.type_keys("<C-e>")
    table.insert(seen, view())
  end
  eq(seen, {{1, 1}, {1, 0}, {2, 0}})
  child.type_keys("<C-y>")
  eq(view(), {1, 2})
  child.type_keys("<C-e>", "<C-e>", "<C-e>", "20j", "gg")
  eq(view(), {1, 2})
  child.type_keys("<C-e>", "10j", "10k")
  eq(view(), {1, 2})
  return nil
end
T.refresh["scrolling down from the top moves the view, and returning reveals again"] = _69_
local function _72_()
  setup_win()
  local function _73_()
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "OV", detail = "od"}, {start_row = 0, end_row = 0})
    vim.api.nvim_win_set_cursor(0, {15, 0})
    vim.fn.winrestview({topline = 10})
    _G.R.refresh(0)
    return nil
  end
  child.lua_func(_73_)
  local function _74_()
    return vim.fn.winsaveview().topfill
  end
  eq(child.lua_func(_74_), 0)
  local function _75_()
    return vim.fn.winsaveview().topline
  end
  eq(child.lua_func(_75_), 10)
  return nil
end
T.refresh["does not touch topfill when scrolled past line 1"] = _72_
T.mark_stale = test.new_set()
local function _76_()
  setup_win()
  local ids
  local function _77_()
    local a = _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "A", detail = "a"}, {start_row = 5, end_row = 8})
    local b = _G.R.place(_G.buf, {line = 13, symbol = "line", summary = "B", detail = "b"}, {start_row = 12, end_row = 14})
    _G.R.attach(_G.buf)
    _G.R.attach(_G.buf)
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, {"changed"})
    local function _78_()
      return (_G.R.state[_G.buf].notes[a].stale == true)
    end
    vim.wait(1000, _78_)
    return {a, b}
  end
  ids = child.lua_func(_77_)
  local st
  local function _79_(first, second)
    return {a = _G.R.state[_G.buf].notes[first].stale, b = _G.R.state[_G.buf].notes[second].stale}
  end
  st = child.lua_func(_79_, ids[1], ids[2])
  eq(st.a, true)
  eq(((st.b == nil) or (st.b == vim.NIL) or (st.b == false)), true)
  local function hl(id)
    local function _80_(id0)
      return vim.api.nvim_buf_get_extmark_by_id(_G.buf, _G.R.ns, id0, {details = true})[3].virt_lines[1][1][2]
    end
    return child.lua_func(_80_, id)
  end
  eq(hl(ids[1]), "AnnotateStale")
  eq(hl(ids[2]), "AnnotateNote")
  return nil
end
T.mark_stale["flags only notes intersecting an edit"] = _76_
local function _81_()
  setup_win()
  local function stale_after(start, finish, lines)
    local function _82_(start0, finish0, lines0)
      _G.R.clear(_G.buf)
      vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, vim.fn.map(vim.fn.range(1, 30), "\"line \" . v:val"))
      local id = _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "A", detail = "a"}, {start_row = 5, end_row = 8})
      _G.R.attach(_G.buf)
      vim.api.nvim_buf_set_lines(_G.buf, start0, finish0, false, lines0)
      vim.wait(100)
      return (_G.R.state[_G.buf].notes[id].stale == true)
    end
    return child.lua_func(_82_, start, finish, lines)
  end
  eq(stale_after(4, 5, {"edited above"}), false)
  eq(stale_after(5, 5, {"x"}), false)
  eq(stale_after(6, 7, {}), true)
  eq(stale_after(6, 6, {"inside"}), true)
  return nil
end
T.mark_stale["edit variants against a note on rows 5-8"] = _81_
local function _83_()
  setup_win()
  local function _84_()
    _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "A", detail = "a"}, {start_row = 5, end_row = 8})
    _G.R.attach(_G.buf)
    _G.R.attach(_G.buf)
    _G.calls = 0
    local orig = _G.R.mark_stale
    local function _85_(...)
      _G.calls = (_G.calls + 1)
      return orig(...)
    end
    _G.R.mark_stale = _85_
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, {"x"})
    local function _86_()
      return (_G.calls > 0)
    end
    vim.wait(500, _86_)
    vim.wait(100)
    return nil
  end
  child.lua_func(_84_)
  local function _87_()
    return _G.calls
  end
  eq(child.lua_func(_87_), 1)
  return nil
end
T.mark_stale["attach registers a single on_lines callback"] = _83_
local function _88_()
  setup_win()
  local function _89_()
    _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "A", detail = "a"}, {start_row = 5, end_row = 8})
    _G.R.attach(_G.buf)
    _G.R.clear(_G.buf)
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, {"x"})
    vim.wait(100)
    return nil
  end
  child.lua_func(_89_)
  local function _90_()
    return (_G.R.state[_G.buf] == nil)
  end
  eq(child.lua_func(_90_), true)
  local function _91_()
    return (_G.R.attached[_G.buf] == nil)
  end
  eq(child.lua_func(_91_), true)
  return nil
end
T.mark_stale["callback detaches once state is gone"] = _88_
T.notes = test.new_set()
local function _92_()
  local n
  local function _93_()
    _G.R.place(_G.buf, {line = 6, symbol = "line", summary = "B", detail = "b"}, {start_row = 5, end_row = 5})
    _G.R.place(_G.buf, {line = 0, symbol = "", summary = "O", detail = "o"}, {start_row = 0, end_row = 0})
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "A", detail = "a"}, {start_row = 2, end_row = 2})
    local function _94_(x)
      return (x.summary .. x.line)
    end
    return vim.tbl_map(_94_, _G.R.notes(_G.buf))
  end
  n = child.lua_func(_93_)
  eq(n, {"O0", "A3", "B6"})
  return nil
end
T.notes["sorts by line and keeps the overview at 0"] = _92_
local function _95_()
  local function _96_()
    return _G.R.notes(_G.buf)
  end
  eq(child.lua_func(_96_), {})
  return nil
end
T.notes["returns an empty list for an unknown buffer"] = _95_
T.clear = test.new_set()
local function _97_()
  local function _98_()
    _G.R.place(_G.buf, {line = 3, symbol = "line", summary = "A", detail = "a"}, {start_row = 2, end_row = 2})
    _G.R.clear(_G.buf)
    return nil
  end
  child.lua_func(_98_)
  eq(#marks(), 0)
  local function _99_()
    return (_G.R.state[_G.buf] == nil)
  end
  eq(child.lua_func(_99_), true)
  return nil
end
T.clear["removes marks and state"] = _97_
T.highlights = test.new_set()
local function _100_()
  local function _101_()
    local function _102_(name)
      return (next(vim.api.nvim_get_hl(0, {name = name})) ~= nil)
    end
    return vim.tbl_map(_102_, {"AnnotateNote", "AnnotateStale", "AnnotateOverview"})
  end
  eq(child.lua_func(_101_), {true, true, true})
  return nil
end
T.highlights["every group is defined after boot"] = _100_
local function _103_()
  child.cmd("colorscheme redshift")
  child.cmd("colorscheme modus-vivendi")
  local function _104_()
    local function _105_(name)
      return vim.api.nvim_get_hl(0, {name = name, link = true}).link
    end
    return vim.tbl_map(_105_, {"AnnotateNote", "AnnotateStale", "AnnotateOverview"})
  end
  eq(child.lua_func(_104_), {"Comment", "NonText", "Special"})
  return nil
end
T.highlights["default links come back after a colorscheme that leaves them out"] = _103_
local function _106_()
  child.cmd("colorscheme modus-vivendi")
  child.cmd("colorscheme redshift")
  local got
  local function _107_()
    return {note = vim.api.nvim_get_hl(0, {name = "AnnotateNote", link = false}).fg, comment = vim.api.nvim_get_hl(0, {name = "Comment", link = false}).fg, palette = require("config.redshift").palette.note}
  end
  got = child.lua_func(_107_)
  eq(string.format("#%06x", got.note), got.palette)
  eq(got.palette, "#c0af59")
  neq(got.note, got.comment)
  return nil
end
T.highlights["a colorscheme that sets them keeps its own colors"] = _106_
return T
