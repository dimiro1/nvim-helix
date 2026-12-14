local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

local eq = MiniTest.expect.equality

T['the generated declarations own every global spec and its mapping options'] = function()
  child.lua([[
    local generated = assert(package.loaded['config.keymap_specs'])
    assert(require('config.keymaps').specs == generated)
    local seen = {}
    for _, spec in ipairs(generated) do
      local modes = type(spec[1]) == 'table' and spec[1] or { spec[1] }
      for _, mode in ipairs(modes) do
        local key = mode .. ' ' .. spec[2]
        assert(not seen[key], 'Duplicate mapping: ' .. key)
        seen[key] = true
        local info = vim.fn.maparg(spec[2], mode, false, true)
        assert((info.callback or info.rhs) == spec[3], key)
        assert(info.desc == spec[4] and info.silent == 1, key)
        assert(info.expr == (spec.expr and 1 or 0), key)
        assert(info.noremap == (spec.remap and 0 or 1), key)
        assert(info.replace_keycodes == (spec.expr and spec.replace_keycodes ~= false and 1 or 0), key)
      end
    end
  ]])
end

T['every spec in the keymap data is mapped'] = function()
  local unmapped = child.lua_get([[(function()
    local out = {}
    for _, spec in ipairs(require('config.keymaps').specs) do
      local modes = type(spec[1]) == 'table' and spec[1] or { spec[1] }
      for _, m in ipairs(modes) do
        if vim.tbl_isempty(vim.fn.maparg(spec[2], m, false, true)) then
          table.insert(out, m .. ' ' .. spec[2])
        end
      end
    end
    return out
  end)()]])
  eq(unmapped, {})
end

T['every mapping has a description for the infobox'] = function()
  local missing = child.lua_get([[(function()
    local out = {}
    for _, spec in ipairs(require('config.keymaps').specs) do
      local modes = type(spec[1]) == 'table' and spec[1] or { spec[1] }
      for _, m in ipairs(modes) do
        local info = vim.fn.maparg(spec[2], m, false, true)
        if info.desc == nil or info.desc == '' then
          table.insert(out, m .. ' ' .. spec[2])
        end
      end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['neovim default gr-family is removed so gr fires instantly'] = function()
  for _, lhs in ipairs({ 'grr', 'grn', 'gri', 'grt', 'grx' }) do
    eq(child.lua_get(([[vim.fn.maparg('%s', 'n')]]):format(lhs)), '', lhs)
  end
  eq(child.lua_get([[vim.fn.maparg('gra', 'n')]]), '')
  eq(child.lua_get([[vim.fn.maparg('gra', 'x')]]), '')
end

T['nothing gr-prefixed shadows gr — in any mode, ever'] = function()
  local leftovers = child.lua_get([[(function()
    local out = {}
    for _, mode in ipairs({ 'n', 'x' }) do
      for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
        if vim.startswith(map.lhs, 'gr') and #map.lhs > 2 then
          table.insert(out, mode .. ' ' .. map.lhs)
        end
      end
    end
    return out
  end)()]])
  eq(leftovers, {})
end

T['LSP jumps are mapped'] = function()
  for _, lhs in ipairs({ 'gd', 'gy', 'gi', 'gr' }) do
    eq(
      child.lua_get(([[vim.tbl_isempty(vim.fn.maparg('%s', 'n', false, true))]]):format(lhs)),
      false
    )
  end
end

T['gw jumps with flash labels in normal and visual mode'] = function()
  for _, mode in ipairs({ 'n', 'x' }) do
    eq(child.lua_get(([[vim.fn.maparg('gw', '%s', false, true).desc]]):format(mode)), 'Jump (flash)', mode)
  end
  -- gW is unmapped: flash owns the lowercase gw, no capital sibling
  eq(child.lua_get([[vim.fn.maparg('gW', 'n')]]), '')
end

T['gw searches and jumps to a visible match'] = function()
  child.o.lines = 20
  child.o.columns = 80
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'start', '', '  needle here', '', 'end' })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
  ]])
  child.type_keys(25, 'gw', 'needle', '<CR>')
  eq(vim.wait(2000, function() return not child.is_blocked() end, 20), true)
  eq(child.lua_get([[vim.api.nvim_win_get_cursor(0)]]), { 3, 2 })
  eq(child.lua_get([[vim.fn.execute('messages'):find('Flash error', 1, true)]]), vim.NIL)
