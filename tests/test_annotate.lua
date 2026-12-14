-- Exercise annotation requests from command invocation to notes in the buffer.
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local child = MiniTest.new_child_neovim()

-- Boots the real config with both model CLIs replaced on PATH. The LSP
-- may or may not attach, and the run must work either way.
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
    vim.env.XDG_CACHE_HOME = base .. '/cache'
    _G.C = require('config.annotate_cache')
    _G.fixtures, _G.bin, _G.repo = base .. '/fixtures', base .. '/bin', base .. '/repo'
    for _, dir in ipairs({ fixtures .. '/notes', bin, repo }) do
      vim.fn.mkdir(dir, 'p')
    end
    local cwd = vim.fn.getcwd()
    vim.fn.system({ 'cp', '-R', cwd .. '/tests/fixtures/annotate/notes/.', fixtures .. '/notes' })
    vim.fn.system({ 'cp', '-R', cwd .. '/tests/fixtures/annotate/py/.', repo })
    vim.fn.system({ 'git', 'init', '-q', repo })
    for _, backend in ipairs({ 'claude', 'codex' }) do
      assert(vim.uv.fs_symlink(cwd .. '/tests/helpers/fake-annotate.py', bin .. '/' .. backend))
    end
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
        return A.jobs[buf] ~= nil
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
    _G.cached = function(key)
      return key ~= nil and vim.fn.filereadable(C.dir() .. '/' .. key .. '.json') == 1
    end
    _G.entries = function()
      return #vim.fn.glob(C.dir() .. '/*.json', false, true)
    end
    _G.reopen = function()
      vim.cmd('bwipeout ' .. buf)
      vim.cmd.edit(repo .. '/service.py')
      _G.buf = vim.api.nvim_get_current_buf()
    end
    _G.summary = function()
      return vim.tbl_map(function(n)
        return { n.line, n.end_line, n.symbol, n.scope, n.stale or false }
      end, R.notes(buf))
    end
    _G.completions = function()
      return #vim.tbl_filter(function(n)
        return n.msg:find('^Annotated') ~= nil
      end, notices)
    end
  ]])
end

