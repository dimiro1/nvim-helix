local R = require('config.annotate_render')

local eq = MiniTest.expect.equality

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.lua([[
        R = require('config.annotate_render')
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

T['wrap'] = MiniTest.new_set()

T['wrap']['clamps a tiny width to 20'] = function()
  eq(R.wrap('a b c', 3), { 'a b c' })
end

T['wrap']['splits a word longer than the width'] = function()
  eq(R.wrap(string.rep('x', 30), 20), { string.rep('x', 20), string.rep('x', 10) })
end

T['wrap']['wraps on words within the width'] = function()
  local out = R.wrap(string.rep('word ', 40), 20)
  eq(#out > 1, true)
  for _, l in ipairs(out) do
    eq(#l <= 20, true)
  end
end

T['wrap']['splits multibyte words by display cells without cutting characters'] = function()
  local input = ('日'):rep(30)
  local out = R.wrap(input, 20)
  eq(#out > 1, true)
  for _, l in ipairs(out) do
    eq(vim.fn.strdisplaywidth(l) <= 20, true)
    eq(vim.fn.strchars(l) * 3, #l)
  end
  eq(table.concat(out), input)
end

T['virt_lines'] = MiniTest.new_set()

local base = { line = 3, symbol = 'f', summary = 'S', detail = 'D' }
local compact = { expanded = false, indent = 4, width = 80 }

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

T['virt_lines']['expanded wraps the detail'] = function()
  local note = vim.tbl_extend('force', base, { detail = string.rep('word ', 40) })
  local out = R.virt_lines(note, { expanded = true, indent = 2, width = 40 })
  eq(#out > 1, true)
  for _, l in ipairs(out) do
    eq(vim.startswith(l[1][1], '  ┊ '), true)
    eq(vim.fn.strdisplaywidth(l[1][1]) <= 40, true)
  end
end

T['virt_lines']['collapses newlines in the summary'] = function()
  local note = vim.tbl_extend('force', base, { summary = 'one\ntwo\n\n  three' })
  eq(R.virt_lines(note, compact), { { { '    ┊ one two three', 'AnnotateNote' } } })
end

T['virt_lines']['collapses newlines in the detail'] = function()
  local note = vim.tbl_extend('force', base, { detail = 'one\ntwo' })
  eq(R.virt_lines(note, { expanded = true, indent = 0, width = 80 }), { { { '┊ one two', 'AnnotateNote' } } })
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

T['highlights']['default links exist after boot'] = function()
  child.lua([[require('config.annotate_render')]])
  eq(child.lua_get([[vim.api.nvim_get_hl(0, { name = 'AnnotateNote' }).link]]), 'Comment')
  eq(child.lua_get([[vim.api.nvim_get_hl(0, { name = 'AnnotateStale' }).link]]), 'NonText')
  eq(child.lua_get([[vim.api.nvim_get_hl(0, { name = 'AnnotateOverview' }).link]]), 'Special')
end

return T
