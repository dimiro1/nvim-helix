-- Check that virtual notes stay anchored as text and selections change.
local R = require('config.annotate.render')

local eq = MiniTest.expect.equality

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.lua([[
        R = require('config.annotate.render')
        _G.buf = vim.api.nvim_create_buf(false, true)
        local lines = {}
        for i = 1, 10 do lines[i] = 'line ' .. i end
        vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, lines)
      ]])
    end,
    post_once = child.stop,
  },
})

local function marks()
  return child.lua_get([[vim.api.nvim_buf_get_extmarks(_G.buf, R.ns, 0, -1, { details = true })]])
end

T['both module paths share the renderer'] = function()
  eq(require('config.annotate_render') == R, true)
end

T['standalone renderer resolves buffer zero before switching buffers'] = function()
  child.restart({ '-u', 'NONE', '-n' })
  child.lua([[
    local render = dofile('lua/config/annotate/render.lua')
    local api = vim.api
    local first = api.nvim_get_current_buf()
    local range = { start_row = 0, end_row = 0 }
    render.place(0, { line = 1, summary = 'first', detail = 'a' }, range)
    render.attach(0)
    assert(render.attached[first] and #render.notes(first) == 1)
    api.nvim_set_current_buf(api.nvim_create_buf(false, true))
    assert(#render.notes(0) == 0)
    render.place(0, { line = 1, summary = 'second', detail = 'b' }, range)
    render.clear(0)
    assert(render.notes(first)[1].summary == 'first')
    api.nvim_buf_delete(first, { force = true })
    assert(render.attached[first] == nil and render.state[first] == nil)
  ]])
end

T['standalone renderer clears both marks and state on reload'] = function()
  child.restart({ '-u', 'NONE', '-n' })
  child.lua([[
    local render = dofile('lua/config/annotate/render.lua')
    vim.cmd.edit('tests/test_annotate_render.lua')
    local file = vim.api.nvim_get_current_buf()
    render.place(file, { line = 1, summary = 'note', detail = 'detail' }, { start_row = 0, end_row = 1 })
    render.attach(file)
    vim.cmd('edit!')
    assert(render.state[file] == nil and render.attached[file] == nil)
    assert(#vim.api.nvim_buf_get_extmarks(file, render.ns, 0, -1, {}) == 0)
  ]])
end

T['virt_lines'] = MiniTest.new_set()

local base = { line = 3, symbol = 'f', summary = 'S', detail = 'D' }
local compact = { expanded = false, indent = 4 }

T['virt_lines']['compact renders the summary'] = function()
  eq(R.virt_lines(base, compact), { { { '    ┊ S', 'AnnotateNote' } } })
end

T['virt_lines']['stale uses the stale group'] = function()
  local note = vim.tbl_extend('force', base, { stale = true })
  eq(R.virt_lines(note, compact)[1][1][2], 'AnnotateStale')
end

T['virt_lines']['overview uses the overview group'] = function()
  local note = vim.tbl_extend('force', base, { line = 0 })
  eq(R.virt_lines(note, compact)[1][1][2], 'AnnotateOverview')
end

T['virt_lines']['expanded supplies the full indented detail to the window'] = function()
  local detail = ('word '):rep(40) .. 'end'
  local note = vim.tbl_extend('force', base, { detail = detail })
  eq(R.virt_lines(note, { expanded = true, indent = 2 }), { { { '  ┊ ' .. detail, 'AnnotateNote' } } })
end

T['virt_lines']['collapses newlines in the summary'] = function()
  local note = vim.tbl_extend('force', base, { summary = 'one\ntwo\n\n  three' })
  eq(R.virt_lines(note, compact), { { { '    ┊ one two three', 'AnnotateNote' } } })
end

T['virt_lines']['collapses newlines in the detail'] = function()
  local note = vim.tbl_extend('force', base, { detail = 'one\ntwo' })
  eq(R.virt_lines(note, { expanded = true, indent = 0 }), { { { '┊ one two', 'AnnotateNote' } } })
end

T['anchor'] = MiniTest.new_set()

T['anchor']['finds the symbol near the reported line'] = function()
  eq(R.anchor({ 'x', '', 'def place_order():' }, { line = 1, symbol = 'place_order', summary = '', detail = '' }), 2)
end

T['anchor']['rejects a partial-word match'] = function()
  eq(R.anchor({ 'x', '', 'def place_order():' }, { line = 3, symbol = 'order', summary = '', detail = '' }), nil)
end

T['anchor']['returns nil past the end of the buffer'] = function()
  eq(R.anchor({ 'a', 'b', 'c' }, { line = 99, symbol = 'a', summary = '', detail = '' }), nil)
end

T['anchor']['overview anchors at row 0'] = function()
  eq(R.anchor({ 'a', 'b' }, { line = 0, symbol = 'zzz', summary = '', detail = '' }), 0)
end

T['anchor']['prefers the closest row'] = function()
  local lines = { 'foo', 'x', 'x', 'x', 'foo', 'x' }
  eq(R.anchor(lines, { line = 4, symbol = 'foo', summary = '', detail = '' }), 4)
end

T['anchor']['matches punctuation literally and breaks ties toward the earlier row'] = function()
  local lines = { '(async-fn one [])', '(asyncfn two [])', '(async-fn three [])' }
  eq(R.anchor(lines, { line = 2, symbol = 'async-fn' }), 0)
end

T['anchor']['ignores matches more than 3 rows away'] = function()
  local lines = { 'foo', 'x', 'x', 'x', 'x', 'x' }
  eq(R.anchor(lines, { line = 6, symbol = 'foo', summary = '', detail = '' }), nil)
end

T['place'] = MiniTest.new_set()

T['place']['sets virt_lines_above marks'] = function()
  child.lua([[
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 3 })
    R.place(_G.buf, { line = 6, symbol = 'line', summary = 'B', detail = 'b' }, { start_row = 5, end_row = 6 })
  ]])
  local m = marks()
  eq(#m, 2)
  eq(m[1][2], 2)
  eq(m[1][4].virt_lines_above, true)
  eq(m[1][4].end_row, 3)
  eq(m[2][4].virt_lines_above, true)
end

T['place']['uses the indent of the start row'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(_G.buf, 2, 3, false, { '    indented' })
    R.place(_G.buf, { line = 3, symbol = 'indented', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 2 })
  ]])
  eq(marks()[1][4].virt_lines[1][1][1], '    ┊ A')