T['run'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['run']['an invalid selection leaves the pending request and snapshot intact'] = function()
  child.lua([[
    local cancelled = false
    require('config.annotate.context').gather = function()
      return function() cancelled = true end
    end
    A.run(0, 'file')
    local track = vim.api.nvim_get_namespaces().annotate_track
    local count = vim.api.nvim_buf_line_count(buf)
    for _, opts in ipairs({ {}, { range = { 2, 1 } }, { range = { 1, count + 1 } }, { range = { 1, 2.5 } } }) do
      A.run(0, 'region', opts)
      assert(last().msg == 'Annotate: invalid line range')
      assert(A.busy(0) and not cancelled and marks(track) == count)
    end
    A.clear(0)
    assert(cancelled and not A.busy() and marks(track) == 0)
  ]])
end

T['run']['tracks the matching symbol across edits before releasing only its own marks'] = function()
  child.lua([[
    local ranges = require('config.annotate.ranges')
    local source = ranges.snapshot(buf)
    local symbols = {
      { name = 'other', start_row = 0, sel_row = 0, end_row = 5 },
      { name = 'charge', start_row = 0, sel_row = 0, end_row = 1 },
    }
    R.place(buf, { line = 1, summary = 'note', detail = 'detail' }, { start_row = 0, end_row = 1 })
    vim.api.nvim_buf_set_lines(buf, 0, 0, false, { '# inserted' })
    local range = ranges.symbol(source, symbols, 'charge', 0)
    assert(range.start_row == 1 and range.end_row == 2)
    source.release()
    assert(marks(vim.api.nvim_get_namespaces().annotate_track) == 0 and marks() == 1)
  ]])
end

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
    _G.first = A.jobs[buf]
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
    _G.proc = A.jobs[buf]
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
  eq(child.lua_get([[package.loaded['config.annotate.documents'] == nil]]), true)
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

T['deep']['re-running from another line of the function replaces the active run'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(buf, 5, 6, false, { '    x = 1', '    y = 2', '    return charge(cart)' })
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    _G.first = A.jobs[buf]
    vim.api.nvim_win_set_cursor(0, { 7, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle(20000)'), true)
  eq(child.lua_get('{ first:is_closing(), first:wait(1000).signal }'), { true, 15 })
  eq(child.lua_get('completions()'), 1)
  eq(child.lua_get('summary()'), { { 5, 8, 'place_order', 'deep', false } })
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

T['deep']['a deep request cancels file context gathering before the model starts'] = function()
  child.lua([[
    local context = require('config.annotate_context')
    local gather = context.gather
    context.gather = function(b, scope, row, cb)
      if scope == 'file' then
        _G.late_context = cb
        return function() _G.cancelled = true end
      end
      return gather(b, scope, row, cb)
    end
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('{ A.busy(buf), A.jobs[buf] == nil, #requests() }'), { true, true, 0 })
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
    late_context({ root = repo, file = 'service.py', symbols = {}, entries = {} })
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ cancelled, #requests(), completions(), R.notes(buf)[1].scope }'), { true, 1, 1, 'deep' })
end

for _, backend in ipairs({ 'claude', 'codex' }) do
  T['deep']['a selection inside setup sends only the selected lines to ' .. backend] = function()
    child.lua([[
      vim.fn.writefile({
        'function M.setup()',
        "  vim.api.nvim_create_user_command('Annotate', run)",
        "  vim.api.nvim_create_autocmd('ColorScheme', {",
        '    callback = function()',
        '      render.highlights()',
        '    end,',
        '  })',
        "  vim.api.nvim_create_autocmd('BufUnload', cleanup)",
        'end',
      }, repo .. '/annotate.lua')
      vim.cmd.edit(repo .. '/annotate.lua')
      _G.buf = vim.api.nvim_get_current_buf()
      vim.fn.writefile({
        vim.json.encode({
          line = 3, symbol = 'region', summary = 'Restore annotation colors after a scheme change',
          detail = 'Changing colorschemes resets highlight groups. This callback restores the annotation colors.',
        }),
        vim.json.encode({ line = 1, symbol = 'M.setup', summary = 'Set up all commands', detail = 'Set up everything.' }),
      }, fixtures .. '/notes/region.jsonl')
      vim.env.NVIM_ANNOTATE_NOTES = 'region.jsonl'

      local context = require('config.annotate_context')
      local gather = context.gather
      context.gather = function(b, mode, row, cb)
        if mode == 'deep' then
          cb({
            root = repo, file = 'annotate.lua',
            symbols = { { name = 'M.setup', kind = 12, start_row = 0, sel_row = 0, sel_col = 11, end_row = 8 } },
            entries = { { symbol = 'M.setup', line = 1, incoming = {}, outgoing = {}, references = {} } },
          })
          return
        end
        return gather(b, mode, row, cb)
      end
    ]])
    child.lua(('vim.cmd("AnnotateBackend %s")'):format(backend))
    child.type_keys('3GV4j:Annotate<CR>')
    eq(child.lua_get('wait_idle()'), true)
    local reqs = child.lua_get('requests()')
    eq(#reqs, 1)
    eq(reqs[1].stdin, table.concat({
      '# Selected source: annotate.lua',
      "    3|   vim.api.nvim_create_autocmd('ColorScheme', {",
      '    4|     callback = function()',
      '    5|       render.highlights()',
      '    6|     end,',
      '    7|   })',
    }, '\n'))
    local prompt = backend == 'claude' and reqs[1].argv[2] or reqs[1].argv[#reqs[1].argv]
    eq(prompt:find('selected lines 3-7', 1, true) ~= nil, true)
    eq(prompt:find('M.setup', 1, true), nil)
    eq(child.lua_get([[package.loaded['config.annotate.documents'] == nil]]), true)
    eq(child.lua_get('summary()'), { { 3, 7, 'region', 'deep', false } })
    eq(child.lua_get('R.notes(buf)[1].summary'), 'Restore annotation colors after a scheme change')
  end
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

T['errors']['launch failure releases tracking marks and the isolated Codex directory'] = function()
  child.lua([[
    local system = vim.system
    vim.system = function(argv, opts, callback)
      if argv[1] ~= 'codex' then return system(argv, opts, callback) end
      _G.workdir = opts.cwd
      assert(vim.fn.isdirectory(workdir) == 1)
      error('launch failed', 0)
    end
    vim.cmd('AnnotateBackend codex')
    vim.cmd('1,2Annotate')
    assert(wait_idle())
    assert(last().msg == 'Annotate: launch failed')
    assert(vim.fn.isdirectory(workdir) == 0)
    assert(A.jobs[buf] == nil and entries() == 0)
    assert(marks(vim.api.nvim_get_namespaces().annotate_track) == 0)
  ]])
end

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

T['errors']['a process killed from outside rolls back the notes it streamed'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[A.jobs[buf]:kill(9)]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: claude killed by signal 9', level = child.lua_get('vim.log.levels.ERROR') })
  eq(child.lua_get('#R.notes(buf)'), 0)
  eq(child.lua_get('completions()'), 0)
end

T['errors']['a run that exits cleanly without a result fails'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'truncate'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last()'), { msg = 'Annotate: claude exited without a result', level = child.lua_get('vim.log.levels.ERROR') })
  eq(child.lua_get('#R.notes(buf)'), 0)
  eq(child.lua_get('completions()'), 0)
end

T['cache'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

local THREE = {
  { 0, 1, 'service.py', 'file', false },
  { 1, 2, 'charge', 'file', false },
  { 5, 6, 'place_order', 'file', false },
}

T['cache']['a finished run is written under the content key'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[A.state[buf].key == C.key(buf, A.backend, A.models[A.backend])]]), true)
  eq(child.lua_get('A.state[buf].dirty == nil'), true)
  local entry = child.lua_get('C.read(A.state[buf].key)')
  eq(entry.version, 1)
  eq(entry.file_done, true)
  eq(vim.tbl_map(function(n)
    return { n.line, n.end_line, n.symbol, n.scope }
  end, entry.notes), {
    { 0, 1, 'service.py', 'file' },
    { 1, 2, 'charge', 'file' },
    { 5, 6, 'place_order', 'file' },
  })
end

T['cache']['reopening an unchanged file restores the notes without a request'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[(function()
    vim.cmd('bwipeout ' .. buf)
    vim.fn.delete(fixtures .. '/requests.jsonl')
    vim.cmd.edit(repo .. '/service.py')
    _G.buf = vim.api.nvim_get_current_buf()
    return { summary(), A.busy(), A.state[buf].dirty == nil, vim.fn.filereadable(fixtures .. '/requests.jsonl') }
  end)()]]), { THREE, false, true, 0 })
  child.type_keys('G')
  eq(child.lua_get('R.state[buf].notes[R.state[buf].expanded].symbol'), 'place_order')
end

T['cache']['plain Annotate reuses the cache'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('{ A.busy(), last() }'), {
    false,
    { msg = 'Annotations restored from cache', level = child.lua_get('vim.log.levels.INFO') },
  })
  child.lua('vim.wait(300)')
  eq(#child.lua_get('requests()'), 1)
  eq(child.lua_get('summary()'), THREE)
end

T['cache']['a restore needs no claude on PATH'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[(function()
    vim.env.PATH = ''
    reopen()
    local restored = summary()
    vim.cmd('Annotate')
    return { vim.fn.executable('claude'), restored, summary(), #requests() }
  end)()]]), { 0, THREE, THREE, 1 })
  eq(child.lua_get('last().msg'), 'Annotations restored from cache')
end

T['cache']['bang refreshes and rewrites the entry'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.key = A.state[buf].key
    local entry = C.read(key)
    entry.notes = { entry.notes[1] }
    C.write(key, entry)
    vim.cmd('Annotate!')
  ]])
  eq(child.lua_get('A.busy(buf)'), true)
  eq(child.lua_get('wait_idle()'), true)
  eq(#child.lua_get('requests()'), 2)
  eq(child.lua_get('{ A.state[buf].key == key, #C.read(key).notes, C.read(key).file_done }'), { true, 3, true })
end

T['cache']['a refresh drops omitted file notes and keeps deep notes'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    local old = vim.fn.readfile(fixtures .. '/notes/service.jsonl')
    vim.fn.writefile({ old[2] }, fixtures .. '/notes/overview.jsonl')
    vim.env.NVIM_ANNOTATE_NOTES = 'overview.jsonl'
    vim.cmd('Annotate!')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local expected = { THREE[1], { 5, 6, 'place_order', 'deep', false } }
  eq(child.lua_get('summary()'), expected)
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), expected)
end

T['cache']['a deep-only entry does not stop a file run'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ cached(A.state[buf].key), C.read(A.state[buf].key).file_done }'), { true, false })
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'service.jsonl'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(#child.lua_get('requests()'), 2)
  local entry = child.lua_get('C.read(A.state[buf].key)')
  eq(entry.file_done, true)
  local scopes = {}
  for _, n in ipairs(entry.notes) do
    scopes[n.symbol] = n.scope
  end
  eq(scopes, { ['service.py'] = 'file', charge = 'file', place_order = 'deep' })
end

T['cache']['a later deep run keeps the entry marked as file-annotated'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('C.read(A.state[buf].key).file_done'), true)
  eq(child.lua_get([[(function()
    reopen()
    return vim.tbl_map(function(n)
      return { n.symbol, n.scope }
    end, R.notes(buf))
  end)()]]), { { 'service.py', 'file' }, { 'charge', 'file' }, { 'place_order', 'deep' } })
end

T['cache']['notes survive a save, re-keyed and stale where edited'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.old = A.state[buf].key
    vim.api.nvim_buf_set_lines(buf, 1, 2, false, { '    return sum(cart)' })
  ]])
  child.lua([[vim.cmd('write')]])
  eq(child.lua_get('{ cached(old), cached(A.state[buf].key), A.state[buf].key ~= old }'), { false, true, true })
  eq(child.lua_get('A.state[buf].key == C.key(buf, A.backend, A.models[A.backend])'), true)
  eq(child.lua_get('entries()'), 1)
  eq(child.lua_get('C.read(A.state[buf].key).file_done'), true)
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), {
    { 0, 1, 'service.py', 'file', false },
    { 1, 2, 'charge', 'file', true },
    { 5, 6, 'place_order', 'file', false },
  })
  eq(#child.lua_get('requests()'), 1)
end

T['cache']['saved anchors follow inserted lines'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[vim.api.nvim_buf_set_lines(buf, 2, 2, false, { '# a', '# b' })]])
  child.lua([[vim.cmd('write')]])
  eq(child.lua_get([[(function()
    reopen()
    return vim.tbl_map(function(n)
      return { n.symbol, n.line, n.stale or false }
    end, R.notes(buf))
  end)()]]), { { 'service.py', 0, false }, { 'charge', 1, false }, { 'place_order', 7, false } })
end

T['cache']['a run that ends on unsaved edits is written by the next save'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[vim.api.nvim_buf_set_lines(buf, -1, -1, false, { '# tail' })]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ entries(), A.state[buf].key == nil, A.state[buf].dirty }'), { 0, true, true })
  child.lua([[vim.cmd('write')]])
  eq(child.lua_get('{ entries(), cached(A.state[buf].key) }'), { 1, true })
  eq(#child.lua_get('C.read(A.state[buf].key).notes'), 3)
end

T['cache']['a save while a run is in flight writes nothing'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[vim.cmd('write')]])
  eq(child.lua_get('{ A.busy(buf), entries() }'), { true, 0 })
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('entries()'), 1)
end

T['cache']['an edit before a streamed note arrives makes that note stale on reopen'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.4'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    vim.api.nvim_buf_set_lines(buf, 5, 6, false, { '    return charge(cart) + 1' })
    vim.cmd('write')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[(function()
    reopen()
    return summary()[3]
  end)()]]), { 5, 6, 'place_order', 'file', true })
