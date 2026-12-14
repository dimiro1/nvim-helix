-- Generated from fnl/config/annotate/context.fnl by make fennel. Edit the Fennel source.
local _local_1_ = require("config.annotate.path")
local canonical = _local_1_.canonical
local prompts = require("config.annotate.prompt")
local kind = vim.lsp.protocol.SymbolKind
local limits = {file = {depth_in = 3, depth_out = 1, callers = 5, callees = 10, symbols = 40, budget_ms = 1500}, deep = {depth_in = 5, depth_out = 1, callers = 5, callees = 10, symbols = 1, budget_ms = 3000}}
local function callable_3f(k)
  return ((k == kind.Method) or (k == kind.Constructor) or (k == kind.Function))
end
local function flatten(result)
  local out = {}
  local function walk(items, top_3f)
    for _, s in ipairs((items or {})) do
      if (callable_3f(s.kind) or (s.kind == kind.Class) or (top_3f and ((s.kind == kind.Variable) or (s.kind == kind.Constant)))) then
        table.insert(out, {name = s.name, kind = s.kind, start_row = s.range.start.line, end_row = s.range["end"].line, sel_row = s.selectionRange.start.line, sel_col = s.selectionRange.start.character})
      else
      end
      if s.children then
        walk(s.children, false)
      else
      end
    end
    return nil
  end
  walk(result, true)
  return out
end
local function enclosing(symbols, row)
  local best = nil
  for _, s in ipairs(symbols) do
    if (callable_3f(s.kind) and ((s.start_row <= row) and (row <= s.end_row)) and (not best or ((s.end_row - s.start_row) <= (best.end_row - best.start_row)))) then
      best = s
    else
      best = best
    end
  end
  return best
end
local function symbol_client(buf)
  return vim.lsp.get_clients({bufnr = buf, method = "textDocument/documentSymbol"})[1]
end
local function symbols(buf, callback)
  local client = symbol_client(buf)
  if not client then
    return callback({})
  else
    local params = {textDocument = vim.lsp.util.make_text_document_params(buf)}
    local answer
    local function _5_(err, result)
      local function _6_()
        if err then
          return {}
        else
          return flatten(result)
        end
      end
      return callback(_6_())
    end
    answer = _5_
    if not client:request("textDocument/documentSymbol", params, answer, buf) then
      return callback({})
    else
      return nil
    end
  end
end
local function requests(client, buf, budget, complete)
  local active = {}
  local pending = 0
  local done_3f = false
  local timer = nil
  local function finish(reason)
    if not done_3f then
      done_3f = true
      if (timer and not timer:is_closing()) then
        timer:close()
      else
      end
      local incomplete = {}
      for id, owner in pairs(active) do
        if (owner ~= true) then
          incomplete[owner] = true
        else
        end
        client:cancel_request(id)
      end
      return complete(reason, incomplete)
    else
      return nil
    end
  end
  local function request(owner, method, params, handler)
    if not done_3f then
      local id = nil
      local answered_3f = false
      pending = (pending + 1)
      local function answer(err, result)
        if not (done_3f or answered_3f) then
          answered_3f = true
          if id then
            active[id] = nil
          else
          end
          if not err then
            handler((result or {}))
          else
          end
          pending = (pending - 1)
          if (pending == 0) then
            return finish(nil)
          else
            return nil
          end
        else
          return nil
        end
      end
      local ok, request_id = client:request(method, params, answer, buf)
      if not answered_3f then
        if (ok and request_id) then
          id = request_id
          active[id] = (owner or true)
          return nil
        else
          return answer("rejected", nil)
        end
      else
        return nil
      end
    else
      return nil
    end
  end
  local function _19_()
    return finish("timeout")
  end
  timer = vim.defer_fn(_19_, budget)
  local function _20_()
    return finish("cancel")
  end
  return request, _20_
end
local function caller_path(leaf)
  local path = {}
  local node = leaf
  while node do
    table.insert(path, 1, node.ref)
    node = node.parent
  end
  return path
end
local function entry(state, incomplete)
  local _21_
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, node in ipairs(state.callers) do
      local val_28_
      if node.leaf then
        val_28_ = caller_path(node)
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    _21_ = tbl_26_
  end
  return {symbol = state.symbol.name, line = (state.symbol.sel_row + 1), incoming = _21_, outgoing = state.outgoing, references = state.references, incomplete = incomplete[state]}