end

T['place']['keeps state by mark id'] = function()
  local id = child.lua_get([[R.place(_G.buf, { line = 3, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 2 })]])
  eq(child.lua_get(([[R.state[_G.buf].notes[%d].summary]]):format(id)), 'A')
end

T['place']['notes follow edits above them'] = function()
  child.lua([[
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 3 })
    vim.api.nvim_buf_set_lines(_G.buf, 0, 0, false, { 'n1', 'n2' })
  ]])
  local n = child.lua_get([[R.notes(_G.buf)]])
  eq(n[1].line, 5)
  eq(n[1].end_line, 6)
end

T['place']['a file note does not replace a deep note'] = function()
  local res = child.lua_get([[(function()
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'deep', detail = 'd', scope = 'deep' }, { start_row = 2, end_row = 2 })
    local second = R.place(_G.buf, { line = 3, symbol = 'line', summary = 'file', detail = 'f', scope = 'file' }, { start_row = 2, end_row = 2 })
    return { second = second == nil, summary = R.notes(_G.buf)[1].summary, count = #R.notes(_G.buf) }
  end)()]])
  eq(res, { second = true, summary = 'deep', count = 1 })
end

T['place']['another note replaces an older one on the row'] = function()
  local res = child.lua_get([[(function()
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'old', detail = 'd', scope = 'file' }, { start_row = 2, end_row = 2 })
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'new', detail = 'd', scope = 'deep' }, { start_row = 2, end_row = 2 })
    return { summary = R.notes(_G.buf)[1].summary, count = #R.notes(_G.buf), marks = #vim.api.nvim_buf_get_extmarks(_G.buf, R.ns, 0, -1, {}) }
  end)()]])
  eq(res, { summary = 'new', count = 1, marks = 1 })
end