end

T['cache']['identical source in a second file does not restore the first file notes'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.fn.writefile(vim.fn.readfile(repo .. '/service.py'), repo .. '/copy.py')
    vim.cmd.edit(repo .. '/copy.py')
  ]])
  eq(child.lua_get('#R.notes(vim.api.nvim_get_current_buf())'), 0)
  eq(child.lua_get('summary()'), THREE)
end

T['cache']['clear removes the notes and the entry'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.key = A.state[buf].key
    vim.cmd('Annotate clear')
  ]])
  eq(child.lua_get('{ marks(), cached(key), entries(), A.state[buf] == nil }'), { 0, false, 0, true })
  eq(child.lua_get([[(function()
    reopen()
    return { #R.notes(buf), A.busy() }
  end)()]]), { 0, false })
end

T['cache']['clear cancels runs in flight'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.3'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[
    _G.proc = A.jobs[buf]
    vim.cmd('Annotate clear')
  ]])
  eq(child.lua_get('{ A.busy(), proc:wait(1000).signal }'), { false, 15 })
  child.lua('vim.wait(1000)')
  eq(child.lua_get('{ marks(), entries(), completions() }'), { 0, 0, 0 })
end

T['cache']['a failed run is not cached'] = function()
  for _, mode in ipairs({ 'exit', 'error', 'truncate', 'late' }) do
    child.lua(([[
      vim.env.NVIM_ANNOTATE_FAIL = %q
      vim.cmd('Annotate')
    ]]):format(mode))
    eq(child.lua_get('wait_idle()'), true, mode)
    child.lua([[vim.cmd('write')]])
    eq(child.lua_get('{ entries(), A.state[buf].key == nil, last().level }'), { 0, true, child.lua_get('vim.log.levels.ERROR') }, mode)
  end