end

T['flash leaves the f/t/F/T and / search grammar stock'] = function()
  -- flash's char and search modes would rebind these; both are disabled so
  -- the jump only ever fires from the explicit gw invocation
  for _, mode in ipairs({ 'n', 'x', 'o' }) do
    for _, lhs in ipairs({ 'f', 't', 'F', 'T', ';', ',' }) do
      eq(child.lua_get(([[vim.fn.maparg('%s', '%s')]]):format(lhs, mode)), '', mode .. ' ' .. lhs)
    end
  end
end

T['space-w opens the window infobox, not a remap to a bare <C-w>'] = function()
  eq(child.lua_get([[(function()
    local map = vim.fn.maparg('<Leader>w', 'n', false, true)
    return { rhs = map.rhs, callback = type(map.callback), remap = map.noremap == 0 }
  end)()]]), { callback = 'function', remap = false })
  eq(child.lua_get([[vim.fn.maparg('<Leader>w', 'n', false, true).desc]]), 'Window mode')
end

T['space-w shows the window infobox even when typed quickly'] = function()
  -- Space and w arrive together, well inside 'timeoutlen': the case where a
  -- plain remap left a pending ^W and no infobox.
  child.lua([[
    vim.defer_fn(function()
      local text = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype == 'wk' then
          vim.list_extend(text, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
        end
      end
      _G.infobox_text = table.concat(text, '\n')
      vim.api.nvim_input('<Esc>')
    end, 600)
  ]])
  child.type_keys('<Space>w')
  local captured = vim.wait(2000, function()
    return not child.is_blocked() and child.lua_get([[_G.infobox_text ~= nil]])
  end)
  eq(captured, true)
  local text = child.lua_get([[_G.infobox_text]])
  eq(text:find('Zoom window', 1, true) ~= nil, true)
  eq(text:find('Move vertical separator left', 1, true) ~= nil, true)
end

T['space-w runs native window commands'] = function()
  child.lua([[vim.cmd.edit('init.lua')]])
  child.type_keys('<Space>w', 'v')
  eq(#child.api.nvim_tabpage_list_wins(0), 2)
  child.type_keys('<Space>w', 'o')
  eq(#child.api.nvim_tabpage_list_wins(0), 1)
end

T['width resize command follows the key as a separator arrow'] = function()
  local cmd = function(key, has_right, count)
    return child.lua_get(
      ([[require('config.keymaps').width_resize_cmd('%s', %s, %d)]]):format(key, tostring(has_right), count)
    )
  end
  eq(cmd('>', true, 1), 'vertical resize +1')
  eq(cmd('<', true, 1), 'vertical resize -1')
  eq(cmd('>', false, 1), 'vertical resize -1')
  eq(cmd('<', false, 1), 'vertical resize +1')
  eq(cmd('<', false, 7), 'vertical resize +7')
end

T['width resize keys replace the native grow/shrink'] = function()
  eq(child.lua_get([[vim.fn.maparg('<C-w><', 'n', false, true).desc]]), 'Move vertical separator left')
  eq(child.lua_get([[vim.fn.maparg('<C-w>>', 'n', false, true).desc]]), 'Move vertical separator right')
end

T['number keys select windows in screen order through either prefix'] = function()
  for _, layout in ipairs({
    'vsplit | split | wincmd h | split',
    'split | vsplit | wincmd k | vsplit',
  }) do
    child.cmd('only')
    child.cmd(layout)
    local corners = child.lua_get([[(function()
      local wins = vim.api.nvim_tabpage_list_wins(0)
      table.sort(wins, function(a, b)
        local x, y = vim.api.nvim_win_get_position(a), vim.api.nvim_win_get_position(b)
        if x[1] == y[1] then return x[2] < y[2] end
        return x[1] < y[1]
      end)
      return wins
    end)()]])
    for _, prefix in ipairs({ '<C-w>', '<Space>w' }) do
      for _, index in ipairs({ 4, 1, 3, 2 }) do
        child.type_keys(prefix, tostring(index))
        eq(child.api.nvim_get_current_win(), corners[index])
      end
    end
  end
end

T['number keys stop at four so higher digits stay native counts'] = function()
  for index = 1, 4 do
    eq(child.lua_get(([[vim.fn.maparg('<C-w>%d', 'n', false, true).desc]]):format(index)), 'Go to window ' .. index)
  end
  for index = 5, 9 do
    eq(child.fn.maparg('<C-w>' .. index, 'n'), '')
  end
  child.cmd('split')
  local height = child.api.nvim_win_get_height(0)
  child.type_keys('<C-w>', '5', '-')
  eq(child.api.nvim_win_get_height(0), height - 5)
end

T['ctrl-digit selects windows in normal, insert, and terminal mode'] = function()
  for index = 1, 4 do
    for _, mode in ipairs({ 'n', 'i', 't' }) do
      eq(
        child.lua_get(([[vim.fn.maparg('<C-%d>', '%s', false, true).desc]]):format(index, mode)),
        'Go to window ' .. index
      )
    end
  end
  for index = 5, 9 do
    eq(child.fn.maparg('<C-' .. index .. '>', 'n'), '')
  end

  local left = child.api.nvim_get_current_win()
  child.cmd('vsplit')
  local right = child.api.nvim_get_current_win()

  for index, win in ipairs({ left, right, right, right }) do
    child.type_keys('<C-' .. index .. '>')
    eq(child.api.nvim_get_current_win(), win)
  end

  child.type_keys('<C-1>', 'i', '<C-2>')
  eq(child.api.nvim_get_current_win(), right)
  eq(child.fn.mode(), 'i')
  child.type_keys('<Esc>')

  child.api.nvim_set_current_win(left)
  child.cmd('terminal')
  child.cmd('startinsert')
  eq(child.fn.mode(), 't')
  child.type_keys('<C-2>')
  eq(child.api.nvim_get_current_win(), right)
end

T['number keys handle a single window and spanning windows'] = function()
  local top = child.api.nvim_get_current_win()
  for index = 1, 4 do
    child.type_keys('<C-w>', tostring(index))
    eq(child.api.nvim_get_current_win(), top)
  end
  child.cmd('split')
  local left = child.api.nvim_get_current_win()
  child.cmd('vsplit')
  local right = child.api.nvim_get_current_win()
  for index, win in ipairs({ top, left, right, right }) do
    child.type_keys('<C-w>', tostring(index))
    eq(child.api.nvim_get_current_win(), win)
  end
end

T['number keys read across before wrapping in uneven layouts'] = function()
  child.o.lines = 40
  local top_left = child.api.nvim_get_current_win()
  child.cmd('vsplit')
  local top_right = child.api.nvim_get_current_win()
  child.cmd('split')
  local bottom_right = child.api.nvim_get_current_win()
  child.api.nvim_set_current_win(top_left)
  child.cmd('split')
  local bottom_left = child.api.nvim_get_current_win()
  child.cmd('resize 8')
  for _, prefix in ipairs({ '<C-w>', '<Space>w' }) do
    for index, win in ipairs({ top_left, top_right, bottom_right, bottom_left }) do
      child.type_keys(prefix, tostring(index))
      eq(child.api.nvim_get_current_win(), win)
    end
  end
end

T['number keys ignore floats and windows in other tabs'] = function()
  local left = child.api.nvim_get_current_win()
  child.cmd('vsplit')
  local right = child.api.nvim_get_current_win()
  child.cmd('tabnew | tabprevious')
  child.lua([[
    vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {
      relative = 'editor', row = 0, col = 0, width = 10, height = 3,
    })
  ]])
  for _, prefix in ipairs({ '<C-w>', '<Space>w' }) do
    for index, win in ipairs({ left, right, right, right }) do
      child.type_keys(prefix, tostring(index))
      eq(child.api.nvim_get_current_win(), win)
    end
  end
end

local function split_side_by_side()
  child.o.columns = 101
  child.lua([[
    vim.cmd('vsplit')
    vim.cmd('1wincmd w')
    vim.cmd('vertical resize 50')
  ]])
end

local function left_width()
  return child.lua_get([[vim.api.nvim_win_get_width(vim.fn.win_getid(1))]])
end

T['in the left window the separator follows the key'] = function()
  split_side_by_side()
  eq(child.lua_get([[vim.fn.winnr()]]), 1)
  child.type_keys('<C-w>', '>')
  eq(left_width(), 51)
  child.type_keys('<C-w>', '<')
  child.type_keys('<C-w>', '<')
  eq(left_width(), 49)
end

T['in the rightmost window the separator still follows the key'] = function()
  split_side_by_side()
  child.cmd('wincmd l')
  eq(child.lua_get([[vim.fn.winnr()]]), 2)
  child.type_keys('<C-w>', '>')
  eq(left_width(), 51)
  child.type_keys('<C-w>', '<')
  child.type_keys('<C-w>', '<')
  eq(left_width(), 49)
  eq(child.lua_get([[vim.fn.winnr()]]), 2)
end

T['in a middle window the right separator follows the key'] = function()
  child.o.columns = 152
  child.lua([[
    vim.cmd('vsplit | vsplit')
    vim.cmd('wincmd =')
    vim.cmd('2wincmd w')
  ]])
  local right_edge = function()
    return child.lua_get([[vim.fn.win_screenpos(0)[2] + vim.api.nvim_win_get_width(0)]])
  end
  local before = right_edge()
  local left_before = left_width()
  child.type_keys('<C-w>', '>')
  eq(right_edge(), before + 1)
  child.type_keys('<C-w>', '<')
  eq(right_edge(), before)
  eq(left_width(), left_before)
end

T['width resize honors a count'] = function()
  split_side_by_side()
  child.cmd('wincmd l')
  child.type_keys('5', '<C-w>', '<')
  eq(left_width(), 45)
end

T['width resize is a no-op without a vertical split'] = function()
  local cols = child.lua_get([[vim.o.columns]])
  child.type_keys('<C-w>', '<')
  child.type_keys('<C-w>', '>')
  eq(child.lua_get([[vim.api.nvim_win_get_width(0)]]), cols)
end

T['space-w resizes through the same separator-arrow mapping'] = function()
  split_side_by_side()
  child.cmd('wincmd l')
  child.type_keys('<Space>', 'w', '<')
  eq(left_width(), 49)
end

T['space-w passes a count through'] = function()
  split_side_by_side()
  child.cmd('wincmd l')
  child.type_keys('5', '<Space>w', '<')
  eq(left_width(), 45)
end

local function open_completion()
  child.api.nvim_buf_set_lines(0, 0, -1, false, { 'alphabet alphanumeric', '' })
  child.type_keys('Gi', 'alph')
  eq(vim.wait(1000, function() return child.fn.pumvisible() == 1 end), true)
  local info = child.fn.complete_info({ 'selected', 'items' })
  eq(info.selected, -1)
  return info.items
end

T['Tab accepts the first suggestion without a selection'] = function()
  local items = open_completion()
  child.type_keys('<Tab>')
  eq(child.api.nvim_get_current_line(), items[1].word)
  eq(child.fn.pumvisible(), 0)
end

for _, key in ipairs({ '<Tab>', '<CR>' }) do
  T[key .. ' accepts the highlighted suggestion without inserting extra text'] = function()
    local items = open_completion()
    child.type_keys('<Down>', '<Down>')
    eq(child.fn.complete_info({ 'selected' }).selected, 1)
    child.type_keys(key)
    eq(child.api.nvim_buf_get_lines(0, 1, -1, false), { items[2].word })
    eq(child.fn.pumvisible(), 0)
  end
end

T['Enter starts a new line when the menu has no selection'] = function()
  open_completion()
  child.type_keys('<CR>')
  eq(child.api.nvim_buf_get_lines(0, 1, -1, false), { 'alph', '' })
end

T['Enter still splits paired brackets'] = function()
  child.type_keys('i(', '<CR>')
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), { '(', '', ')' })
end