end
local function gather_calls(client, buf, ctx, mode, target_row, callback)
  local documents = require("config.annotate.documents")
  local settings = limits[mode]
  local states = {}
  local docs = documents.for_run(client, ctx.root)
  local hierarchy_3f = client:supports_method("textDocument/prepareCallHierarchy", buf)
  local document = vim.lsp.util.make_text_document_params(buf)
  local function complete(reason, incomplete)
    docs.close()
    if (reason ~= "cancel") then
      if (reason == "timeout") then
        ctx.incomplete = true
      else
      end
      do
        local tbl_26_ = {}
        local i_27_ = 0
        for _, state in ipairs(states) do
          local val_28_ = entry(state, incomplete)
          if (nil ~= val_28_) then
            i_27_ = (i_27_ + 1)
            tbl_26_[i_27_] = val_28_
          else
          end
        end
        ctx.entries = tbl_26_
      end
      return callback(ctx)
    else
      return nil
    end
  end
  local request, cancel = requests(client, buf, settings.budget_ms, complete)
  local function references(state, uri, position, cap, name, into)
    docs.ensure_open(uri)
    local function _27_(locations)
      for i, loc in ipairs(locations) do
        if (i > cap) then break end
        local row = loc.range.start.line
        table.insert(into, {name = name, file = docs.relative(loc.uri), line = (row + 1), text = docs.slice(loc.uri, row, row), text_line = (row + 1)})
      end
      return nil
    end
    return request(state, "textDocument/references", {textDocument = {uri = uri}, position = position, context = {includeDeclaration = false}}, _27_)
  end
  local function root_context(state, item, ref)
    local position = item.selectionRange.start
    local row = position.line
    local key = (item.uri .. ":" .. row)
    ref.text_line = math.max(1, (row - 2))
    ref.text = docs.slice(item.uri, (row - 3), (row + 1))
    if not state.roots[key] then
      state.roots[key] = {}
      references(state, item.uri, position, 3, item.name, state.roots[key])
    else
    end
    ref.references = state.roots[key]
    return nil
  end
  local function incoming(state, item, parent, level, counts)
    local function _29_(calls)
      if (#calls == 0) then
        if parent then
          return root_context(state, item, parent.ref)
        else
          return nil
        end
      elseif (level <= settings.depth_in) then
        for _, _31_ in ipairs(calls) do
          local from = _31_.from
          if ((counts[level] or 0) >= settings.callers) then break end
          counts[level] = ((counts[level] or 0) + 1)
          local ref = {name = from.name, file = docs.relative(from.uri), line = (from.selectionRange.start.line + 1)}
          local node = {parent = parent, leaf = true, ref = ref}
          if parent then
            parent.leaf = false
          else
          end
          table.insert(state.callers, node)
          incoming(state, from, node, (level + 1), counts)
        end
        return nil
      else
        return nil
      end
    end
    return request(state, "callHierarchy/incomingCalls", {item = item}, _29_)
  end
  local function outgoing(state, item)
    local function _34_(calls)
      for _, _35_ in ipairs(calls) do
        local to = _35_.to
        if (#state.outgoing >= settings.callees) then break end
        local file = docs.inside(to.uri)
        if file then
          table.insert(state.outgoing, {name = to.name, file = file, line = (to.selectionRange.start.line + 1)})
        else
        end
      end
      return nil
    end
    return request(state, "callHierarchy/outgoingCalls", {item = item}, _34_)
  end
  local function gather_symbol(symbol)
    local state = {symbol = symbol, outgoing = {}, references = {}, callers = {}, roots = {}}
    table.insert(states, state)
    local position = {line = symbol.sel_row, character = symbol.sel_col}
    if hierarchy_3f then
      local function _38_(_37_)
        local item = _37_[1]
        if item then
          incoming(state, item, nil, 1, {})
          return outgoing(state, item)
        else
          return nil
        end
      end
      return request(state, "textDocument/prepareCallHierarchy", {textDocument = document, position = position}, _38_)
    else
      return references(state, document.uri, position, 10, symbol.name, state.references)
    end
  end
  local function _41_(result)
    ctx.symbols = flatten(result)
    if (mode == "deep") then
      local symbol = (target_row and enclosing(ctx.symbols, target_row))
      if symbol then
        return gather_symbol(symbol)
      else
        return nil
      end
    else
      for _, symbol in ipairs(ctx.symbols) do
        if (#states >= settings.symbols) then break end
        if callable_3f(symbol.kind) then
          gather_symbol(symbol)
        else
        end
      end
      return nil
    end
  end
  request(nil, "textDocument/documentSymbol", {textDocument = document}, _41_)
  return cancel
end
local function gather(handle, mode, target_row, callback)
  local buf
  if (handle == 0) then
    buf = vim.api.nvim_get_current_buf()
  else
    buf = handle
  end
  local client = ((mode ~= "region") and symbol_client(buf))
  local root = canonical((vim.fs.root(buf, ".git") or (client and client.root_dir) or vim.fn.getcwd()))
  local path = canonical(vim.api.nvim_buf_get_name(buf))
  local ctx = {root = root, file = (vim.fs.relpath(root, path) or path), symbols = {}, entries = {}}
  if client then
    return gather_calls(client, buf, ctx, mode, target_row, callback)
  else
    local cancelled_3f = false
    local function _46_()
      if not cancelled_3f then
        return callback(ctx)
      else
        return nil
      end
    end
    vim.schedule(_46_)
    local function _48_()
      cancelled_3f = true
      return nil
    end
    return _48_
  end
end
return {limits = limits, flatten = flatten, enclosing = enclosing, symbols = symbols, gather = gather, render = prompts.render, numbered = prompts.numbered, prompt = prompts.prompt, input = prompts.input}
