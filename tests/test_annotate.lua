local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local child = MiniTest.new_child_neovim()

-- Runs inside a child with the real config. Only claude is replaced, by
-- tests/helpers/fake-claude.py symlinked onto PATH; the LSP may or may not
-- attach, and the run must work either way.
local function boot()
  child.restart({ '-u', 'init.lua' })
  child.lua([[
    _G.A = require('config.annotate')
    _G.R = require('config.annotate_render')
    _G.notices = {}
    vim.notify = function(msg, level)
      table.insert(_G.notices, { msg = msg, level = level or vim.log.levels.INFO })
    end

    local base = vim.fn.tempname()
    _G.fixtures, _G.bin, _G.repo = base .. '/fixtures', base .. '/bin', base .. '/repo'
    for _, dir in ipairs({ fixtures .. '/notes', bin, repo }) do
      vim.fn.mkdir(dir, 'p')
    end
    local cwd = vim.fn.getcwd()
    vim.fn.system({ 'cp', '-R', cwd .. '/tests/fixtures/annotate/notes/.', fixtures .. '/notes' })
    vim.fn.system({ 'cp', '-R', cwd .. '/tests/fixtures/annotate/py/.', repo })
    vim.fn.system({ 'git', 'init', '-q', repo })
    assert(vim.uv.fs_symlink(cwd .. '/tests/helpers/fake-claude.py', bin .. '/claude'))
    vim.env.PATH = bin .. ':' .. vim.env.PATH
    vim.env.NVIM_ANNOTATE_FIXTURES = fixtures
    vim.env.NVIM_ANNOTATE_NOTES = 'service.jsonl'

    vim.cmd.edit(repo .. '/service.py')
    _G.buf = vim.api.nvim_get_current_buf()

    _G.requests = function()
      local path = fixtures .. '/requests.jsonl'
      if vim.fn.filereadable(path) == 0 then
        return {}
      end
      return vim.tbl_map(vim.json.decode, vim.fn.readfile(path))
    end
    _G.wait_idle = function(ms)
      return vim.wait(ms or 10000, function()
        return not A.busy()
      end, 10)
    end
    _G.wait_spawn = function()
      return vim.wait(5000, function()
        return A.jobs[buf] ~= nil and A.jobs[buf].file ~= nil
      end, 10)
    end
    _G.marks = function(ns)
      return #vim.api.nvim_buf_get_extmarks(buf, ns or R.ns, 0, -1, {})
    end
    _G.wait_mark = function()
      return vim.wait(5000, function()
        return marks() > 0
      end, 10)
    end
    _G.last = function()
      return notices[#notices]
    end
    _G.completions = function()
      return #vim.tbl_filter(function(n)
        return n.msg:find('^Annotated') ~= nil
      end, notices)
    end
  ]])
end

T['run'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['run']['streams notes in while the process runs'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('notices[1]'), { msg = 'Annotating service.py…', level = child.lua_get('vim.log.levels.INFO') })
  eq(child.lua_get('wait_spawn()'), true)
  eq(child.lua_get([[(function()
    local seen = vim.wait(2000, function()
      return marks() > 0
    end, 10)
    return { seen, A.busy(), A.busy(buf) }
  end)()]]), { true, true, true })
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[vim.tbl_map(function(n)
    return { n.line, n.end_line, n.symbol, n.scope }
  end, R.notes(buf))]]), {
    { 0, 1, 'service.py', 'file' },
    { 1, 2, 'charge', 'file' },
    { 5, 6, 'place_order', 'file' },
  })
  local notice = child.lua_get('last()')
  eq(notice.level, child.lua_get('vim.log.levels.INFO'))
  eq(notice.msg:match('^Annotated 2 symbols in %d+s, skipped 1 malformed$') ~= nil, true, notice.msg)
  eq(child.lua_get([[marks(vim.api.nvim_get_namespaces().annotate_track)]]), 0)
  eq(child.lua_get('{ A.busy(), A.busy(buf), A.jobs[buf] == nil }'), { false, false, true })
end