T['Tab still indents and jumps between snippet fields without a menu'] = function()
  child.type_keys('i', '<Tab>')
  eq(child.api.nvim_get_current_line(), '\t')
  child.lua([[vim.snippet.expand('$1 + $2')]])
  eq(child.api.nvim_win_get_cursor(0), { 1, 1 })
  child.type_keys('<Tab>')
  eq(child.api.nvim_win_get_cursor(0), { 1, 4 })
end

T['cmdline Ctrl-N and Ctrl-P select from the auto-opened menu'] = function()
  child.type_keys(':', 'ech')
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  eq(child.lua_get([[vim.fn.cmdcomplete_info().selected]]), -1)
  child.type_keys('<C-n>')
  local first = child.lua_get([[vim.fn.cmdcomplete_info().selected]])
  eq(first >= 0, true)
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  child.type_keys('<C-n>')
  eq(child.lua_get([[vim.fn.cmdcomplete_info().selected]]) ~= first, true)
  child.type_keys('<C-p>')
  eq(child.lua_get([[vim.fn.cmdcomplete_info().selected]]), first)
  child.type_keys('<Esc>')
end

T['cmdline Ctrl-P can select backward from an unselected menu'] = function()
  child.type_keys(':', 'ech')
  eq(child.lua_get([[vim.fn.cmdcomplete_info().selected]]), -1)
  child.type_keys('<C-p>')
  eq(child.lua_get([[vim.fn.cmdcomplete_info().selected >= 0]]), true)
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  child.type_keys('<Esc>')
end