end

T['cache']['wiping the buffer keeps the entry'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.key, _G.old = A.state[buf].key, buf
    vim.cmd('bwipeout ' .. buf)
  ]])
  eq(child.lua_get('{ cached(key), A.state[old] == nil, R.state[old] == nil }'), { true, true, true })
end

T['cache']['deleting the buffer mid-run cancels it and keeps the entry'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.key = A.state[buf].key
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get([[vim.wait(5000, function() return A.jobs[buf] ~= nil end, 10)]]), true)
  child.lua([[
    _G.proc = A.jobs[buf]
    vim.v.errmsg = ''
    vim.cmd('bdelete ' .. buf)
  ]])
  eq(child.lua_get('{ A.busy(), proc:wait(1000).signal, A.state[buf] == nil, R.state[buf] == nil }'), { false, 15, true, true })
  child.lua('vim.wait(1500)')
  eq(child.lua_get('{ vim.v.errmsg, cached(key), entries(), completions() }'), { '', true, 1, 1 })
  eq(child.lua_get([[(function()
    vim.cmd.edit(repo .. '/service.py')
    return summary()
  end)()]]), THREE)
end

T['cache']['a file changed outside the editor restores nothing'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.fn.writefile({ 'def charge(cart):', '    return 0' }, repo .. '/service.py')
    vim.cmd('edit!')
  ]])
  eq(child.lua_get('{ #R.notes(buf), marks(), A.busy(), entries() }'), { 0, 0, false, 1 })
  child.lua('vim.wait(300)')
  eq(#child.lua_get('requests()'), 1)
end

T['cache']['reloading unchanged content restores the entry'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[vim.cmd('edit!')]])
  eq(child.lua_get('summary()'), THREE)