T['run']['sends the gathered context and the numbered source'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  local reqs = child.lua_get('requests()')
  eq(#reqs, 1)
  for _, needle in ipairs({ '# Context', '# Source: service.py', '    1| def charge(cart):' }) do
    eq(reqs[1].stdin:find(needle, 1, true) ~= nil, true, needle)
  end
  eq(reqs[1].argv[3], '--model')
  eq(reqs[1].argv[4], 'sonnet')
  eq(reqs[1].argv[2], child.lua_get([[require('config.annotate_context').prompt('file')]]))
end

T['run']['keeps notes on their symbols when lines are inserted mid-stream'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[vim.api.nvim_buf_set_lines(buf, 0, 0, false, { '# a', '# b', '# c', '# d', '# e' })]])
  eq(child.lua_get('wait_idle()'), true)
  local got = child.lua_get([[(function()
    local out = {}
    for _, n in ipairs(R.notes(buf)) do
      out[n.symbol] = n.line
    end
    return { out, vim.fn.search('^def place_order', 'nw'), vim.fn.search('^def charge', 'nw') }
  end)()]])
  eq(got[2], 10)
  eq(got[1].place_order, got[2])
  eq(got[1].charge, got[3])
end

T['run']['a re-run kills the previous process and completes once'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    _G.first = A.jobs[buf].file
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle(20000)'), true)
  eq(child.lua_get('{ first:is_closing(), first:wait(1000).signal }'), { true, 15 })
  eq(child.lua_get('completions()'), 1)
  eq(child.lua_get('#R.notes(buf)'), 3)
end

T['run']['wiping the buffer mid-run cancels it without errors'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[
    _G.proc = A.jobs[buf].file
    vim.v.errmsg = ''
    vim.cmd('bwipeout! ' .. buf)
  ]])
  eq(child.lua_get('vim.wait(1000, function() return not A.busy() end, 10)'), true)
  child.lua('vim.wait(1500)')
  eq(child.lua_get('{ vim.v.errmsg, proc:wait(1000).signal, R.state[buf], completions() }'), { '', 15, vim.NIL, 0 })
end

T['run']['without an LSP, note ranges come from treesitter'] = function()
  child.lua([[
    for _, client in ipairs(vim.lsp.get_clients()) do
      client:stop(true)
    end
    assert(vim.wait(5000, function()
      return #vim.lsp.get_clients() == 0
    end, 10))
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local reqs = child.lua_get('requests()')
  eq(reqs[1].stdin:find('(no LSP context available)', 1, true) ~= nil, true)
  eq(child.lua_get([[vim.tbl_map(function(n)
    return { n.symbol, n.line, n.end_line }
  end, R.notes(buf))]]), { { 'service.py', 0, 1 }, { 'charge', 1, 2 }, { 'place_order', 5, 6 } })
end

T['run']['moving into a symbol expands its note'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.type_keys('G')
  eq(child.lua_get('R.state[buf].notes[R.state[buf].expanded].symbol'), 'place_order')
  child.type_keys('gg', 'j')
  eq(child.lua_get('R.state[buf].notes[R.state[buf].expanded].symbol'), 'charge')
end

T['deep'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['deep']['function scope sends one deep request for the function under the cursor'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local reqs = child.lua_get('requests()')
  eq(#reqs, 1)
  eq(reqs[1].argv[2]:find('exactly one', 1, true) ~= nil, true)
  eq(reqs[1].argv[2]:find('`place_order` (lines 5-6)', 1, true) ~= nil, true, reqs[1].argv[2])
  eq(child.lua_get([[vim.tbl_map(function(n)
    return { n.symbol, n.line, n.scope, n.detail:find('POST /orders', 1, true) ~= nil }
  end, R.notes(buf))]]), { { 'place_order', 5, 'deep', true } })
  eq(child.lua_get([[A.jobs[buf] == nil and A.busy() == false]]), true)
  eq(child.lua_get('completions()'), 1)
end

T['deep']['re-running from another line of the function replaces it and spares a file run'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(buf, 5, 6, false, { '    x = 1', '    y = 2', '    return charge(cart)' })
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get([[vim.wait(5000, function() return A.jobs[buf]['function:4'] ~= nil end, 10)]]), true)
  child.lua([[
    _G.first, _G.file = A.jobs[buf]['function:4'], A.jobs[buf].file
    vim.api.nvim_win_set_cursor(0, { 7, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle(20000)'), true)
  eq(child.lua_get('{ first:is_closing(), first:wait(1000).signal, file:wait(1000).signal }'), { true, 15, 0 })
  eq(child.lua_get('completions()'), 2)
  eq(child.lua_get([[(function()
    local out = {}
    for _, n in ipairs(R.notes(buf)) do
      out[n.symbol] = n.scope
    end
    return out
  end)()]]), { ['service.py'] = 'file', charge = 'file', place_order = 'deep' })
end

T['deep']['without LSP symbols the treesitter ancestor is the function'] = function()
  child.lua([[
    require('config.annotate_context').enclosing = function() return nil end
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local reqs = child.lua_get('requests()')
  eq(#reqs, 1)
  eq(reqs[1].argv[2]:find('`place_order` (lines 5-6)', 1, true) ~= nil, true, reqs[1].argv[2])
  eq(child.lua_get([[vim.tbl_map(function(n)
    return { n.symbol, n.line, n.scope }
  end, R.notes(buf))]]), { { 'place_order', 5, 'deep' } })
end

T['deep']['without LSP symbols a top-level call is not a function'] = function()
  for _, case in ipairs({
    { 'top.py', "print('x')" },
    { 'top.lua', "print('x')" },
  }) do
    child.lua(([[
      require('config.annotate_context').enclosing = function() return nil end
      _G.notices = {}
      vim.fn.writefile({ %q }, repo .. '/' .. %q)
      vim.cmd.edit(repo .. '/' .. %q)
      vim.api.nvim_win_set_cursor(0, { 1, 2 })
      vim.cmd('Annotate function')
    ]]):format(case[2], case[1], case[1]))
    eq(child.lua_get('wait_idle()'), true)
    eq(child.lua_get('last()'), { msg = 'Annotate: no function under cursor', level = child.lua_get('vim.log.levels.ERROR') }, case[1])
  end
  child.lua('vim.wait(300)')
  eq(child.lua_get('requests()'), {})
end

T['deep']['the deep note wins over a later file run'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'service.jsonl'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[(function()
    local out = {}
    for _, n in ipairs(R.notes(buf)) do
      out[n.symbol] = { n.scope, n.detail:find('POST /orders', 1, true) ~= nil }
    end
    return out
  end)()]]), { ['service.py'] = { 'file', false }, charge = { 'file', false }, place_order = { 'deep', true } })
end

T['deep']['a deep request does not interrupt a file run'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0'
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle(20000)'), true)
  eq(#child.lua_get('requests()'), 2)
  eq(child.lua_get('completions()'), 2)
  eq(child.lua_get([[(function()
    local out = {}
    for _, n in ipairs(R.notes(buf)) do
      out[n.symbol] = n.scope
    end
    return out
  end)()]]), { ['service.py'] = 'file', charge = 'file', place_order = 'deep' })
end

T['deep']['a selection becomes a region note anchored on its first line'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.cmd('3,5Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local reqs = child.lua_get('requests()')
  eq(#reqs, 1)
  eq(reqs[1].argv[2]:find('(lines 3-5)', 1, true) ~= nil, true, reqs[1].argv[2])
  eq(child.lua_get([[(function()
    local out = {}
    for id, n in pairs(R.state[buf].notes) do
      local pos = vim.api.nvim_buf_get_extmark_by_id(buf, R.ns, id, { details = true })
      table.insert(out, { pos[1], pos[3].end_row, n.scope, n.line })
    end
    return out
  end)()]]), { { 2, 4, 'deep', 3 } })
end

T['deep']['no function under the cursor refuses without spawning'] = function()
  child.lua([[
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: no function under cursor', level = child.lua_get('vim.log.levels.ERROR') })
  child.lua('vim.wait(300)')
  eq(child.lua_get('requests()'), {})
  eq(child.lua_get('{ A.busy(), A.jobs[buf] == nil, marks(vim.api.nvim_get_namespaces().annotate_track) }'), { false, true, 0 })
end

T['refuse'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['refuse']['buffers without a file'] = function()
  for _, setup in ipairs({ 'enew | setlocal buftype=nofile', 'enew', 'help help' }) do
    child.lua(([[
      _G.notices = {}
      vim.cmd(%q)
      vim.cmd('Annotate')
    ]]):format(setup))
    eq(child.lua_get('notices'), { { msg = 'Annotate: buffer has no file', level = child.lua_get('vim.log.levels.ERROR') } })
    eq(child.lua_get('A.busy()'), false)
  end
  child.lua('vim.wait(300)')
  eq(child.lua_get('requests()'), {})
end

T['refuse']['claude missing from PATH'] = function()
  child.lua([[
    vim.env.PATH = vim.fn.tempname()
    vim.fn.mkdir(vim.env.PATH, 'p')
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('notices'), {
    { msg = 'Annotate: claude not found on PATH', level = child.lua_get('vim.log.levels.ERROR') },
  })
  eq(child.lua_get('A.busy()'), false)
end

T['errors'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['errors']['an error result is reported'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'error'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: injected failure', level = child.lua_get('vim.log.levels.ERROR') })
  eq(child.lua_get('completions()'), 0)
end

T['errors']['a failed exit reports the last stderr line'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'exit'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: boom', level = child.lua_get('vim.log.levels.ERROR') })
  eq(child.lua_get('completions()'), 0)
end

T['errors']['a process killed from outside fails, keeping the notes it streamed'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[A.jobs[buf].file:kill(9)]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: claude killed by signal 9', level = child.lua_get('vim.log.levels.ERROR') })
  eq(child.lua_get('#R.notes(buf) > 0'), true)
  eq(child.lua_get('completions()'), 0)
end

T['command'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['command']['dispatches scopes from the arguments and the range'] = function()
  child.lua([[
    _G.calls = {}
    A.run = function(bufnr, scope, opts)
      table.insert(calls, { bufnr, scope, opts })
    end
    A.clear = function(bufnr)
      table.insert(calls, { bufnr, 'clear' })
    end
    vim.cmd('Annotate')
    vim.cmd('Annotate!')
    vim.cmd('Annotate function')
    vim.cmd('2,3Annotate')
    vim.cmd('Annotate clear')
    vim.cmd('Annotate nonsense')
  ]])
  local buf = child.lua_get('buf')
  eq(child.lua_get('calls'), {
    { buf, 'file', { force = false } },
    { buf, 'file', { force = true } },
    { buf, 'function', { force = false } },
    { buf, 'region', { force = false, range = { 2, 3 } } },
    { buf, 'clear' },
  })
  eq(child.lua_get('last()'), { msg = 'Annotate: unknown argument nonsense', level = child.lua_get('vim.log.levels.ERROR') })
end

T['command']['config: the command and its autocmds'] = function()
  eq(child.lua_get([[(function()
    local cmd = vim.api.nvim_get_commands({}).Annotate
    return { cmd.nargs, cmd.bang, cmd.range }
  end)()]]), { '?', true, '.' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate ', 'cmdline')]]), { 'function', 'clear' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate cl', 'cmdline')]]), { 'clear' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate f', 'cmdline')]]), { 'function' })
  local events = child.lua_get([[(function()
    local out = {}
    for _, au in ipairs(vim.api.nvim_get_autocmds({ group = 'config.annotate' })) do
      out[au.event] = true
    end
    return out
  end)()]])
  eq(events, { CursorMoved = true, WinScrolled = true, BufWipeout = true })
  eq(child.lua_get('{ A.model, A.backend }'), { 'sonnet', 'claude' })
  eq(child.lua_get([[require('config.annotate_stream').backends[A.backend] ~= nil]]), true)
end

return T
