-- Exercise Go navigation, format-on-save and cleanup across buffer changes.
local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality
local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      -- The real server is exercised in test_lsp.lua.
      child.lua([[vim.lsp.enable('gopls', false)]])
    end,
    post_once = child.stop,
  },
})

T['source and test names differ only by a final _test suffix'] = function()
  local alternate = require('config.languages.go').alternate_path
  eq(alternate('/a_test/one.go'), '/a_test/one_test.go')
  eq(alternate('/a_test/one_test.go'), '/a_test/one.go')
  eq(alternate('one_test_linux.go'), 'one_test_linux_test.go')
  eq(alternate('one.go.bak'), nil)
  eq(alternate(''), nil)
end

T['Space t and GoAlternate switch between existing files without losing edits'] = function()
  child.lua([[
    local dir = vim.fn.tempname() .. ' go #1'
    vim.fn.mkdir(dir, 'p')
    for _, file in ipairs({ 'main.go', 'main_test.go' }) do
      vim.fn.writefile({ 'package main' }, dir .. '/' .. file)
    end
    vim.cmd.edit(vim.fn.fnameescape(dir .. '/main.go'))
    vim.api.nvim_buf_set_lines(0, -1, -1, false, { '// unsaved' })
    local map = vim.fn.maparg('<LocalLeader>t', 'n', false, true)
    assert(map.buffer == 1 and map.desc)
  ]])
  child.type_keys(' ', 't')
  eq(child.lua_get([[vim.fn.expand('%:t')]]), 'main_test.go')
  child.cmd('GoAlternate')
  eq(child.lua_get([[vim.fn.expand('%:t')]]), 'main.go')
  eq(child.lua_get([[vim.api.nvim_buf_get_lines(0, 1, 2, false)]]), { '// unsaved' })
  eq(child.bo.modified, true)
end