end

T['cache']['an entry whose notes are not a list is ignored'] = function()
  child.lua([[
    C.write(C.key(buf, A.backend, A.models[A.backend]), { version = 1, file_done = true, notes = 'x' })
    reopen()
  ]])
  eq(child.lua_get('#R.notes(buf)'), 0)
end

T['cache']['notes past the end of the file or malformed are skipped on restore'] = function()
  child.lua([[
    C.write(C.key(buf, A.backend, A.models[A.backend]), {
      version = 1,
      file_done = true,
      notes = {
        { line = 1, end_line = 2, symbol = 'charge', summary = 's', detail = 'd', scope = 'file' },
        { line = 40, end_line = 41, symbol = 'gone', summary = 's', detail = 'd', scope = 'file' },
        { line = 5, end_line = 6, symbol = 'place_order', summary = 5, detail = 'd', scope = 'file' },
        { line = -1, summary = 'negative', detail = 'd' },
        { line = 1.5, summary = 'fractional', detail = 'd' },
        { line = 2, end_line = 3.5, summary = 'fractional end', detail = 'd' },
        'junk',
      },
    })
    reopen()
  ]])
  eq(child.lua_get('summary()'), { { 1, 2, 'charge', 'file', false } })
end

T['cache']['a deep request replaces a streaming file run and caches only its own notes'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[
    _G.first = A.jobs[buf]
    vim.env.NVIM_ANNOTATE_DELAY = '0'
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ first:wait(1000).signal, completions(), entries(), C.read(A.state[buf].key).file_done }'),
    { 15, 1, 1, false })
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), { { 5, 6, 'place_order', 'deep', false } })
end