T['place']['replaces an older note whose extmark moved away from column zero'] = function()
  local got = child.lua_get([[(function()
    local range = { start_row = 2, end_row = 2 }
    local old = R.place(_G.buf, { line = 3, symbol = 'line', summary = 'old', detail = 'd', scope = 'file' }, range)
    vim.api.nvim_buf_set_text(_G.buf, 2, 0, 2, 0, { '  ' })
    local col = vim.api.nvim_buf_get_extmark_by_id(_G.buf, R.ns, old, {})[2]
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'new', detail = 'd', scope = 'file' }, range)
    local notes = R.notes(_G.buf)
    return { col, #notes, notes[1].summary }
  end)()]])
  eq(got, { 2, 1, 'new' })
end

T['place']['clamps an out-of-range end_row'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, { 'a', 'b', 'c' })
    R.place(_G.buf, { line = 2, symbol = 'b', summary = 'A', detail = 'a' }, { start_row = 1, end_row = 9 })
  ]])
  eq(marks()[1][4].end_row, 2)
end

T['place']['overview and a row-0 symbol note coexist'] = function()
  local res = child.lua_get([[(function()
    local function count() return #vim.api.nvim_buf_get_extmarks(_G.buf, R.ns, 0, -1, {}) end
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'sym', detail = 'd' }, { start_row = 0, end_row = 0 })
    R.place(_G.buf, { line = 0, symbol = '', summary = 'ov1', detail = 'd' }, { start_row = 0, end_row = 0 })
    local c1 = count()
    R.place(_G.buf, { line = 0, symbol = '', summary = 'ov2', detail = 'd' }, { start_row = 0, end_row = 0 })
    local sums = vim.tbl_map(function(x) return x.summary end, R.notes(_G.buf))
    table.sort(sums)
    return { c1 = c1, c2 = count(), sums = sums }
  end)()]])
  eq(res, { c1 = 2, c2 = 2, sums = { 'ov2', 'sym' } })
end