T['a missing counterpart or unnamed buffer never opens an empty file'] = function()
  child.lua([[
    local warnings = {}
    vim.notify = function(msg, level)
      assert(level == vim.log.levels.WARN)
      table.insert(warnings, msg)
    end
    local buf = vim.api.nvim_get_current_buf()
    vim.bo.filetype = 'go'
    vim.cmd.GoAlternate()
    assert(vim.api.nvim_get_current_buf() == buf and #warnings == 1)
    local name = vim.fn.tempname()
    vim.api.nvim_buf_set_name(buf, name .. '.go')
    vim.cmd.GoAlternate()
    assert(vim.api.nvim_get_current_buf() == buf and #warnings == 2)
    assert(warnings[2]:find('_test.go', 1, true))
    assert(vim.fn.bufnr(name .. '_test.go') == -1)
  ]])
end

T['filetype changes undo the Go features alongside native settings'] = function()
  child.lua([[
    local api = vim.api
    local buf = api.nvim_get_current_buf()
    local group = 'config.go.format.' .. buf
    assert(#api.nvim_get_runtime_file('ftplugin/go.lua', true) == 1)
    vim.bo.filetype = 'go'
    vim.bo.filetype = 'go'
    assert(not vim.bo.expandtab and vim.bo.tabstop == 4 and vim.fn.shiftwidth() == 4)
    assert(#api.nvim_get_autocmds({ group = group, event = 'BufWritePre' }) == 1)
    assert(vim.bo.commentstring == '// %s')
    vim.cmd.GoFormatOnSaveToggle()
    vim.bo.filetype = 'go'
    assert(vim.fn.exists('#' .. group) == 0)
    vim.bo.filetype = 'text'
    assert(vim.bo.commentstring ~= '// %s')
    assert(vim.fn.exists(':GoAlternate') == 0 and vim.fn.exists(':GoFormatOnSaveToggle') == 0)
    assert(vim.fn.maparg('<LocalLeader>t', 'n') == '')
    assert(not api.nvim_get_commands({}).GoAlternate)
  ]])
end

T['changing filetype leaves replacement Go mappings and commands alone'] = function()
  child.bo.filetype = 'go'
  child.cmd('nnoremap <buffer> <LocalLeader>t <Cmd>echo 2<CR>')
  child.cmd('command! -buffer GoAlternate let b:replaced = v:true')
  child.bo.filetype = 'text'
  eq(child.fn.maparg('<LocalLeader>t', 'n'), '<Cmd>echo 2<CR>')
  child.cmd('GoAlternate')
  eq(child.b.replaced, true)
  eq(child.fn.exists(':GoFormatOnSaveToggle'), 0)
end

T['a missing local mapping or command does not interrupt filetype cleanup'] = function()
  child.bo.filetype = 'go'
  child.cmd('nunmap <buffer> <LocalLeader>t')
  child.cmd('delcommand -buffer GoFormatOnSaveToggle')
  child.v.errmsg = ''
  child.bo.filetype = 'text'
  eq(child.v.errmsg, '')
  eq(child.fn.exists(':GoAlternate'), 0)
  eq(child.fn.maparg('<LocalLeader>t', 'n'), '')
end

T['unloading and reopening a Go buffer preserves its opt-out and restores one save hook on request'] = function()
  local file = vim.fn.tempname() .. '.go'
  vim.fn.writefile({ 'package main' }, file)
  child.cmd('edit ' .. vim.fn.fnameescape(file))
  local buf = child.api.nvim_get_current_buf()
  local group = 'config.go.format.' .. buf
  child.cmd('GoFormatOnSaveToggle')
  child.cmd('enew')
  child.cmd('bunload ' .. buf)
  eq(child.api.nvim_buf_is_loaded(buf), false)
  eq(child.fn.exists('#' .. group), 0)
  child.cmd('buffer ' .. buf)
  eq(child.fn.exists(':GoAlternate'), 2)
  eq(child.fn.exists('#' .. group), 0)
  child.cmd('GoFormatOnSaveToggle')
  eq(#child.api.nvim_get_autocmds({ group = group, event = 'BufWritePre' }), 1)
end

T['save runs imports before formatting and the toggle affects only its own buffer'] = function()
  child.lua([[
    local api = vim.api
    local first = api.nvim_get_current_buf()
    vim.bo.filetype = 'go'
    local other = api.nvim_create_buf(true, false)
    api.nvim_set_current_buf(other)
    vim.bo.filetype = 'go'
    local calls = {}
    local client = { offset_encoding = 'utf-8' }
    function client:request_sync(method, params, timeout, buf)
      assert(buf == other and method == 'textDocument/codeAction' and timeout == 2000)
      assert(vim.deep_equal(params.context, { only = { 'source.organizeImports' }, diagnostics = {} }))
      table.insert(calls, 'imports')
      return { result = { { edit = { changes = {} } } } }
    end
    vim.lsp.util.make_range_params = function() return {} end
    vim.lsp.util.apply_workspace_edit = function(edit, encoding)
      assert(edit.changes and encoding == 'utf-8')
      table.insert(calls, 'edit')
    end
    local get_clients = vim.lsp.get_clients
    vim.lsp.get_clients = function(opts)
      assert(opts.bufnr == other and (opts.name == 'gopls' or opts.method == 'textDocument/formatting'))
      return { client }
    end
    vim.lsp.buf.format = function(opts)
      assert(opts.bufnr == other and opts.timeout_ms == 2000)
      table.insert(calls, 'format')
    end
    local function save()
      api.nvim_exec_autocmds('BufWritePre', { buf = other })
    end
    save()
    vim.cmd.GoFormatOnSaveToggle()
    save()
    assert(vim.deep_equal(calls, { 'imports', 'edit', 'format' }))
    assert(vim.fn.exists('#config.go.format.' .. first) == 1)
    vim.cmd.GoFormatOnSaveToggle()
    save()
    vim.lsp.get_clients = get_clients
    assert(#calls == 6)
    api.nvim_buf_delete(first, { force = true })
    assert(vim.fn.exists('#config.go.format.' .. first) == 0)
    assert(vim.fn.exists('#config.go.format.' .. other) == 1)
    assert(vim.fn.exists(':GoAlternate') == 2)
  ]])
end

return T