T['cache']['a failed refresh leaves the complete entry untouched'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.key = A.state[buf].key
    _G.before = vim.fn.readfile(C.dir() .. '/' .. key .. '.json')
    _G.notices = {}
  ]])
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'late'
    vim.cmd('Annotate!')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('last().msg'), 'Annotate: lost connection')
  eq(child.lua_get('summary()'), THREE)
  child.lua([[vim.cmd('write')]])
  eq(child.lua_get([[{ entries(), vim.deep_equal(vim.fn.readfile(C.dir() .. '/' .. key .. '.json'), before) }]]), { 1, true })
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), THREE)
end

T['cache']['new deep work can update a complete entry after a failed refresh'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'late'
    vim.cmd('Annotate!')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = ''
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), { THREE[1], THREE[2], { 5, 6, 'place_order', 'deep', false } })
end

T['cache']['a failed file run does not block a later deep run or rekey on save'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'late'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ #R.notes(buf), entries() }'), { 0, 0 })
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = ''
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ completions(), entries() }'), { 1, 1 })
  child.lua([[
    vim.api.nvim_buf_set_lines(buf, 5, 6, false, { '    return charge(cart) + 1' })
    vim.cmd('write')
  ]])
  eq(child.lua_get('{ entries(), C.read(A.state[buf].key).file_done }'), { 1, false })
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), { { 5, 6, 'place_order', 'deep', true } })
end

T['cache']['a failed deep run preserves the cached note it replaced on screen'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'late'
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('summary()'), THREE)
  child.lua([[
    vim.api.nvim_buf_set_lines(buf, 5, 6, false, { '    return charge(cart) + 1' })
    vim.wait(100, function() return R.notes(buf)[3].stale end, 5)
    vim.cmd('write')
  ]])
  eq(child.lua_get('{ entries(), C.read(A.state[buf].key).file_done }'), { 1, true })
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), { THREE[1], THREE[2], { 5, 6, 'place_order', 'file', true } })
end

