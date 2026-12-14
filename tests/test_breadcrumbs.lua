local bc = require('config.breadcrumbs')

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set()

local eq = MiniTest.expect.equality

T['build'] = MiniTest.new_set()

T['build']['joins scopes with the separator'] = function()
  eq(bc.build({}), '')
  eq(bc.build({ 'alpha' }), 'alpha')
  eq(bc.build({ 'config', 'render' }), 'config › render')
end

T['is_scope'] = MiniTest.new_set()

T['is_scope']['accepts declarations, rejects calls'] = function()
  eq(bc.is_scope('function_declaration'), true)
  eq(bc.is_scope('method_declaration'), true)
  eq(bc.is_scope('type_spec'), true)
  eq(bc.is_scope('class_definition'), true)
  eq(bc.is_scope('fn_form'), true)
  eq(bc.is_scope('lambda_form'), true)
  eq(bc.is_scope('macro_form'), true)
  eq(bc.is_scope('list'), false)
  eq(bc.is_scope('function_call'), false)
  eq(bc.is_scope('call_expression'), false)
  eq(bc.is_scope('identifier'), false)
end

T['standalone'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'NONE', '-n' })
      child.lua([[bc = dofile('lua/config/breadcrumbs.lua')]])
    end,
    post_once = child.stop,
  },
})

T['standalone']['a missing or failing parser leaves the statusline usable and can recover'] = function()
  child.lua([[
    local ts = vim.treesitter
    local original = ts.get_parser
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'local function greet() end' })
    vim.bo.filetype = 'lua'
    ts.get_parser = function() return nil end
    assert(bc.trail() == '' and #bc.scope_names() == 0)
    ts.get_parser = function()
      return { parse = function() error('temporarily unavailable') end }
    end
    assert(bc.trail() == '' and #bc.scope_names() == 0)
    ts.get_parser = original
    assert(bc.trail() == 'greet')
  ]])
end

T['standalone']['redraws reuse the same lookup until the cursor or text changes'] = function()
  child.lua([[
    local api = vim.api
    local get_parser = vim.treesitter.get_parser
    local line = 'local function one() end local function two() end'
    api.nvim_buf_set_lines(0, 0, -1, false, { line })
    vim.bo.filetype = 'lua'
    local count = 0
    vim.treesitter.get_parser = function(...)
      count = count + 1
      return get_parser(...)
    end
    api.nvim_win_set_cursor(0, { 1, line:find('one', 1, true) - 1 })
    assert(bc.trail() == 'one')
    local names = bc.scope_names()
    names[1] = 'changed by caller'
    local before = count
    assert(before > 0 and bc.trail() == 'one' and count == before)
    local col = line:find('two', 1, true) - 1
    api.nvim_win_set_cursor(0, { 1, col })
    assert(bc.trail() == 'two')
    api.nvim_buf_set_text(0, 0, col, 0, col + 3, { 'new' })
    api.nvim_win_set_cursor(0, { 1, col })
    assert(bc.trail() == 'new')
    vim.bo.filetype = 'no_such_parser'
    assert(bc.trail() == '')
  ]])
end

T['standalone']['buffers at the same cursor position have independent trails'] = function()
  child.lua([[
    local api = vim.api
    for _, name in ipairs({ 'left', 'right' }) do
      local buf = api.nvim_create_buf(false, true)
      api.nvim_set_current_buf(buf)
      api.nvim_buf_set_lines(buf, 0, -1, false, { 'local function ' .. name .. '() end' })
      vim.bo.filetype = 'lua'
      api.nvim_win_set_cursor(0, { 1, 0 })
      assert(bc.trail() == name)
    end
  ]])
end

T['in a live instance'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

T['in a live instance']['Fennel declarations nest without adding anonymous functions or calls'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {
      '(async-fn fetch [id]',
      '  (fn parse% [x]',
      '    (print x))',
      '  (parse% id))',
      '(defcommand Review "Review" [] (run))',
      '(fn setup [] (command! :Refresh "Refresh" (fn [] (run))))',
      '(lambda greet [x] (print x))',
      '(macro echo [x] x)',
      '(fn [x] (run x))',
    })
    vim.bo.filetype = 'fennel'
    bc = require('config.breadcrumbs')
    function at(line, word)
      local text = vim.api.nvim_buf_get_lines(0, line - 1, line, false)[1]
      vim.api.nvim_win_set_cursor(0, { line, text:find(word, 1, true) - 1 })
      return bc.scope_names()
    end
  ]])
  eq(child.lua_get([[at(3, 'print')]]), { 'fetch', 'parse%' })
  eq(child.lua_get('bc.trail()'), 'fetch › parse%%')
  local rendered = child.lua_get([[vim.api.nvim_eval_statusline(vim.o.statusline, { maxwidth = 180 }).str]])
  eq(rendered:find('› fetch › parse%', 1, true) ~= nil, true)
  child.lua([[bc.separator = ' / ']])
  eq(child.lua_get('bc.trail()'), 'fetch / parse%%')
  eq(child.lua_get([[at(4, 'parse%')]]), { 'fetch' })
  eq(child.lua_get([[at(5, 'run')]]), { 'Review' })
  eq(child.lua_get([[at(6, 'run')]]), { 'setup', 'Refresh' })
  eq(child.lua_get([[at(7, 'print')]]), { 'greet' })
  eq(child.lua_get([[at(8, 'echo')]]), { 'echo' })
  eq(child.lua_get([[at(9, 'run')]]), {})
end

T['in a live instance']['names the enclosing go function'] = function()
  local has_go = child.lua_get(
    [[(function()
      local ok, added = pcall(vim.treesitter.language.add, 'go')
      return ok and added == true
    end)()]]
  )
  if not has_go then
    MiniTest.skip('go parser not installed')
  end
  child.lua([[vim.api.nvim_buf_set_lines(0, 0, -1, false,
    { 'package main', '', 'func alpha(count int) {', '\tprintln(count)', '}' })
    vim.bo.filetype = 'go'
    vim.api.nvim_win_set_cursor(0, { 4, 2 })]])
  eq(child.lua_get([[require('config.breadcrumbs').scope_names()]]), { 'alpha' })
  -- through the real statusline machinery: trail joins the center segment
  local statusline = child.lua_get(
    [[vim.api.nvim_eval_statusline(vim.o.statusline, {}).str]]
  )
  eq(statusline:find('› alpha', 1, true) ~= nil, true)
end

T['in a live instance']['excludes lua calls from the trail'] = function()
  local has_lua = child.lua_get(
    [[(function()
      local ok, added = pcall(vim.treesitter.language.add, 'lua')
      return ok and added == true
    end)()]]
  )
  if not has_lua then
    MiniTest.skip('lua parser not installed')
  end
  child.lua([[vim.cmd.enew()
    vim.api.nvim_buf_set_lines(0, 0, -1, false,
      { 'local function greet(name)', "  print(name)", 'end' })
    vim.bo.filetype = 'lua'
    vim.api.nvim_win_set_cursor(0, { 2, 4 })]])
  eq(child.lua_get([[require('config.breadcrumbs').scope_names()]]), { 'greet' })
end

T['in a live instance']['no winbar is set — the trail lives in the statusline'] = function()
  child.lua([[vim.cmd.enew() vim.bo.filetype = 'go']])
  eq(child.lua_get([[vim.wo.winbar]]), '')
end

return T
