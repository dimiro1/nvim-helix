-- Verify which symbols and call sites reach the annotation prompt.
local eq = MiniTest.expect.equality
local ctx_mod = require('config.annotate.context')

local T = MiniTest.new_set()

T['the original context import and persisted cache use the current prompt version'] = function()
  eq(require('config.annotate_context') == ctx_mod, true)
  local cache = require('config.annotate.cache')
  local prefix = ('Prompt version %d.\n\n'):format(cache.PROMPT_VERSION)
  for _, mode in ipairs({ 'file', 'deep', 'region' }) do
    local prompt = ctx_mod.prompt(mode, { symbol = 'f', line = 1, end_line = 2 })
    eq(prompt:sub(1, #prefix), prefix)
  end
end

local function fixture()
  return {
    root = '/r',
    file = 'service.py',
    symbols = {},
    entries = {
      {
        symbol = 'place_order',
        line = 12,
        incoming = {
          {
            { name = 'create', file = 'app.py', line = 6 },
            {
              name = 'route',
              file = 'app.py',
              line = 4,
              text = { '@app.post("/orders")', 'def create(cart):' },
            },
          },
        },
        outgoing = { { name = 'charge', file = 'service.py', line = 4 } },
        references = {},
      },
    },
  }
end

T['render'] = MiniTest.new_set()

T['render']['shows the caller chain, root snippet and callees'] = function()
  local out = ctx_mod.render(fixture())
  eq(out:find('## place_order (line 12)', 1, true) ~= nil, true)
  eq(out:find('called by: create (app.py:6)', 1, true) ~= nil, true)
  eq(out:find('route (app.py:4)', 1, true) ~= nil, true)
  eq(out:find('  app.py:4 | @app.post("/orders")', 1, true) ~= nil, true)
  eq(out:find('  app.py:5 | def create(cart):', 1, true) ~= nil, true)
  eq(out:find('calls: charge (service.py:4)', 1, true) ~= nil, true)
end

T['render']['numbers snippets from text_line while labelling the root at its own line'] = function()
  local c = fixture()
  c.entries[1].incoming[1][2] = {
    name = 'create',
    file = 'app.py',
    line = 6,
    text_line = 3,
    text = { 'from x import y', '', '@app.post("/orders")', 'def create(cart):', '    return place_order(cart)' },
  }
  local out = ctx_mod.render(c)
  eq(out:find('create (app.py:6)', 1, true) ~= nil, true)
  eq(out:find('  app.py:3 | from x import y', 1, true) ~= nil, true)
  eq(out:find('  app.py:5 | @app.post("/orders")', 1, true) ~= nil, true)
  eq(out:find('  app.py:6 | def create(cart):', 1, true) ~= nil, true)
end

T['render']['omits empty sections'] = function()
  local out = ctx_mod.render(fixture())
  eq(out:find('referenced at', 1, true), nil)
end

T['render']['lists references with snippets'] = function()
  local c = fixture()
  c.entries[1].references = { { name = 'x', file = 'b.py', line = 9, text = { 'place_order(c)' } } }
  local out = ctx_mod.render(c)
  eq(out:find('referenced at: b.py:9', 1, true) ~= nil, true)
  eq(out:find('  b.py:9 | place_order(c)', 1, true) ~= nil, true)
end

T['render']['labels root references with the root name, apart from the entry references'] = function()
  local c = fixture()
  c.entries[1].incoming[1][2].references = {
    { name = 'route', file = 'server.py', line = 9, text = { 'router.add(route)' } },
  }
  local out = ctx_mod.render(c)
  eq(out:find('route referenced at: server.py:9', 1, true) ~= nil, true)
  eq(out:find('  server.py:9 | router.add(route)', 1, true) ~= nil, true)
  eq(out:find('\nreferenced at:', 1, true), nil)
end

T['render']['separates entries with a blank line'] = function()
  local c = fixture()
  c.entries[2] = { symbol = 'other', line = 30, incoming = {}, outgoing = {}, references = {} }
  local out = ctx_mod.render(c)
  eq(out:find('\n\n## other (line 30)', 1, true) ~= nil, true)
end

T['render']['handles an empty context'] = function()
  eq(ctx_mod.render({ root = '/r', file = 'x.py', symbols = {}, entries = {} }), '(no LSP context available)')
end

T['numbered'] = function()
  eq(ctx_mod.numbered({ 'a', 'b' }), '    1| a\n    2| b')
end

T['input'] = function()
  local c = { root = '/r', file = 'x.py', symbols = {}, entries = {} }
  eq(ctx_mod.input(c, { 'a' }), '# Context\n(no LSP context available)\n\n# Source: x.py\n    1| a')
end

T['range input keeps the original line numbers and omits enclosing context'] = function()
  eq(ctx_mod.input(fixture(), { 'before', 'selected', 'after' }, { start_row = 1, end_row = 1 }),
    '# Selected source: service.py\n    2| selected')
end

T['prompt'] = MiniTest.new_set()

T['prompt']['file mode states the output contract'] = function()
  local p = ctx_mod.prompt('file')
  for _, s in ipairs({ '"line"', '"symbol"', '"summary"', '"detail"', 'likely', 'line 0', 'JSON Lines' }) do
    eq(p:find(s, 1, true) ~= nil, true, s)
  end
  eq(p:find('exactly one', 1, true), nil)
end

T['prompt']['file mode asks for sparse notes with information beyond the source'] = function()
  local p = ctx_mod.prompt('file')
  eq(p:find('one symbol note per 20–30 lines', 1, true) ~= nil, true)
  eq(p:find('Skip a symbol when', 1, true) ~= nil, true)
  eq(p:find('pure function, exposed for tests', 1, true) ~= nil, true)
end

T['prompt']['deep mode targets one symbol'] = function()
  local p = ctx_mod.prompt('deep', { symbol = 'f', line = 7, end_line = 20 })
  eq(p:find('exactly one', 1, true) ~= nil, true)
  eq(p:find('"line": 7', 1, true) ~= nil, true)
  eq(p:find('8 sentences', 1, true) ~= nil, true)
  eq(p:find('`f`', 1, true) ~= nil, true)
end

T['prompt']['region mode asks for one note based on the excerpt'] = function()
  local p = ctx_mod.prompt('region', { line = 7, end_line = 9 })
  for _, text in ipairs({ 'selected lines 7-9', 'exactly one', '"line": 7', '"symbol": "region"' }) do
    eq(p:find(text, 1, true) ~= nil, true, text)
  end
  eq(p:find('route trace', 1, true), nil)
end

T['flatten'] = MiniTest.new_set()

local function sym(name, kind, start, sel, finish, children)
  return {
    name = name,
    kind = kind,
    range = { start = { line = start, character = 0 }, ['end'] = { line = finish, character = 0 } },
    selectionRange = { start = { line = sel, character = 4 }, ['end'] = { line = sel, character = 8 } },
    children = children,
  }
end

T['flatten']['keeps callables and classes at any depth, values only at the top'] = function()
  local result = {
    sym('VERSION', 14, 0, 0, 0),
    sym('cache', 13, 1, 1, 1),
    sym('Shop', 5, 3, 3, 20, {
      sym('LIMIT', 14, 4, 4, 4),
      sym('__init__', 9, 5, 5, 7, { sym('local_var', 13, 6, 6, 6) }),
      sym('buy', 6, 8, 9, 12, { sym('inner', 12, 10, 10, 11) }),
    }),
    sym('Status', 10, 22, 22, 25),
    sym('main', 12, 27, 27, 30),
  }
  local names = vim.tbl_map(function(s)
    return s.name
  end, ctx_mod.flatten(result))
  eq(names, { 'VERSION', 'cache', 'Shop', '__init__', 'buy', 'inner', 'main' })
end

T['flatten']['converts ranges to 0-based rows and keeps the name column'] = function()
  eq(ctx_mod.flatten({ sym('buy', 6, 8, 9, 12) }), {
    { name = 'buy', kind = 6, start_row = 8, sel_row = 9, sel_col = 4, end_row = 12 },
  })
end

T['flatten']['tolerates a nil result'] = function()
  eq(ctx_mod.flatten(nil), {})
end

T['enclosing'] = MiniTest.new_set()

local enclosing_symbols = {
  { name = 'Shop', kind = 5, start_row = 0, sel_row = 0, sel_col = 6, end_row = 20 },
  { name = 'buy', kind = 6, start_row = 2, sel_row = 2, sel_col = 6, end_row = 10 },
  { name = 'inner', kind = 12, start_row = 4, sel_row = 4, sel_col = 8, end_row = 6 },
  { name = 'LIMIT', kind = 14, start_row = 22, sel_row = 22, sel_col = 0, end_row = 22 },
}

T['enclosing']['returns the innermost callable around the row'] = function()
  eq(ctx_mod.enclosing(enclosing_symbols, 5).name, 'inner')
  eq(ctx_mod.enclosing(enclosing_symbols, 4).name, 'inner')
  eq(ctx_mod.enclosing(enclosing_symbols, 6).name, 'inner')
  eq(ctx_mod.enclosing(enclosing_symbols, 8).name, 'buy')
  eq(ctx_mod.enclosing(enclosing_symbols, 2).name, 'buy')
end

T['enclosing']['ignores classes and values'] = function()
  eq(ctx_mod.enclosing(enclosing_symbols, 15), nil)
  eq(ctx_mod.enclosing(enclosing_symbols, 22), nil)
  eq(ctx_mod.enclosing(enclosing_symbols, 40), nil)
end

T['limits'] = function()
  eq(ctx_mod.limits, {
    file = { depth_in = 3, depth_out = 1, callers = 5, callees = 10, symbols = 40, budget_ms = 1500 },
    deep = { depth_in = 5, depth_out = 1, callers = 5, callees = 10, symbols = 1, budget_ms = 3000 },
  })
end

local child = MiniTest.new_child_neovim()

T['gather'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.lua([[
        _G.ac = require('config.annotate.context')

        _G.open_fixture = function(name, file)
          local dir = vim.fn.tempname()
          vim.fn.mkdir(dir, 'p')
          vim.fn.system({ 'cp', '-R', vim.fn.getcwd() .. '/tests/fixtures/annotate/' .. name .. '/.', dir })
          vim.fn.system({ 'git', 'init', '-q', dir })
          vim.cmd.edit(dir .. '/' .. file)
        end

        -- Servers index in the background: early answers can be empty, so
        -- re-run gather until the predicate holds or 30s pass. Re-runs are
        -- spaced out: back-to-back gathers keep vim.wait's event queue full,
        -- which starves both the server attach and vim.wait's own timeout.
        _G.gather_until = function(mode, row, pred)
          vim.wait(15000, function()
            return #vim.lsp.get_clients({ bufnr = 0 }) > 0
          end, 50)
          local found, running, last = nil, false, 0
          vim.wait(30000, function()
            if found then
              return true
            end
            if not running and vim.uv.now() - last >= 250 then
              running = true
              last = vim.uv.now()
              ac.gather(0, mode, row, function(ctx)
                running = false
                if pred(ctx) then
                  found = ctx
                end
              end)
            end
            return false
          end, 50)
          return found
        end

        _G.root_references = function(ctx)
          local e = ctx.entries[1]
          local path = e and e.incoming[1]
          local root = path and path[#path]
          return root and root.references and #root.references or 0
        end

        -- Records didOpen/didClose sent for `basename`, plus marks the test
        -- pushes itself, in the order they happen.
        _G.watch_documents = function(basename)
          local log = {}
          local client = vim.lsp.get_clients({ bufnr = 0 })[1]
          local notify = client.notify
          client.notify = function(self, method, params)
            local uri = vim.tbl_get(params or {}, 'textDocument', 'uri')
            if uri and vim.fs.basename(uri) == basename and method:find('^textDocument/did[OC]') then
              log[#log + 1] = method:sub(#'textDocument/' + 1)
            end
            return notify(self, method, params)
          end
          return log
        end

        -- Return nil from a response function to leave the request pending.
        _G.mock_hierarchy = function(respond)
          local requests, cancelled = 0, {}
          vim.lsp.get_clients = function()
            return { {
              supports_method = function() return true end,
              request = function(_, method, params, cb)
                requests = requests + 1
                local response = respond(method, params)
                if response then
                  vim.schedule(function() cb(nil, response) end)
                end
                return true, requests
              end,
              cancel_request = function(_, id) cancelled[#cancelled + 1] = id end,
            } }
          end
          return cancelled
        end

        _G.entry = function(ctx, symbol)
          for _, e in ipairs(ctx.entries) do
            if e.symbol == symbol then
              return e
            end
          end
        end
      ]])
    end,
    post_once = child.stop,
  },
})

local function skip_without(binary)
  if child.lua_get(('vim.fn.executable(%q)'):format(binary)) ~= 1 then
    MiniTest.skip(binary .. ' not on PATH')
  end
end

T['gather']['symbols: lists the buffer symbols from the server'] = function()
  skip_without('pyright-langserver')
  child.lua([[open_fixture('py', 'service.py')]])
  local symbols = child.lua_get([[(function()
    vim.wait(15000, function()
      return #vim.lsp.get_clients({ bufnr = 0 }) > 0
    end, 50)
    local got
    ac.symbols(0, function(s)
      got = s
    end)
    vim.wait(10000, function()
      return got ~= nil
    end, 50)
    return got
  end)()]])
  eq(symbols, {
    { name = 'charge', kind = 12, start_row = 0, sel_row = 0, sel_col = 4, end_row = 1 },
    { name = 'place_order', kind = 12, start_row = 4, sel_row = 4, sel_col = 4, end_row = 5 },
  })
end

T['gather']['symbols: without a client calls back with none'] = function()
  child.lua([[vim.cmd.edit(vim.fn.tempname() .. '.txt')]])
  eq(child.lua_get([[(function()
    local got
    ac.symbols(0, function(s)
      got = s
    end)
    return got
  end)()]]), {})
end

T['gather']['a rejected symbol request finishes both APIs without waiting for the timer'] = function()
  child.lua([[
    local client = {
      supports_method = function() return true end,
      request = function() return false end,
    }
    vim.lsp.get_clients = function() return { client } end
    local listed, gathered = 0, 0
    ac.symbols(0, function(symbols)
      assert(#symbols == 0)
      listed = listed + 1
    end)
    local cancel = ac.gather(0, 'file', nil, function(ctx)
      assert(#ctx.entries == 0 and not ctx.incomplete)
      gathered = gathered + 1
    end)
    cancel()
    assert(listed == 1 and gathered == 1)
  ]])
end

T['gather']['a cancelled region skips LSP and suppresses its scheduled callback'] = function()
  child.lua([[
    vim.lsp.get_clients = function() error('region requested LSP context') end
    local finished, delivered = false, false
    local cancel = ac.gather(0, 'region', nil, function() delivered = true end)
    cancel()
    cancel()
    vim.schedule(function() finished = true end)
    assert(vim.wait(1000, function() return finished end, 5))
    assert(not delivered)
  ]])
end

T['gather']['nested replies keep the original buffer and finish after both call directions'] = function()
  child.lua([[
    local buf = vim.api.nvim_get_current_buf()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir .. '/project', 'p')
    assert(vim.uv.fs_symlink(dir .. '/project', dir .. '/alias'))
    local file = dir .. '/alias/new.txt'
    vim.api.nvim_buf_set_name(buf, file)
    local pos = { line = 0, character = 0 }
    local range = { start = pos, ['end'] = pos }
    local item = { name = 'f', kind = 12, range = range, selectionRange = range, uri = vim.uri.from_fname(file) }
    local deliver, result
    local client = { root_dir = vim.fs.dirname(file), supports_method = function() return true end }
    local requests = 0
    function client:request(method, _, respond, target)
      assert(target == buf)
      requests = requests + 1
      local id = requests
      if method == 'textDocument/documentSymbol' then
        deliver = respond
      elseif method == 'textDocument/prepareCallHierarchy' then
        respond(nil, { item })
      elseif method == 'callHierarchy/incomingCalls' then
        respond(nil, {})
      elseif method == 'callHierarchy/outgoingCalls' then
        respond(nil, { { to = item } })
      end
      return true, id
    end
    local get_clients = vim.lsp.get_clients
    vim.lsp.get_clients = function() return { client } end
    local cancel = ac.gather(0, 'file', nil, function(ctx)
      assert(not result and requests == 4)
      result = ctx
    end)
    vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
    deliver(nil, { item })
    vim.lsp.get_clients = get_clients
    assert(result and result.file == 'new.txt' and result.entries[1].symbol == 'f')
    assert(result.entries[1].outgoing[1].file == 'new.txt')
    cancel()
  ]])
end

T['gather']['pyright: caller chain ends at the decorated route'] = function()
  skip_without('pyright-langserver')
  child.lua([[open_fixture('py', 'service.py')]])
  local ctx = child.lua_get([[gather_until('file', nil, function(ctx)
    local e = entry(ctx, 'place_order')
    return e ~= nil and #e.incoming > 0 and #e.outgoing > 0
  end)]])
  eq(type(ctx), 'table')
  eq(ctx.file, 'service.py')
  local e
  for _, x in ipairs(ctx.entries) do
    if x.symbol == 'place_order' then
      e = x
    end
  end
  eq(e.line, 5)
  eq(e.incoming[1][1].name, 'create')
  eq(e.incoming[1][1].file, 'app.py')
  eq(e.incoming[1][1].line, 7)
  local root = e.incoming[1][#e.incoming[1]]
  eq(root.text_line, 4)
  eq(vim.tbl_contains(root.text, '@app.post("/orders")'), true)
  eq(vim.tbl_contains(root.text, 'def create(cart):'), true)
  local callees = vim.tbl_map(function(r)
    return r.name
  end, e.outgoing)
  eq(vim.tbl_contains(callees, 'charge'), true)
  local names = vim.tbl_map(function(s)
    return s.name
  end, ctx.symbols)
  eq(names, { 'charge', 'place_order' })
  eq(ctx.root, child.lua_get([[vim.uv.fs_realpath(vim.fs.root(0, '.git'))]]))
end

T['gather']['ts_ls: deep run reaches the router registration'] = function()
  skip_without('typescript-language-server')
  child.lua([[open_fixture('ts', 'service.ts')]])
  local ctx = child.lua_get([[gather_until('deep', 5, function(ctx)
    return root_references(ctx) > 0
  end)]])
  eq(type(ctx), 'table')
  eq(#ctx.entries, 1)
  local e = ctx.entries[1]
  eq(e.symbol, 'placeOrder')
  local path = vim.tbl_map(function(r)
    return r.name
  end, e.incoming[1])
  eq(vim.tbl_contains(path, 'create'), true)
  local root = e.incoming[1][#e.incoming[1]]
  eq(root.file, 'handlers.ts')
  eq(vim.tbl_contains(root.text, 'export function create(c) {'), true)
  eq(e.references, {})
  local registration
  for _, ref in ipairs(root.references) do
    for _, line in ipairs(ref.text) do
      if line:find("router.post('/orders', create)", 1, true) then
        registration = ref
      end
    end
  end
  eq(registration ~= nil, true)
  eq(registration.file, 'server.ts')
  eq(registration.text_line, registration.line)
end

T['gather']['ts_ls: a root file opened for references is closed after each run'] = function()
  skip_without('typescript-language-server')
  child.lua([[open_fixture('ts', 'service.ts')]])
  local got = child.lua_get([[(function()
    vim.wait(15000, function()
      return #vim.lsp.get_clients({ bufnr = 0 }) > 0
    end, 50)
    local log = watch_documents('handlers.ts')
    local ctx = gather_until('deep', 5, function(ctx)
      return root_references(ctx) > 0
    end)
    return { found = ctx ~= nil, log = log }
  end)()]])
  eq(got.found, true)
  eq(#got.log >= 2, true)
  for i, method in ipairs(got.log) do
    eq(method, i % 2 == 1 and 'didOpen' or 'didClose')
  end
  eq(#got.log % 2, 0)
end

T['gather']['ts_ls: a root file the user opens mid-run stays open'] = function()
  skip_without('typescript-language-server')
  child.lua([[open_fixture('ts', 'service.ts')]])
  local got = child.lua_get([[(function()
    gather_until('deep', 5, function(ctx)
      return root_references(ctx) > 0
    end)
    local log = watch_documents('handlers.ts')
    local client = vim.lsp.get_clients({ bufnr = 0 })[1]
    local notify = client.notify
    client.notify = function(self, method, params)
      local r = notify(self, method, params)
      if method == 'textDocument/didOpen' and #log == 1 then
        vim.schedule(function()
          vim.cmd('split ' .. vim.fn.fnameescape(vim.fs.dirname(vim.api.nvim_buf_get_name(0)) .. '/handlers.ts'))
          vim.cmd('wincmd p')
        end)
      end
      return r
    end
    local ctx
    ac.gather(0, 'deep', 5, function(c)
      ctx = c
    end)
    vim.wait(10000, function()
      return ctx ~= nil
    end, 20)
    vim.wait(500)
    return { refs = ctx and root_references(ctx) or -1, log = log }
  end)()]])
  eq(got.refs > 0, true)
  eq(got.log, { 'didOpen', 'didOpen' })
end

T['gather']['ts_ls: overlapping runs share one open of the root file'] = function()
  skip_without('typescript-language-server')
  child.lua([[open_fixture('ts', 'service.ts')]])
  local got = child.lua_get([[(function()
    gather_until('deep', 5, function(ctx)
      return root_references(ctx) > 0
    end)
    ac.limits.deep.budget_ms = 20000
    local log = watch_documents('handlers.ts')
    -- hold every references answer until both runs have asked, so neither
    -- run can finish before the other one has borrowed the document
    local client = vim.lsp.get_clients({ bufnr = 0 })[1]
    local request, held = client.request, {}
    client.request = function(self, method, params, handler, bufnr)
      if method == 'textDocument/references' then
        local inner = handler
        handler = function(err, result, ctx, config)
          held[#held + 1] = function()
            inner(err, result, ctx, config)
          end
        end
      end
      return request(self, method, params, handler, bufnr)
    end
    local results = {}
    for _, name in ipairs({ 'a', 'b' }) do
      ac.gather(0, 'deep', 5, function(c)
        log[#log + 1] = 'finish ' .. name
        results[name] = root_references(c)
      end)
    end
    local both = vim.wait(10000, function()
      return #held == 2
    end, 20)
    for _, release in ipairs(held) do
      release()
    end
    return { both = both, log = log, results = results }
  end)()]])
  eq(got.both, true)
  eq(got.results.a > 0, true)
  eq(got.results.b > 0, true)
  eq(got.log, { 'didOpen', 'finish a', 'didClose', 'finish b' })
end

T['gather']['lua_ls: falls back to references without a call hierarchy'] = function()
  skip_without('lua-language-server')
  child.lua([[open_fixture('lua', 'mod.lua')]])
  local ctx = child.lua_get([[gather_until('file', nil, function(ctx)
    local e = entry(ctx, 'helper')
    return e ~= nil and #e.references >= 2
  end)]])
  eq(type(ctx), 'table')
  local e
  for _, x in ipairs(ctx.entries) do
    if x.symbol == 'helper' then
      e = x
    end
  end
  eq(#e.references >= 2, true)
  eq(e.incoming, {})
  eq(e.references[1].file, 'mod.lua')
  eq(e.references[1].text[1]:find('helper()', 1, true) ~= nil, true)
end

T['gather']['without an LSP client calls back at once with no entries'] = function()
  child.lua([[vim.cmd.edit(vim.fn.tempname() .. '.txt')]])
  local got = child.lua_get([[(function()
    local ctx, start = nil, vim.uv.hrtime()
    ac.gather(0, 'file', nil, function(c)
      ctx = c
    end)
    vim.wait(100, function()
      return ctx ~= nil
    end, 5)
    return { ctx = ctx, ms = (vim.uv.hrtime() - start) / 1e6 }
  end)()]])
  eq(got.ctx.entries, {})
  eq(got.ctx.symbols, {})
  eq(got.ms < 100, true)
end

T['gather']['only workspace callees count toward the cap'] = function()
  child.lua([[open_fixture('py', 'service.py')]])
  local got = child.lua_get([[(function()
    local root = vim.fs.root(0, '.git')
    local uri = vim.lsp.util.make_text_document_params(0).uri
    local pos = { line = 0, character = 4 }
    local range = { start = pos, ['end'] = pos }
    local target = { name = 'charge', uri = uri, selectionRange = range }
    local calls = {}
    for i = 1, 10 do
      calls[i] = { to = { name = 'external' .. i, uri = vim.uri.from_fname(root .. '-outside/lib.py'), selectionRange = range } }
    end
    calls[11] = { to = target }
    local responses = {
      ['textDocument/documentSymbol'] = { { name = 'charge', kind = 12, range = range, selectionRange = range } },
      ['textDocument/prepareCallHierarchy'] = { target },
      ['callHierarchy/incomingCalls'] = {},
      ['callHierarchy/outgoingCalls'] = calls,
    }
    mock_hierarchy(function(method) return responses[method] end)
    local deprecated_uri_calls = {}
    local deprecate = vim.deprecate
    vim.deprecate = function(name, ...)
      if name:match('^vim%.uri_') then
        deprecated_uri_calls[#deprecated_uri_calls + 1] = name
      end
      return deprecate(name, ...)
    end
    local ctx
    ac.gather(vim.api.nvim_get_current_buf(), 'file', nil, function(c) ctx = c end)
    vim.wait(100, function() return ctx ~= nil end, 5)
    vim.deprecate = deprecate
    return { outgoing = ctx.entries[1].outgoing, rendered = ac.render(ctx), deprecated_uri_calls = deprecated_uri_calls }
  end)()]])
  eq(got.outgoing, { { name = 'charge', file = 'service.py', line = 1 } })
  eq(got.rendered:find('external', 1, true), nil)
  eq(got.deprecated_uri_calls, {})
end

T['gather']['the budget marks only entries with outstanding requests as incomplete'] = function()
  child.lua([[open_fixture('py', 'service.py')]])
  local got = child.lua_get([[(function()
    local uri = vim.lsp.util.make_text_document_params(0).uri
    local symbols, items = {}, {}
    for i, name in ipairs({ 'charge', 'place_order' }) do
      local pos = { line = i - 1, character = 4 }
      local range = { start = pos, ['end'] = pos }
      symbols[i] = { name = name, kind = 12, range = range, selectionRange = range }
      items[i] = { name = name, uri = uri, selectionRange = range }
    end
    local cancelled = mock_hierarchy(function(method, params)
      if method == 'textDocument/documentSymbol' then
        return symbols
      end
      if method == 'textDocument/prepareCallHierarchy' then
        return { items[params.position.line + 1] }
      end
      if method == 'callHierarchy/incomingCalls' and params.item.name == 'place_order' then
        return nil
      end
      return {}
    end)
    ac.limits.file.budget_ms = 25
    local ctx
    ac.gather(vim.api.nvim_get_current_buf(), 'file', nil, function(c) ctx = c end)
    vim.wait(300, function() return ctx ~= nil end, 5)
    return { rendered = ac.render(ctx), cancelled = #cancelled }
  end)()]])
  eq(got.rendered, '## charge (line 1)\n\n## place_order (line 2) (context incomplete)')
  eq(got.cancelled, 1)
end

T['gather']['cancellation cancels outstanding requests and suppresses the result'] = function()
  child.lua([[open_fixture('py', 'service.py')]])
  local got = child.lua_get([[(function()
    local cancelled = mock_hierarchy(function() return nil end)
    local completed = false
    local cancel = ac.gather(vim.api.nvim_get_current_buf(), 'file', nil, function() completed = true end)
    cancel()
    cancel()
    return { cancelled, completed }
  end)()]])
  eq(got, { { 1 }, false })
end

T['gather']['the budget cuts gathering short and calls back exactly once'] = function()
  skip_without('pyright-langserver')
  child.lua([[open_fixture('py', 'service.py')]])
  local got = child.lua_get([[(function()
    vim.wait(15000, function()
      return #vim.lsp.get_clients({ bufnr = 0 }) > 0
    end, 20)
    ac.limits.file.budget_ms = 1
    local calls, first_ms, start = 0, nil, vim.uv.hrtime()
    ac.gather(0, 'file', nil, function()
      calls = calls + 1
      first_ms = first_ms or (vim.uv.hrtime() - start) / 1e6
    end)
    vim.wait(200, function()
      return calls > 0
    end, 5)
    -- let the server answer the requests issued before the timer fired
    vim.wait(3000)
    return { calls = calls, ms = first_ms, attached = #vim.lsp.get_clients({ bufnr = 0 }) }
  end)()]])
  eq(got.attached, 1)
  eq(got.calls, 1)
  eq(got.ms < 200, true)
end

return T