T['virt_lines']['expanded falls back to the summary when the detail is blank'] = function()
  local out = R.virt_lines({ line = 3, symbol = 'f', summary = 'Sum', detail = '  \n ' }, { expanded = true, indent = 0 })
  eq(#out, 1)
  eq(out[1][1][1], '┊ Sum')
end

T['finish'] = MiniTest.new_set()

T['finish']['rolls back successive replacements to the original mark after an edit'] = function()
  child.lua([[
    local range = { start_row = 2, end_row = 4 }
    local function place(text, provisional)
      return R.place(buf, { line = 3, summary = text, detail = 'd', scope = 'file' }, range, provisional)
    end
    original = place('saved')
    R.attach(buf)
    place('draft', true)
    place('later', true)
    assert(#R.notes(buf) == 1 and R.notes(buf)[1].summary == 'later')
    vim.api.nvim_buf_set_lines(buf, 0, 0, false, { 'inserted' })
    R.finish(buf, false)
  ]])
  local m = marks()
  eq(#m, 1)
  eq(m[1][1], child.lua_get('original'))
  eq(m[1][4].virt_lines[1][1][1], '┊ saved')
  local note = child.lua_get('R.notes(buf)[1]')
  eq({ note.line, note.end_line }, { 4, 6 })
end

T['finish']['a complete file run drops omitted file notes and keeps deep notes'] = function()
  child.lua([[
    local function place(row, scope, text, provisional)
      R.place(buf, { line = row + 1, scope = scope, summary = text, detail = 'd' },
        { start_row = row, end_row = row }, provisional)
    end
    place(1, 'file', 'omitted')
    place(2, 'file', 'old')
    place(3, 'deep', 'deep')
    place(2, 'file', 'new', true)
    R.finish(buf, true, true)
    R.finish(buf, false)
  ]])
  eq(#marks(), 2)
  eq(child.lua_get([[vim.tbl_map(function(n) return n.summary end, R.notes(buf))]]), { 'new', 'deep' })
end

T['refresh'] = MiniTest.new_set()

local function setup_win(nlines)
  child.o.lines = 40
  child.o.columns = 80
  child.lua(([[
    local lines = {}
    for i = 1, %d do lines[i] = 'line ' .. i end
    vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, lines)
    vim.api.nvim_set_current_buf(_G.buf)
  ]]):format(nlines or 30))
end

local LONG = string.rep('detail words ', 15)

local function place_nested()
  return child.lua_get(([[(function()
    local o = R.place(_G.buf, { line = 3, symbol = 'line', summary = 'outer', detail = %q }, { start_row = 2, end_row = 20 })
    local i = R.place(_G.buf, { line = 6, symbol = 'line', summary = 'inner', detail = %q }, { start_row = 5, end_row = 8 })
    return { o, i }
  end)()]]):format(LONG, LONG))
end

local function vcount(row)
  return child.lua_get(([[vim.api.nvim_win_text_height(0, { start_row = %d, end_row = %d, end_vcol = 0 }).fill]]):format(row, row))
end

local function cursor_refresh(row)
  child.lua(([[vim.api.nvim_win_set_cursor(0, { %d, 0 }); R.refresh(0)]]):format(row))
end

T['refresh']['expands the innermost note under the cursor'] = function()
  setup_win()
  local ids = place_nested()
  cursor_refresh(6)
  eq(vcount(5) > 1, true)
  eq(vcount(2), 1)
  eq(child.lua_get(([[R.state[_G.buf].expanded]])), ids[2])
end

T['refresh']['moving to the outer range swaps the expansion'] = function()
  setup_win()
  place_nested()
  cursor_refresh(6)
  cursor_refresh(15)
  eq(vcount(2) > 1, true)
  eq(vcount(5), 1)
end

T['refresh']['outside every note collapses all'] = function()
  setup_win()
  place_nested()
  cursor_refresh(6)
  cursor_refresh(25)
  eq(vcount(2), 1)
  eq(vcount(5), 1)
  eq(child.lua_get([[R.state[_G.buf].expanded]]), vim.NIL)
end

T['refresh']['wraps a note above line 1 to each split width even with nowrap'] = function()
  setup_win()
  local counts = child.lua_get([[(function()
    local wide = vim.api.nvim_get_current_win()
    vim.cmd.vsplit()
    local narrow = vim.api.nvim_get_current_win()
    vim.cmd('vertical resize 18')
    vim.wo[narrow].wrap = false
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'S', detail = ('word '):rep(28) }, { start_row = 0, end_row = 9 })
    local result = {}
    for _, win in ipairs({ wide, narrow }) do
      R.refresh(win)
      local height = vim.api.nvim_win_text_height(win, { start_row = 0, end_row = 0, end_vcol = 0 }).fill
      result[#result + 1] = { height, vim.api.nvim_win_call(win, vim.fn.winsaveview).topfill }
    end
    return result
  end)()]])
  eq(counts[1][1] > 1, true)
  eq(counts[2][1] > counts[1][1], true)
  eq(counts[1][2], counts[1][1])
  eq(counts[2][2], counts[2][1])
end

T['refresh']['shows a long multibyte word across the screen rows above line 1'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'S', detail = ('日'):rep(85) .. 'end' }, { start_row = 0, end_row = 9 })
  ]])
  cursor_refresh(1)
  local height = vcount(0)
  eq(height > 2, true)
  local rows = child.get_screenshot().text
  local count = 0
  for i = 1, height do
    local _, characters = table.concat(rows[i]):gsub('日', '')
    count = count + characters
  end
  eq(count, 85)
  eq(table.concat(rows[height]):find('end', 1, true) ~= nil, true)
  eq(table.concat(rows[height + 1]):find('line 1', 1, true) ~= nil, true)
end

T['refresh']['reveals the overview then the symbol note above line 1'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 0, symbol = '', summary = 'OV', detail = 'OVERVIEW detail' }, { start_row = 0, end_row = 0 })
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'SYMBOL', detail = 'sd' }, { start_row = 0, end_row = 10 })
    vim.cmd('normal! gg')
    R.refresh(0)
  ]])
  local rows = child.get_screenshot().text
  eq(table.concat(rows[1]):find('OVERVIEW', 1, true) ~= nil, true)
  eq(table.concat(rows[2]):find('SYMBOL', 1, true) ~= nil, true)
  eq(table.concat(rows[3]):find('line 1', 1, true) ~= nil, true)
end