T['cmdline arrows recall full history past the completion menu'] = function()
  child.type_keys(':', 'echo 42', '<CR>')
  eq(child.lua_get([[vim.fn.histget(':', -1)]]), 'echo 42')
  child.type_keys(':', 'ech')
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  child.type_keys('<Up>')
  eq(child.lua_get([[vim.fn.getcmdline()]]), 'echo 42')
  child.type_keys('<Down>')
  eq(child.lua_get([[vim.fn.getcmdline()]]), 'ech')
  child.type_keys('<Esc>')
end

T['cmdline Ctrl-K deletes from the cursor through the right edge'] = function()
  child.type_keys(':', 'echo abc', '<C-a>', '<Right><Right><Right><Right>')
  eq(child.lua_get([[vim.fn.getcmdpos()]]), 5)
  child.type_keys('<C-k>')
  eq(child.lua_get([[vim.fn.getcmdline()]]), 'echo')
  child.type_keys('<Esc>')
end

T['cmdline ctrl-a/ctrl-e jump to start and end'] = function()
  -- typing pops the completion menu, so this also covers the
  -- dismiss-menu-first branch of both mappings
  child.type_keys(':', 'echo')
  child.type_keys('<C-a>')
  eq(child.lua_get([[vim.fn.getcmdpos()]]), 1)
  child.type_keys('<C-e>')
  eq(child.lua_get([[vim.fn.getcmdpos()]]), 5)
  eq(child.lua_get([[vim.fn.getcmdline()]]), 'echo')
  child.type_keys('<Esc>')
end

T['double Esc clears search highlights'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'foo bar foo', 'baz' })
    vim.o.hlsearch = true
  ]])
  child.type_keys('/foo<CR>')
  eq(child.lua_get([[vim.v.hlsearch]]), 1)
  child.type_keys('<Esc><Esc>')
  eq(child.lua_get([[vim.v.hlsearch]]), 0)
end

T['marks survive: m is not remapped'] = function()
  eq(child.lua_get([[vim.fn.maparg('m', 'n')]]), '')
end

T['vim grammar survives: ge and native brackets stay stock'] = function()
  eq(child.lua_get([[vim.fn.maparg('ge', 'n')]]), '')
  -- ]b/[b buffer nav are neovim defaults the config must not clobber
  eq(child.lua_get([[vim.fn.maparg(']b', 'n') ~= '']]), true)
  eq(child.lua_get([[vim.fn.maparg('[b', 'n') ~= '']]), true)
end

T['Space Space is unmapped and Space b opens the buffer picker'] = function()
  eq(child.lua_get([[vim.fn.maparg('<Leader><Space>', 'n')]]), '')
  eq(child.lua_get([[vim.fn.maparg('<Leader>b', 'n', false, true).desc]]), 'Open buffer picker')
end

return T
