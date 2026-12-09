local eq = MiniTest.expect.equality
local ctx_mod = require('config.annotate_context')

local T = MiniTest.new_set()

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

T['prompt'] = MiniTest.new_set()

T['prompt']['file mode states the output contract'] = function()
  local p = ctx_mod.prompt('file')
  for _, s in ipairs({ '"line"', '"symbol"', '"summary"', '"detail"', 'likely', 'line 0', 'JSON Lines' }) do
    eq(p:find(s, 1, true) ~= nil, true, s)
  end
  eq(p:find('exactly one', 1, true), nil)
end

T['prompt']['deep mode targets one symbol'] = function()
  local p = ctx_mod.prompt('deep', { symbol = 'f', line = 7, end_line = 20 })
  eq(p:find('exactly one', 1, true) ~= nil, true)
  eq(p:find('"line": 7', 1, true) ~= nil, true)
  eq(p:find('8 sentences', 1, true) ~= nil, true)
  eq(p:find('`f`', 1, true) ~= nil, true)
end

return T