T['refresh']['keeps the overview on top when the symbol note was placed first'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'SYMBOL', detail = 'sd' }, { start_row = 0, end_row = 10 })
    R.place(_G.buf, { line = 0, symbol = '', summary = 'OVERVIEW', detail = 'od' }, { start_row = 0, end_row = 0 })
    vim.cmd('normal! gg')
    vim.api.nvim_win_set_cursor(0, { 5, 0 })
    R.refresh(0)
  ]])
  local rows = child.get_screenshot().text
  eq(table.concat(rows[1]):find('OVERVIEW', 1, true) ~= nil, true)
  eq(table.concat(rows[2]):find('SYMBOL', 1, true) ~= nil or table.concat(rows[2]):find('sd', 1, true) ~= nil, true)
end

T['refresh']['scrolling down from the top moves the view, and returning reveals again'] = function()
  setup_win(100)
  child.lua([[
    R.place(_G.buf, { line = 0, symbol = '', summary = 'OV', detail = 'od' }, { start_row = 0, end_row = 0 })
    R.place(_G.buf, { line = 1, symbol = 'line', summary = 'SYM', detail = 'sd' }, { start_row = 0, end_row = 3 })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    R.refresh(0)
  ]])
  local function view()
    return child.lua_get([[(function() local v = vim.fn.winsaveview(); return { v.topline, v.topfill } end)()]])
  end
  eq(view(), { 1, 2 })
  local seen = {}
  for _ = 1, 3 do
    child.type_keys('<C-e>')
    seen[#seen + 1] = view()
  end
  eq(seen, { { 1, 1 }, { 1, 0 }, { 2, 0 } })
  child.type_keys('<C-y>')
  eq(view(), { 1, 2 })
  child.type_keys('<C-e>', '<C-e>', '<C-e>', '20j', 'gg')
  eq(view(), { 1, 2 })
  child.type_keys('<C-e>', '10j', '10k')
  eq(view(), { 1, 2 })
end

T['refresh']['does not touch topfill when scrolled past line 1'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 0, symbol = '', summary = 'OV', detail = 'od' }, { start_row = 0, end_row = 0 })
    vim.api.nvim_win_set_cursor(0, { 15, 0 })
    vim.fn.winrestview({ topline = 10 })
    R.refresh(0)
  ]])
  eq(child.lua_get([[vim.fn.winsaveview().topfill]]), 0)
  eq(child.lua_get([[vim.fn.winsaveview().topline]]), 10)
end

T['mark_stale'] = MiniTest.new_set()

T['mark_stale']['flags only notes intersecting an edit'] = function()
  setup_win()
  local ids = child.lua_get([[(function()
    local a = R.place(_G.buf, { line = 6, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 5, end_row = 8 })
    local b = R.place(_G.buf, { line = 13, symbol = 'line', summary = 'B', detail = 'b' }, { start_row = 12, end_row = 14 })
    R.attach(_G.buf)
    R.attach(_G.buf)
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, { 'changed' })
    vim.wait(1000, function() return R.state[_G.buf].notes[a].stale == true end)
    return { a, b }
  end)()]])
  local st = child.lua_get(([[{ a = R.state[_G.buf].notes[%d].stale, b = R.state[_G.buf].notes[%d].stale }]]):format(ids[1], ids[2]))
  eq(st.a, true)
  eq(st.b == nil or st.b == vim.NIL or st.b == false, true)
  local function hl(id)
    return child.lua_get(([[vim.api.nvim_buf_get_extmark_by_id(_G.buf, R.ns, %d, { details = true })[3].virt_lines[1][1][2] ]]):format(id))
  end
  eq(hl(ids[1]), 'AnnotateStale')
  eq(hl(ids[2]), 'AnnotateNote')
end

T['mark_stale']['edit variants against a note on rows 5-8'] = function()
  setup_win()
  local function stale_after(edit)
    return child.lua_get(([[(function()
      R.clear(_G.buf)
      vim.api.nvim_buf_set_lines(_G.buf, 0, -1, false, vim.fn.map(vim.fn.range(1, 30), '"line " . v:val'))
      local id = R.place(_G.buf, { line = 6, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 5, end_row = 8 })
      R.attach(_G.buf)
      %s
      vim.wait(100)
      return R.state[_G.buf].notes[id].stale == true
    end)()]]):format(edit))
  end
  eq(stale_after([[vim.api.nvim_buf_set_lines(_G.buf, 4, 5, false, { 'edited above' })]]), false)
  eq(stale_after([[vim.api.nvim_buf_set_lines(_G.buf, 5, 5, false, { 'x' })]]), false)
  eq(stale_after([[vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, {})]]), true)
  eq(stale_after([[vim.api.nvim_buf_set_lines(_G.buf, 6, 6, false, { 'inside' })]]), true)
