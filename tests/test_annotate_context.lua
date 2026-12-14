-- Generated from fnl/tests/test_annotate_context.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local ctx_mod = require("config.annotate.context")
local T = test.new_set()
local function _2_()
  eq((require("config.annotate_context") == ctx_mod), true)
  local cache = require("config.annotate.cache")
  local prefix = string.format("Prompt version %d.\n\n", cache.PROMPT_VERSION)
  for _, mode in ipairs({"file", "deep", "region"}) do
    local prompt = ctx_mod.prompt(mode, {symbol = "f", line = 1, end_line = 2})
    eq(prompt:sub(1, #prefix), prefix)
  end
  return nil
end
T["the original context import and persisted cache use the current prompt version"] = _2_
local function fixture()
  return {root = "/r", file = "service.py", symbols = {}, entries = {{symbol = "place_order", line = 12, incoming = {{{name = "create", file = "app.py", line = 6}, {name = "route", file = "app.py", line = 4, text = {"@app.post(\"/orders\")", "def create(cart):"}}}}, outgoing = {{name = "charge", file = "service.py", line = 4}}, references = {}}}}
end
T.render = test.new_set()
local function _3_()
  local out = ctx_mod.render(fixture())
  contains(out, "## place_order (line 12)")
  contains(out, "called by: create (app.py:6)")
  contains(out, "route (app.py:4)")
  contains(out, "  app.py:4 | @app.post(\"/orders\")")
  contains(out, "  app.py:5 | def create(cart):")
  contains(out, "calls: charge (service.py:4)")
  return nil
end
T.render["shows the caller chain, root snippet and callees"] = _3_
local function _4_()
  local c = fixture()
  c.entries[1].incoming[1][2] = {name = "create", file = "app.py", line = 6, text_line = 3, text = {"from x import y", "", "@app.post(\"/orders\")", "def create(cart):", "    return place_order(cart)"}}
  local out = ctx_mod.render(c)
  contains(out, "create (app.py:6)")
  contains(out, "  app.py:3 | from x import y")
  contains(out, "  app.py:5 | @app.post(\"/orders\")")
  contains(out, "  app.py:6 | def create(cart):")
  return nil
end
T.render["numbers snippets from text_line while labelling the root at its own line"] = _4_
local function _5_()
  local out = ctx_mod.render(fixture())
  eq(out:find("referenced at", 1, true), nil)
  return nil
end
T.render["omits empty sections"] = _5_
local function _6_()
  local c = fixture()
  c.entries[1]["references"] = {{name = "x", file = "b.py", line = 9, text = {"place_order(c)"}}}
  local out = ctx_mod.render(c)
  contains(out, "referenced at: b.py:9")
  contains(out, "  b.py:9 | place_order(c)")
  return nil
end
T.render["lists references with snippets"] = _6_
local function _7_()
  local c = fixture()
  c.entries[1].incoming[1][2]["references"] = {{name = "route", file = "server.py", line = 9, text = {"router.add(route)"}}}
  local out = ctx_mod.render(c)
  contains(out, "route referenced at: server.py:9")
  contains(out, "  server.py:9 | router.add(route)")
  eq(out:find("\nreferenced at:", 1, true), nil)
  return nil
end
T.render["labels root references with the root name, apart from the entry references"] = _7_
local function _8_()
  local c = fixture()
  c.entries[2] = {symbol = "other", line = 30, incoming = {}, outgoing = {}, references = {}}
  local out = ctx_mod.render(c)
  contains(out, "\n\n## other (line 30)")
  return nil
end
T.render["separates entries with a blank line"] = _8_
local function _9_()
  eq(ctx_mod.render({root = "/r", file = "x.py", symbols = {}, entries = {}}), "(no LSP context available)")
  return nil
end
T.render["handles an empty context"] = _9_
local function _10_()
  eq(ctx_mod.numbered({"a", "b"}), "    1| a\n    2| b")
  return nil
end
T["numbered"] = _10_
local function _11_()
  local c = {root = "/r", file = "x.py", symbols = {}, entries = {}}
  eq(ctx_mod.input(c, {"a"}), "# Context\n(no LSP context available)\n\n# Source: x.py\n    1| a")
  return nil
end
T["input"] = _11_
local function _12_()
  eq(ctx_mod.input(fixture(), {"before", "selected", "after"}, {start_row = 1, end_row = 1}), "# Selected source: service.py\n    2| selected")
  return nil
end
T["range input keeps the original line numbers and omits enclosing context"] = _12_
T.prompt = test.new_set()
local function _13_()
  local p = ctx_mod.prompt("file")
  for _, s in ipairs({"\"line\"", "\"symbol\"", "\"summary\"", "\"detail\"", "likely", "line 0", "JSON Lines"}) do
    eq((p:find(s, 1, true) ~= nil), true, s)
  end
  eq(p:find("exactly one", 1, true), nil)
  return nil
end
T.prompt["file mode states the output contract"] = _13_
local function _14_()
  local p = ctx_mod.prompt("file")
  contains(p, "one symbol note per 20\226\128\14730 lines")
  contains(p, "Skip a symbol when")
  contains(p, "pure function, exposed for tests")
  return nil
end
T.prompt["file mode asks for sparse notes with information beyond the source"] = _14_
local function _15_()
  local p = ctx_mod.prompt("deep", {symbol = "f", line = 7, end_line = 20})
  contains(p, "exactly one")
  contains(p, "\"line\": 7")
  contains(p, "8 sentences")
  contains(p, "`f`")
  return nil
end
T.prompt["deep mode targets one symbol"] = _15_
local function _16_()
  local p = ctx_mod.prompt("region", {line = 7, end_line = 9})
  for _, text in ipairs({"selected lines 7-9", "exactly one", "\"line\": 7", "\"symbol\": \"region\""}) do
    eq((p:find(text, 1, true) ~= nil), true, text)
  end
  eq(p:find("route trace", 1, true), nil)
  return nil
end
T.prompt["region mode asks for one note based on the excerpt"] = _16_
T.flatten = test.new_set()
local function sym(name, kind, start, sel, finish, children)
  return {name = name, kind = kind, range = {start = {line = start, character = 0}, ["end"] = {line = finish, character = 0}}, selectionRange = {start = {line = sel, character = 4}, ["end"] = {line = sel, character = 8}}, children = children}
end
local function _17_()
  local result = {sym("VERSION", 14, 0, 0, 0), sym("cache", 13, 1, 1, 1), sym("Shop", 5, 3, 3, 20, {sym("LIMIT", 14, 4, 4, 4), sym("__init__", 9, 5, 5, 7, {sym("local_var", 13, 6, 6, 6)}), sym("buy", 6, 8, 9, 12, {sym("inner", 12, 10, 10, 11)})}), sym("Status", 10, 22, 22, 25), sym("main", 12, 27, 27, 30)}
  local names
  local function _18_(s)
    return s.name
  end
  names = vim.tbl_map(_18_, ctx_mod.flatten(result))
  eq(names, {"VERSION", "cache", "Shop", "__init__", "buy", "inner", "main"})
  return nil
end
T.flatten["keeps callables and classes at any depth, values only at the top"] = _17_
local function _19_()
  eq(ctx_mod.flatten({sym("buy", 6, 8, 9, 12)}), {{name = "buy", kind = 6, start_row = 8, sel_row = 9, sel_col = 4, end_row = 12}})
  return nil
end
T.flatten["converts ranges to 0-based rows and keeps the name column"] = _19_
local function _20_()
  eq(ctx_mod.flatten(nil), {})
  return nil
end
T.flatten["tolerates a nil result"] = _20_
T.enclosing = test.new_set()
local enclosing_symbols = {{name = "Shop", kind = 5, start_row = 0, sel_row = 0, sel_col = 6, end_row = 20}, {name = "buy", kind = 6, start_row = 2, sel_row = 2, sel_col = 6, end_row = 10}, {name = "inner", kind = 12, start_row = 4, sel_row = 4, sel_col = 8, end_row = 6}, {name = "LIMIT", kind = 14, start_row = 22, sel_row = 22, sel_col = 0, end_row = 22}}
local function _21_()
  eq(ctx_mod.enclosing(enclosing_symbols, 5).name, "inner")
  eq(ctx_mod.enclosing(enclosing_symbols, 4).name, "inner")
  eq(ctx_mod.enclosing(enclosing_symbols, 6).name, "inner")
  eq(ctx_mod.enclosing(enclosing_symbols, 8).name, "buy")
  eq(ctx_mod.enclosing(enclosing_symbols, 2).name, "buy")
  return nil
end
T.enclosing["returns the innermost callable around the row"] = _21_
local function _22_()
  eq(ctx_mod.enclosing(enclosing_symbols, 15), nil)
  eq(ctx_mod.enclosing(enclosing_symbols, 22), nil)
  eq(ctx_mod.enclosing(enclosing_symbols, 40), nil)
  return nil
end
T.enclosing["ignores classes and values"] = _22_
local function _23_()
  eq(ctx_mod.limits, {file = {depth_in = 3, depth_out = 1, callers = 5, callees = 10, symbols = 40, budget_ms = 1500}, deep = {depth_in = 5, depth_out = 1, callers = 5, callees = 10, symbols = 1, budget_ms = 3000}})
  return nil
end
T["limits"] = _23_
local child = test.new_child_neovim()
local function start_gather()
  child.restart({"-u", "init.lua"})
  local function _24_()
    _G.ac = require("config.annotate.context")
    local function _25_(name, file)
      local dir = vim.fn.tempname()
      vim.fn.mkdir(dir, "p")
      vim.fn.system({"cp", "-R", (vim.fn.getcwd() .. "/tests/fixtures/annotate/" .. name .. "/."), dir})
      vim.fn.system({"git", "init", "-q", dir})
      vim.cmd.edit((dir .. "/" .. file))
      return nil
    end
    _G.open_fixture = _25_
    local function _26_(mode, row, pred)
      local function _27_()
        return (#vim.lsp.get_clients({bufnr = 0}) > 0)
      end
      vim.wait(15000, _27_, 50)
      local found = nil
      local running = false
      local last = 0
      local function _28_()
        if found then
          return true
        else
          if (not running and ((vim.uv.now() - last) >= 250)) then
            running = true
            last = vim.uv.now()
            local function _29_(ctx)
              running = false
              if pred(ctx) then
                found = ctx
                return nil
              else
                return nil
              end
            end
            _G.ac.gather(0, mode, row, _29_)
          else
          end
          return false
        end
      end
      vim.wait(30000, _28_, 50)
      return found
    end
    _G.gather_until = _26_
    local function _33_(ctx)
      local e = ctx.entries[1]
      local path = (e and e.incoming[1])
      local root = (path and path[#path])
      return ((root and root.references and #root.references) or 0)
    end
    _G.root_references = _33_
    local function _34_(basename)
      local log = {}
      local client = vim.lsp.get_clients({bufnr = 0})[1]
      local notify = client.notify
      local function _35_(self, method, params)
        local uri = vim.tbl_get((params or {}), "textDocument", "uri")
        if (uri and (vim.fs.basename(uri) == basename) and method:find("^textDocument/did[OC]")) then
          table.insert(log, method:sub((#"textDocument/" + 1)))
        else
        end
        return notify(self, method, params)
      end
      client.notify = _35_
      return log
    end
    _G.watch_documents = _34_
    local function _37_(respond)
      local requests = 0
      local cancelled = {}
      local function _38_()
        local function _39_()
          return true
        end
        local function _40_(_, method, params, cb)
          requests = (requests + 1)
          local response = respond(method, params)
          if response then
            local function _41_()
              cb(nil, response)
              return nil
            end
            vim.schedule(_41_)
          else
          end
          return true, requests
        end
        local function _43_(_, id)
          return table.insert(cancelled, id)
        end
        return {{supports_method = _39_, request = _40_, cancel_request = _43_}}
      end
      rawset(vim.lsp, "get_clients", _38_)
      return cancelled
    end
    _G.mock_hierarchy = _37_
    local function _44_(ctx, symbol)
      local function _45_(e)
        return (e.symbol == symbol)
      end
      return vim.iter(ctx.entries):find(_45_)
    end
    _G.entry = _44_
    return nil
  end
  child.lua_func(_24_)
  return nil
end
T.gather = test.new_set({hooks = {pre_case = start_gather, post_once = child.stop}})
local function skip_without(binary)
  if (child.fn.executable(binary) ~= 1) then
    test.skip((binary .. " not on PATH"))
    return nil
  else
    return nil
  end
end
local function _47_()
  skip_without("pyright-langserver")
  local function _48_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_48_)
  local symbols
  local function _49_()
    local function _50_()
      return (#vim.lsp.get_clients({bufnr = 0}) > 0)
    end
    vim.wait(15000, _50_, 50)
    local got = nil
    local function _51_(s)
      got = s
      return nil
    end
    _G.ac.symbols(0, _51_)
    local function _52_()
      return (got ~= nil)
    end
    vim.wait(10000, _52_, 50)
    return got
  end
  symbols = child.lua_func(_49_)
  eq(symbols, {{name = "charge", kind = 12, start_row = 0, sel_row = 0, sel_col = 4, end_row = 1}, {name = "place_order", kind = 12, start_row = 4, sel_row = 4, sel_col = 4, end_row = 5}})
  return nil
end
T.gather["symbols: lists the buffer symbols from the server"] = _47_
local function _53_()
  local function _54_()
    vim.cmd.edit((vim.fn.tempname() .. ".txt"))
    return nil
  end
  child.lua_func(_54_)
  local function _55_()
    local got = nil
    local function _56_(s)
      got = s
      return nil
    end
    _G.ac.symbols(0, _56_)
    return got
  end
  eq(child.lua_func(_55_), {})
  return nil
end
T.gather["symbols: without a client calls back with none"] = _53_
local function _57_()
  local function _58_()
    local client
    local function _59_()
      return true
    end
    local function _60_()
      return false
    end
    client = {supports_method = _59_, request = _60_}
    local function _61_()
      return {client}
    end
    rawset(vim.lsp, "get_clients", _61_)
    local listed = 0
    local gathered = 0
    local function _62_(symbols)
      assert((#symbols == 0))
      listed = (listed + 1)
      return nil
    end
    _G.ac.symbols(0, _62_)
    local cancel
    local function _63_(ctx)
      assert(((#ctx.entries == 0) and not ctx.incomplete))
      gathered = (gathered + 1)
      return nil
    end
    cancel = _G.ac.gather(0, "file", nil, _63_)
    cancel()
    assert(((listed == 1) and (gathered == 1)))
    return nil
  end
  child.lua_func(_58_)
  return nil
end
T.gather["a rejected symbol request finishes both APIs without waiting for the timer"] = _57_
local function _64_()
  local function _65_()
    local function _66_()
      error("region requested LSP context")
      return nil
    end
    rawset(vim.lsp, "get_clients", _66_)
    local finished = false
    local delivered = false
    local cancel
    local function _67_()
      delivered = true
      return nil
    end
    cancel = _G.ac.gather(0, "region", nil, _67_)
    cancel()
    cancel()
    local function _68_()
      finished = true
      return nil
    end
    vim.schedule(_68_)
    local function _69_()
      return finished
    end
    assert(vim.wait(1000, _69_, 5))
    assert(not delivered)
    return nil
  end
  child.lua_func(_65_)
  return nil
end
T.gather["a cancelled region skips LSP and suppresses its scheduled callback"] = _64_
local function _70_()
  local function _71_()
    local buf = vim.api.nvim_get_current_buf()
    local dir = vim.fn.tempname()
    vim.fn.mkdir((dir .. "/project"), "p")
    assert(vim.uv.fs_symlink((dir .. "/project"), (dir .. "/alias")))
    local file = (dir .. "/alias/new.txt")
    vim.api.nvim_buf_set_name(buf, file)
    local pos = {line = 0, character = 0}
    local range = {start = pos, ["end"] = pos}
    local item = {name = "f", kind = 12, range = range, selectionRange = range, uri = vim.uri.from_fname(file)}
    local deliver = nil
    local result = nil
    local client
    local function _72_()
      return true
    end
    client = {root_dir = vim.fs.dirname(file), supports_method = _72_}
    local requests = 0
    local function _73_(_self, method, _, respond, target)
      assert((target == buf))
      requests = (requests + 1)
      local id = requests
      if (method == "textDocument/documentSymbol") then
        deliver = respond
      elseif (method == "textDocument/prepareCallHierarchy") then
        respond(nil, {item})
      elseif (method == "callHierarchy/incomingCalls") then
        respond(nil, {})
      elseif (method == "callHierarchy/outgoingCalls") then
        respond(nil, {{to = item}})
      else
      end
      return true, id
    end
    client.request = _73_
    local get_clients = vim.lsp.get_clients
    local function _75_()
      return {client}
    end
    rawset(vim.lsp, "get_clients", _75_)
    local cancel
    local function _76_(ctx)
      assert((not result and (requests == 4)))
      result = ctx
      return nil
    end
    cancel = _G.ac.gather(0, "file", nil, _76_)
    vim.api.nvim_set_current_buf(vim.api.nvim_create_buf(false, true))
    assert(deliver)(nil, {item})
    rawset(vim.lsp, "get_clients", get_clients)
    assert((result and (result.file == "new.txt") and (result.entries[1].symbol == "f")))
    assert((result.entries[1].outgoing[1].file == "new.txt"))
    cancel()
    return nil
  end
  child.lua_func(_71_)
  return nil
end
T.gather["nested replies keep the original buffer and finish after both call directions"] = _70_
local function _77_()
  skip_without("pyright-langserver")
  local function _78_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_78_)
  local ctx
  local function _79_()
    local function _80_(ctx0)
      local e = _G.entry(ctx0, "place_order")
      return ((e ~= nil) and (#e.incoming > 0) and (#e.outgoing > 0))
    end
    return _G.gather_until("file", nil, _80_)
  end
  ctx = child.lua_func(_79_)
  eq(type(ctx), "table")
  eq(ctx.file, "service.py")
  local e
  local function _81_(x)
    return (x.symbol == "place_order")
  end
  e = assert(vim.iter(ctx.entries):find(_81_))
  eq(e.line, 5)
  eq(e.incoming[1][1].name, "create")
  eq(e.incoming[1][1].file, "app.py")
  eq(e.incoming[1][1].line, 7)
  local root = e.incoming[1][#e.incoming[1]]
  eq(root.text_line, 4)
  eq(vim.tbl_contains(root.text, "@app.post(\"/orders\")"), true)
  eq(vim.tbl_contains(root.text, "def create(cart):"), true)
  local callees
  local function _82_(r)
    return r.name
  end
  callees = vim.tbl_map(_82_, e.outgoing)
  eq(vim.tbl_contains(callees, "charge"), true)
  local names
  local function _83_(s)
    return s.name
  end
  names = vim.tbl_map(_83_, ctx.symbols)
  eq(names, {"charge", "place_order"})
  local function _84_()
    return vim.uv.fs_realpath(assert(vim.fs.root(0, ".git")))
  end
  eq(ctx.root, child.lua_func(_84_))
  return nil
end
T.gather["pyright: caller chain ends at the decorated route"] = _77_
local function _85_()
  skip_without("typescript-language-server")
  local function _86_()
    _G.open_fixture("ts", "service.ts")
    return nil
  end
  child.lua_func(_86_)
  local ctx
  local function _87_()
    local function _88_(ctx0)
      return (_G.root_references(ctx0) > 0)
    end
    return _G.gather_until("deep", 5, _88_)
  end
  ctx = child.lua_func(_87_)
  eq(type(ctx), "table")
  eq(#ctx.entries, 1)
  local e = ctx.entries[1]
  eq(e.symbol, "placeOrder")
  local path
  local function _89_(r)
    return r.name
  end
  path = vim.tbl_map(_89_, e.incoming[1])
  eq(vim.tbl_contains(path, "create"), true)
  local root = e.incoming[1][#e.incoming[1]]
  eq(root.file, "handlers.ts")
  eq(vim.tbl_contains(root.text, "export function create(c) {"), true)
  eq(e.references, {})
  local registration = nil
  for _, ref in ipairs(root.references) do
    for _0, line in ipairs(ref.text) do
      if line:find("router.post('/orders', create)", 1, true) then
        registration = ref
      else
      end
    end
  end
  assert(registration, "Missing router registration")
  eq(registration.file, "server.ts")
  eq(registration.text_line, registration.line)
  return nil
end
T.gather["ts_ls: deep run reaches the router registration"] = _85_
local function _91_()
  skip_without("typescript-language-server")
  local function _92_()
    _G.open_fixture("ts", "service.ts")
    return nil
  end
  child.lua_func(_92_)
  local got
  local function _93_()
    local function _94_()
      return (#vim.lsp.get_clients({bufnr = 0}) > 0)
    end
    vim.wait(15000, _94_, 50)
    local log = _G.watch_documents("handlers.ts")
    local ctx
    local function _95_(ctx0)
      return (_G.root_references(ctx0) > 0)
    end
    ctx = _G.gather_until("deep", 5, _95_)
    return {found = (ctx ~= nil), log = log}
  end
  got = child.lua_func(_93_)
  eq(got.found, true)
  eq((#got.log >= 2), true)
  for i, method in ipairs(got.log) do
    eq(method, ((((i % 2) == 1) and "didOpen") or "didClose"))
  end
  eq((#got.log % 2), 0)
  return nil
end
T.gather["ts_ls: a root file opened for references is closed after each run"] = _91_
local function _96_()
  skip_without("typescript-language-server")
  local function _97_()
    _G.open_fixture("ts", "service.ts")
    return nil
  end
  child.lua_func(_97_)
  local got
  local function _98_()
    local function _99_(ctx)
      return (_G.root_references(ctx) > 0)
    end
    _G.gather_until("deep", 5, _99_)
    local log = _G.watch_documents("handlers.ts")
    local client = vim.lsp.get_clients({bufnr = 0})[1]
    local notify = client.notify
    local function _100_(self, method, params)
      local r = notify(self, method, params)
      if ((method == "textDocument/didOpen") and (#log == 1)) then
        local function _101_()
          vim.cmd(("split " .. vim.fn.fnameescape((vim.fs.dirname(vim.api.nvim_buf_get_name(0)) .. "/handlers.ts"))))
          vim.cmd("wincmd p")
          return nil
        end
        vim.schedule(_101_)
      else
      end
      return r
    end
    client.notify = _100_
    local ctx = nil
    local function _103_(c)
      ctx = c
      return nil
    end
    _G.ac.gather(0, "deep", 5, _103_)
    local function _104_()
      return (ctx ~= nil)
    end
    vim.wait(10000, _104_, 20)
    vim.wait(500)
    return {refs = ((ctx and _G.root_references(ctx)) or -1), log = log}
  end
  got = child.lua_func(_98_)
  eq((got.refs > 0), true)
  eq(got.log, {"didOpen", "didOpen"})
  return nil
end
T.gather["ts_ls: a root file the user opens mid-run stays open"] = _96_
local function _105_()
  skip_without("typescript-language-server")
  local function _106_()
    _G.open_fixture("ts", "service.ts")
    return nil
  end
  child.lua_func(_106_)
  local got
  local function _107_()
    local function _108_(ctx)
      return (_G.root_references(ctx) > 0)
    end
    _G.gather_until("deep", 5, _108_)
    _G.ac.limits.deep.budget_ms = 20000
    local log = _G.watch_documents("handlers.ts")
    local client = vim.lsp.get_clients({bufnr = 0})[1]
    local request = client.request
    local held = {}
    local function _109_(self, method, params, callback, bufnr)
      local handler = callback
      if (method == "textDocument/references") then
        local inner = handler
        local function _110_(err, result, ctx, config)
          local function _111_()
            inner(err, result, ctx, config)
            return nil
          end
          return table.insert(held, _111_)
        end
        handler = _110_
      else
      end
      return request(self, method, params, handler, bufnr)
    end
    client.request = _109_
    local results = {}
    for _, name in ipairs({"a", "b"}) do
      local function _113_(c)
        table.insert(log, ("finish " .. name))
        results[name] = _G.root_references(c)
        return nil
      end
      _G.ac.gather(0, "deep", 5, _113_)
    end
    local both
    local function _114_()
      return (#held == 2)
    end
    both = vim.wait(10000, _114_, 20)
    for _, release in ipairs(held) do
      release()
    end
    return {both = both, log = log, results = results}
  end
  got = child.lua_func(_107_)
  eq(got.both, true)
  eq((got.results.a > 0), true)
  eq((got.results.b > 0), true)
  eq(got.log, {"didOpen", "finish a", "didClose", "finish b"})
  return nil
end
T.gather["ts_ls: overlapping runs share one open of the root file"] = _105_
local function _115_()
  skip_without("lua-language-server")
  local function _116_()
    _G.open_fixture("lua", "mod.lua")
    return nil
  end
  child.lua_func(_116_)
  local ctx
  local function _117_()
    local function _118_(ctx0)
      local e = _G.entry(ctx0, "helper")
      return ((e ~= nil) and (#e.references >= 2))
    end
    return _G.gather_until("file", nil, _118_)
  end
  ctx = child.lua_func(_117_)
  eq(type(ctx), "table")
  local e
  local function _119_(x)
    return (x.symbol == "helper")
  end
  e = assert(vim.iter(ctx.entries):find(_119_))
  eq((#e.references >= 2), true)
  eq(e.incoming, {})
  eq(e.references[1].file, "mod.lua")
  eq((string.find(e.references[1].text[1], "helper()", 1, true) ~= nil), true)
  return nil
end
T.gather["lua_ls: falls back to references without a call hierarchy"] = _115_
local function _120_()
  local function _121_()
    vim.cmd.edit((vim.fn.tempname() .. ".txt"))
    return nil
  end
  child.lua_func(_121_)
  local got
  local function _122_()
    local ctx = nil
    local start = vim.uv.hrtime()
    local function _123_(c)
      ctx = c
      return nil
    end
    _G.ac.gather(0, "file", nil, _123_)
    local function _124_()
      return (ctx ~= nil)
    end
    vim.wait(100, _124_, 5)
    return {ctx = ctx, ms = ((vim.uv.hrtime() - start) / 1000000)}
  end
  got = child.lua_func(_122_)
  eq(got.ctx.entries, {})
  eq(got.ctx.symbols, {})
  eq((got.ms < 100), true)
  return nil
end
T.gather["without an LSP client calls back at once with no entries"] = _120_
local function _125_()
  local function _126_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_126_)
  local got
  local function _127_()
    local root = vim.fs.root(0, ".git")
    local uri = vim.lsp.util.make_text_document_params(0).uri
    local pos = {line = 0, character = 4}
    local range = {start = pos, ["end"] = pos}
    local target = {name = "charge", uri = uri, selectionRange = range}
    local calls = {}
    for i = 1, 10 do
      calls[i] = {to = {name = ("external" .. i), uri = vim.uri.from_fname((root .. "-outside/lib.py")), selectionRange = range}}
    end
    calls[11] = {to = target}
    local responses = {["textDocument/documentSymbol"] = {{name = "charge", kind = 12, range = range, selectionRange = range}}, ["textDocument/prepareCallHierarchy"] = {target}, ["callHierarchy/incomingCalls"] = {}, ["callHierarchy/outgoingCalls"] = calls}
    local function _128_(method)
      return responses[method]
    end
    _G.mock_hierarchy(_128_)
    local deprecated_uri_calls = {}
    local deprecate = vim.deprecate
    local function _129_(name, ...)
      if name:match("^vim%.uri_") then
        table.insert(deprecated_uri_calls, name)
      else
      end
      return deprecate(name, ...)
    end
    vim.deprecate = _129_
    local ctx = nil
    local function _131_(c)
      ctx = c
      return nil
    end
    _G.ac.gather(vim.api.nvim_get_current_buf(), "file", nil, _131_)
    local function _132_()
      return (ctx ~= nil)
    end
    vim.wait(100, _132_, 5)
    vim.deprecate = deprecate
    assert(ctx)
    return {outgoing = ctx.entries[1].outgoing, rendered = _G.ac.render(ctx), deprecated_uri_calls = deprecated_uri_calls}
  end
  got = child.lua_func(_127_)
  eq(got.outgoing, {{name = "charge", file = "service.py", line = 1}})
  eq(got.rendered:find("external", 1, true), nil)
  eq(got.deprecated_uri_calls, {})
  return nil
end
T.gather["only workspace callees count toward the cap"] = _125_
local function _133_()
  local function _134_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_134_)
  local got
  local function _135_()
    local uri = vim.lsp.util.make_text_document_params(0).uri
    local symbols = {}
    local items = {}
    for i, name in ipairs({"charge", "place_order"}) do
      local pos = {line = (i - 1), character = 4}
      local range = {start = pos, ["end"] = pos}
      symbols[i] = {name = name, kind = 12, range = range, selectionRange = range}
      items[i] = {name = name, uri = uri, selectionRange = range}
    end
    local cancelled
    local function _136_(method, params)
      if (method == "textDocument/documentSymbol") then
        return symbols
      else
        if (method == "textDocument/prepareCallHierarchy") then
          return {items[(params.position.line + 1)]}
        else
          if ((method == "callHierarchy/incomingCalls") and (params.item.name == "place_order")) then
            return nil
          else
            return {}
          end
        end
      end
    end
    cancelled = _G.mock_hierarchy(_136_)
    _G.ac.limits.file.budget_ms = 25
    local ctx = nil
    local function _140_(c)
      ctx = c
      return nil
    end
    _G.ac.gather(vim.api.nvim_get_current_buf(), "file", nil, _140_)
    local function _141_()
      return (ctx ~= nil)
    end
    vim.wait(300, _141_, 5)
    return {rendered = _G.ac.render(ctx), cancelled = #cancelled}
  end
  got = child.lua_func(_135_)
  eq(got.rendered, "## charge (line 1)\n\n## place_order (line 2) (context incomplete)")
  eq(got.cancelled, 1)
  return nil
end
T.gather["the budget marks only entries with outstanding requests as incomplete"] = _133_
local function _142_()
  local function _143_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_143_)
  local got
  local function _144_()
    local cancelled
    local function _145_()
      return nil
    end
    cancelled = _G.mock_hierarchy(_145_)
    local completed = false
    local cancel
    local function _146_()
      completed = true
      return nil
    end
    cancel = _G.ac.gather(vim.api.nvim_get_current_buf(), "file", nil, _146_)
    cancel()
    cancel()
    return {cancelled, completed}
  end
  got = child.lua_func(_144_)
  eq(got, {{1}, false})
  return nil
end
T.gather["cancellation cancels outstanding requests and suppresses the result"] = _142_
local function _147_()
  skip_without("pyright-langserver")
  local function _148_()
    _G.open_fixture("py", "service.py")
    return nil
  end
  child.lua_func(_148_)
  local got
  local function _149_()
    local function _150_()
      return (#vim.lsp.get_clients({bufnr = 0}) > 0)
    end
    vim.wait(15000, _150_, 20)
    _G.ac.limits.file.budget_ms = 1
    local calls = 0
    local first_ms = nil
    local start = vim.uv.hrtime()
    local function _151_()
      calls = (calls + 1)
      first_ms = (first_ms or ((vim.uv.hrtime() - start) / 1000000))
      return nil
    end
    _G.ac.gather(0, "file", nil, _151_)
    local function _152_()
      return (calls > 0)
    end
    vim.wait(200, _152_, 5)
    vim.wait(3000)
    return {calls = calls, ms = first_ms, attached = #vim.lsp.get_clients({bufnr = 0})}
  end
  got = child.lua_func(_149_)
  eq(got.attached, 1)
  eq(got.calls, 1)
  eq((got.ms < 200), true)
  return nil
end
T.gather["the budget cuts gathering short and calls back exactly once"] = _147_
return T
