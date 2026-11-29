local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

local function set_lines(lines, col)
  child.lua([[
    local lines, col = ...
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { 1, col or 0 })
  ]], { lines, col or 0 })
end

local function lines()
  return child.api.nvim_buf_get_lines(0, 0, -1, false)
end

T['gS splits and rejoins arguments while respecting nested commas'] = function()
  local original = 'call(alpha, nested(beta, gamma), "a,b")'
  set_lines({ original }, 6)
  child.type_keys('gS')
  eq(lines(), { 'call(', '\talpha,', '\tnested(beta, gamma),', '\t"a,b"', ')' })
  child.type_keys('gS')
  eq(lines(), { original })
end

T['Space q removes a buffer and keeps its windows'] = function()
  child.lua([[
    _G.removed_buf = vim.api.nvim_get_current_buf()
    vim.cmd.vsplit()
    _G.windows = vim.api.nvim_list_wins()
  ]])
  child.type_keys('<Space>q')
  eq(child.lua_get([[vim.api.nvim_list_wins()]]), child.lua_get([[_G.windows]]))
  eq(child.lua_get([[vim.fn.buflisted(_G.removed_buf)]]), 0)
  eq(child.lua_get([[vim.api.nvim_get_current_buf() ~= _G.removed_buf]]), true)
end

T['alignment previews assignments on a visual selection'] = function()
  set_lines({ 'a = 1', 'long_name = 2' })
  child.type_keys('Vj<Space>oa=<CR>')
  eq(lines(), { 'a         = 1', 'long_name = 2' })
end

T['alignment can be canceled without changing the selection text'] = function()
  local original = { 'a = 1', 'long_name = 2' }
  set_lines(original)
  child.type_keys('Vj<Space>oa=<Esc>')
  eq(lines(), original)
end

T['Alt movement preserves the selection and groups moves for undo'] = function()
  local original = { 'alpha', 'beta', 'gamma' }
  set_lines(original)
  child.type_keys('V<M-j><M-j>')
  eq(lines(), { 'beta', 'gamma', 'alpha' })
  eq(child.lua_get([[vim.fn.mode()]]), 'V')
  child.type_keys('<Esc>u')
  eq(lines(), original)
end

T['Space o m moves lines without Alt keys'] = function()
  set_lines({ 'alpha', 'beta', 'gamma' })
  child.type_keys('<Space>omj')
  eq(lines(), { 'beta', 'alpha', 'gamma' })
  child.type_keys('<Space>omk')
  eq(lines(), { 'alpha', 'beta', 'gamma' })
end

T['Space o m moves a selection horizontally and keeps it selected'] = function()
  set_lines({ 'abcde' }, 1)
  child.type_keys('vl<Space>oml')
  eq(lines(), { 'adbce' })
  eq(child.lua_get([[vim.fn.mode()]]), 'v')
  child.type_keys('<Space>omh')
  eq(lines(), { 'abcde' })
end

T['Space o m groups consecutive selection moves into one undo step'] = function()
  local original = { 'alpha', 'beta', 'gamma' }
  set_lines(original)
  child.type_keys('V<Space>omj<Space>omj')
  eq(lines(), { 'beta', 'gamma', 'alpha' })
  eq(child.lua_get([[vim.fn.mode()]]), 'V')
  child.type_keys('<Esc>u')
  eq(lines(), original)
end

T['exchange swaps two text objects'] = function()
  set_lines({ 'one two' })
  child.type_keys('<Space>oxiw', 'w', '<Space>oxiw')
  eq(lines(), { 'two one' })
end

T['duplication composes with text objects and dot-repeat'] = function()
  set_lines({ 'one two' })
  child.type_keys('<Space>odiw')
  eq(lines(), { 'oneone two' })
  child.type_keys('.')
  eq(lines(), { 'oneoneoneone two' })
end

T['the doubled duplicate operator acts on a line'] = function()
  set_lines({ 'one', 'two' })
  child.type_keys('<Space>odd')
  eq(lines(), { 'one', 'one', 'two' })
end

T['replace uses the selected register'] = function()
  set_lines({ 'old name' })
  child.lua([[vim.fn.setreg('a', 'new')]])
  child.type_keys('"a<Space>oriw')
  eq(lines(), { 'new name' })
end

T['sort handles comma-separated items inside a text object'] = function()
  set_lines({ '(charlie, alpha, bravo)' }, 3)
  child.type_keys('<Space>osi(')
  eq(lines(), { '(alpha, bravo, charlie)' })
end

T['evaluate replaces a selected Lua expression with its result'] = function()
  set_lines({ '6 * 7' })
  child.type_keys('v$<Space>o=')
  eq(lines(), { '42' })
end

T['new text operations preserve native ga, gm, gs and gx'] = function()
  for _, lhs in ipairs({ 'ga', 'gm', 'gs' }) do
    eq(child.lua_get(([[vim.fn.maparg('%s', 'n')]]):format(lhs)), '', lhs)
  end
  eq(child.lua_get([[vim.fn.maparg('gx', 'n', false, true).desc:find('Opens filepath or URI', 1, true) ~= nil]]), true)
  eq(child.lua_get([[vim.fn.maparg('gX', 'n')]]), '')
end

T['pattern highlighting matches whole markers and previews hex colors'] = function()
  set_lines({ 'TODO TODOING MYTODO FIXME HACK NOTE #87c3ff' })
  local matches = child.lua([[
    MiniHipatterns.update()
    vim.wait(1000, function() return #MiniHipatterns.get_matches() == 5 end)
    return vim.tbl_map(function(match) return match.highlighter end, MiniHipatterns.get_matches())
  ]])
  table.sort(matches)
  eq(matches, { 'fixme', 'hack', 'hex_color', 'note', 'todo' })
end

return T