end

T['mark_stale']['attach registers a single on_lines callback'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 6, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 5, end_row = 8 })
    R.attach(_G.buf)
    R.attach(_G.buf)
    _G.calls = 0
    local orig = R.mark_stale
    R.mark_stale = function(...) _G.calls = _G.calls + 1; return orig(...) end
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, { 'x' })
    vim.wait(500, function() return _G.calls > 0 end)
    vim.wait(100)
  ]])
  eq(child.lua_get([[_G.calls]]), 1)
end

T['mark_stale']['callback detaches once state is gone'] = function()
  setup_win()
  child.lua([[
    R.place(_G.buf, { line = 6, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 5, end_row = 8 })
    R.attach(_G.buf)
    R.clear(_G.buf)
    vim.api.nvim_buf_set_lines(_G.buf, 6, 7, false, { 'x' })
    vim.wait(100)
  ]])
  eq(child.lua_get([[R.state[_G.buf] == nil]]), true)
  eq(child.lua_get([[R.attached[_G.buf] == nil]]), true)
end

T['notes'] = MiniTest.new_set()

T['notes']['sorts by line and keeps the overview at 0'] = function()
  local n = child.lua_get([[(function()
    R.place(_G.buf, { line = 6, symbol = 'line', summary = 'B', detail = 'b' }, { start_row = 5, end_row = 5 })
    R.place(_G.buf, { line = 0, symbol = '', summary = 'O', detail = 'o' }, { start_row = 0, end_row = 0 })
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 2 })
    return vim.tbl_map(function(x) return x.summary .. x.line end, R.notes(_G.buf))
  end)()]])
  eq(n, { 'O0', 'A3', 'B6' })
end

T['notes']['returns an empty list for an unknown buffer'] = function()
  eq(child.lua_get([[R.notes(_G.buf)]]), {})
end

T['clear'] = MiniTest.new_set()

T['clear']['removes marks and state'] = function()
  child.lua([[
    R.place(_G.buf, { line = 3, symbol = 'line', summary = 'A', detail = 'a' }, { start_row = 2, end_row = 2 })
    R.clear(_G.buf)
  ]])
  eq(#marks(), 0)
  eq(child.lua_get([[R.state[_G.buf] == nil]]), true)
end

T['highlights'] = MiniTest.new_set()

T['highlights']['every group is defined after boot'] = function()
  eq(child.lua_get([[vim.tbl_map(function(name)
    return next(vim.api.nvim_get_hl(0, { name = name })) ~= nil
  end, { 'AnnotateNote', 'AnnotateStale', 'AnnotateOverview' })]]), { true, true, true })
end

T['highlights']['default links come back after a colorscheme that leaves them out'] = function()
  child.cmd('colorscheme redshift')
  child.cmd('colorscheme modus-vivendi')
  eq(child.lua_get([[vim.tbl_map(function(name)
    return vim.api.nvim_get_hl(0, { name = name, link = true }).link
  end, { 'AnnotateNote', 'AnnotateStale', 'AnnotateOverview' })]]), { 'Comment', 'NonText', 'Special' })
end

T['highlights']['a colorscheme that sets them keeps its own colors'] = function()
  child.cmd('colorscheme modus-vivendi')
  child.cmd('colorscheme redshift')
  local got = child.lua_get([[{
    note = vim.api.nvim_get_hl(0, { name = 'AnnotateNote', link = false }).fg,
    comment = vim.api.nvim_get_hl(0, { name = 'Comment', link = false }).fg,
    palette = require('config.redshift').palette.note,
  }]])
  eq(('#%06x'):format(got.note), got.palette)
  eq(got.palette, '#c0af59')
  eq(got.note ~= got.comment, true)
end

return T