T['cache']['a file request rolls back a superseded deep run and caches the file notes'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_NOTES = 'deep.jsonl'
    vim.env.NVIM_ANNOTATE_DELAY = '1'
    vim.api.nvim_win_set_cursor(0, { 6, 4 })
    vim.cmd('Annotate function')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[
    _G.first = A.jobs[buf]
    vim.env.NVIM_ANNOTATE_NOTES = 'service.jsonl'
    vim.env.NVIM_ANNOTATE_DELAY = '0'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ first:wait(1000).signal, completions(), C.read(A.state[buf].key).file_done }'), { 15, 1, true })
  eq(child.lua_get([[(function()
    reopen()
    return summary()
  end)()]]), THREE)
end

T['cache']['a successful file run clears a failure'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = 'late'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    vim.env.NVIM_ANNOTATE_FAIL = ''
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ A.state[buf].dirty == nil, entries() }'), { true, 1 })
  eq(child.lua_get('C.read(A.state[buf].key).file_done'), true)
end

T['cache']['runs in different buffers finish independently'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.5'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_mark()'), true)
  child.lua([[
    _G.first = A.jobs[buf]
    vim.fn.writefile(vim.fn.readfile(repo .. '/service.py'), repo .. '/copy.py')
    vim.cmd.edit(repo .. '/copy.py')
    _G.copy = vim.api.nvim_get_current_buf()
    vim.env.NVIM_ANNOTATE_DELAY = '0'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle(20000)'), true)
  eq(child.lua_get('{ first:wait(1000).signal, completions(), entries(), A.state[buf].key ~= A.state[copy].key }'),
    { 0, 2, 2, true })
end

T['command'] = MiniTest.new_set({ hooks = { pre_case = boot, post_once = child.stop } })

T['command']['standalone setup owns its hooks and restores notes without a backend'] = function()
  child.restart({ '-u', 'NONE', '-n' })
  child.lua([[
    vim.opt.runtimepath:prepend('.')
    vim.env.XDG_CACHE_HOME = vim.fn.tempname()
    vim.env.PATH = vim.fn.tempname()
    vim.g.annotate_backend = 'codex'
    vim.g.annotate_models = { codex = 'local-test' }
    local annotate = require('config.annotate')
    annotate.setup()
    annotate.setup()
    assert(#vim.api.nvim_get_autocmds({ group = 'config.annotate' }) == 7)
    local cache = require('config.annotate.cache')
    local render = require('config.annotate.render')
    vim.cmd.edit('tests/test_annotate.lua')
    local key = cache.key(0, 'codex', 'local-test')
    assert(cache.write(key, { version = 1, file_done = true,
      notes = { { line = 1, summary = 'cached', detail = 'detail' } } }))
    vim.cmd('edit!')
    assert(render.notes(0)[1].summary == 'cached')
    vim.cmd('Annotate')
    assert(render.notes(0)[1].summary == 'cached')
    vim.cmd('Annotate clear')
    assert(#render.notes(0) == 0 and not cache.read(key))
    for _, module in ipairs({ 'context', 'documents', 'process' }) do
      assert(not package.loaded['config.annotate.' .. module], module)
    end
    for name in pairs(package.loaded) do
      if name:match('^config%.') then
        assert(name == 'config.annotate' or name:match('^config%.annotate%.'), name)
      end
    end
  ]])
end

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

T['command']['switches the backend and restores each backend cache independently'] = function()
  child.lua([[vim.cmd('Annotate')]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[
    _G.claude_key = A.state[buf].key
    vim.cmd('AnnotateBackend codex')
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  local request = child.lua_get('requests()[2]')
  eq(request.backend, 'codex')
  eq(request.argv[#request.argv - 1], 'gpt-6-luna')
  eq(request.argv[#request.argv]:find('Prompt version', 1, true) ~= nil, true)
  eq(request.stdin:find('# Source: service.py', 1, true) ~= nil, true)
  eq(child.lua_get('vim.fn.isdirectory(' .. vim.inspect(request.cwd) .. ')'), 0)
  eq(child.lua_get('summary()'), THREE)
  eq(child.lua_get('last().msg:match("skipped %d+ malformed$")'), 'skipped 1 malformed')
  eq(child.lua_get('{ A.state[buf].backend, A.state[buf].key ~= claude_key, entries() }'), { 'codex', true, 2 })
  child.lua([[
    _G.codex_key = A.state[buf].key
    vim.cmd('AnnotateBackend claude')
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('{ #requests(), A.state[buf].key == claude_key, summary() }'), { 2, true, THREE })
  child.lua([[
    vim.cmd('AnnotateBackend codex')
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('{ #requests(), A.state[buf].key == codex_key, summary() }'), { 2, true, THREE })
end

T['command']['a backend switch leaves an active run on its original backend'] = function()
  child.lua([[
    vim.env.NVIM_ANNOTATE_DELAY = '0.2'
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_spawn()'), true)
  child.lua([[vim.cmd('AnnotateBackend codex')]])
  eq(child.lua_get('wait_idle()'), true)
  eq(child.lua_get('{ A.backend, A.state[buf].backend, requests()[1].backend, summary() }'),
    { 'codex', 'claude', 'claude', THREE })
end

T['command']['a saved backend survives startup while a plain switch stays in the session'] = function()
  local state = vim.fn.tempname()
  child.lua([[
    vim.env.XDG_STATE_HOME = ...
    vim.cmd('AnnotateBackend codex')
    vim.cmd('AnnotateBackend!')
  ]], { state })
  eq(child.lua_get('last().msg'), 'Saved annotation backend: codex (gpt-6-luna)')
  eq(child.lua_get('A.backend'), 'codex')
  child.lua([[
    vim.cmd('AnnotateBackend! unknown')
    vim.cmd('AnnotateBackend claude')
  ]])
  eq(child.lua_get('A.backend'), 'claude')
  eq(vim.fn.readfile(state .. '/nvim/annotate-backend'), { 'codex' })
  local startup = ('lua vim.env.XDG_STATE_HOME = %q'):format(state)
  child.restart({ '--cmd', startup, '-u', 'init.lua' })
  eq(child.lua_get([[require('config.annotate').backend]]), 'codex')
  child.restart({ '--cmd', startup .. "; vim.g.annotate_backend = 'claude'", '-u', 'init.lua' })
  eq(child.lua_get([[require('config.annotate').backend]]), 'claude')
end

T['command']['a failed or empty Codex refresh preserves the displayed notes and cache'] = function()
  child.lua([[
    vim.cmd('AnnotateBackend codex')
    vim.cmd('Annotate')
  ]])
  eq(child.lua_get('wait_idle()'), true)
  child.lua([[_G.key = A.state[buf].key; _G.entry = C.read(key)]])
  for mode, notice in pairs({
    error = 'injected failure',
    empty = 'codex returned no valid annotations',
    truncate = 'codex exited without a result',
  }) do
    child.lua(('vim.env.NVIM_ANNOTATE_FAIL = %q; vim.cmd("Annotate!")'):format(mode))
    eq(child.lua_get('wait_idle()'), true)
    eq(child.lua_get('{ last().msg, summary(), vim.deep_equal(C.read(key), entry) }'),
      { 'Annotate: ' .. notice, THREE, true })
  end
end

T['command']['config: the command and its autocmds'] = function()
  eq(child.lua_get([[(function()
    local cmd = vim.api.nvim_get_commands({}).Annotate
    return { cmd.nargs, cmd.bang, cmd.range }
  end)()]]), { '?', true, '.' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate ', 'cmdline')]]), { 'function', 'clear' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate cl', 'cmdline')]]), { 'clear' })
  eq(child.lua_get([[vim.fn.getcompletion('Annotate f', 'cmdline')]]), { 'function' })
  eq(child.lua_get([[vim.fn.getcompletion('AnnotateBackend ', 'cmdline')]]), { 'claude', 'codex' })
  eq(child.lua_get([[vim.fn.getcompletion('AnnotateBackend co', 'cmdline')]]), { 'codex' })
  child.lua([[vim.cmd('AnnotateBackend')]])
  eq(child.lua_get('last().msg'), 'Annotation backend: claude (sonnet)')
  child.lua([[vim.cmd('AnnotateBackend unknown')]])
  eq(child.lua_get('last().msg'), 'Annotate: unknown backend unknown')
  local events = child.lua_get([[(function()
    local out = {}
    for _, au in ipairs(vim.api.nvim_get_autocmds({ group = 'config.annotate' })) do
      out[au.event] = true
    end
    return out
  end)()]])
  eq(events, { CursorMoved = true, WinScrolled = true, ColorScheme = true, BufUnload = true, BufWipeout = true, BufReadPost = true, BufWritePost = true })
  eq(child.lua_get('{ A.models.claude, A.backend }'), { 'sonnet', 'claude' })
  eq(child.lua_get([[require('config.annotate_stream').backends[A.backend] ~= nil]]), true)
end

return T
