local cache = require('config.annotate_cache')

local M = {}

-- TODO(neovim-0.13): Drop the legacy URI fallback here and in the annotation context test once 0.13 is the minimum.
local uri_to_fname = vim.uri and vim.uri.to_fname or vim.uri_to_fname

---@class AnnotateRef
---@field name string
---@field file string relative to the workspace root
---@field line integer 1-based
---@field text? string[] snippet lines; set only on chain roots and references
---@field text_line? integer 1-based line number of `text[1]`; defaults to `line`
---@field references? AnnotateRef[] places that reference this root; set only on chain roots

---@class AnnotateSymbol
---@field name string
---@field kind integer
---@field start_row integer 0-based
---@field sel_row integer 0-based
---@field sel_col integer 0-based column of the name
---@field end_row integer 0-based

---@class AnnotateEntry
---@field symbol string
---@field line integer
---@field incoming AnnotateRef[][] each path runs from the nearest caller up to the root
---@field outgoing AnnotateRef[]
---@field references AnnotateRef[] references to the entry's own symbol (servers without a call hierarchy)
---@field incomplete? boolean the LSP budget expired before this symbol's requests finished

---@class AnnotateContext
---@field root string
---@field file string
---@field symbols AnnotateSymbol[]
---@field entries AnnotateEntry[]
---@field incomplete? boolean the LSP budget expired

---@param ref AnnotateRef
---@return string
local function loc(ref)
  return ('%s (%s:%d)'):format(ref.name, ref.file, ref.line)
end

---@param ref AnnotateRef
---@param out string[]
local function snippet(ref, out)
  for i, text in ipairs(ref.text or {}) do
    out[#out + 1] = ('  %s:%d | %s'):format(ref.file, (ref.text_line or ref.line) + i - 1, text)
  end
end

---@param label string
---@param refs AnnotateRef[]
---@param out string[]
local function referenced(label, refs, out)
  local places = vim.tbl_map(function(ref)
    return ('%s:%d'):format(ref.file, ref.line)
  end, refs)
  out[#out + 1] = label .. 'referenced at: ' .. table.concat(places, ', ')
  for _, ref in ipairs(refs) do
    snippet(ref, out)
  end
end

---@param entry AnnotateEntry
---@return string
local function render_entry(entry)
  local heading = ('## %s (line %d)'):format(entry.symbol, entry.line)
  local out = { heading .. (entry.incomplete and ' (context incomplete)' or '') }
  for _, path in ipairs(entry.incoming) do
    local parts = {}
    for _, ref in ipairs(path) do
      parts[#parts + 1] = loc(ref)
    end
    out[#out + 1] = 'called by: ' .. table.concat(parts, ' ← ')
    local root = path[#path]
    if root then
      snippet(root, out)
      if root.references and #root.references > 0 then
        referenced(root.name .. ' ', root.references, out)
      end
    end
  end
  if #entry.outgoing > 0 then
    out[#out + 1] = 'calls: ' .. table.concat(vim.tbl_map(loc, entry.outgoing), ', ')
  end
  if #entry.references > 0 then
    referenced('', entry.references, out)
  end
  return table.concat(out, '\n')
end

---@param ctx AnnotateContext
---@return string
function M.render(ctx)
  if #ctx.entries == 0 then
    return ctx.incomplete and '(context incomplete)' or '(no LSP context available)'
  end
  return table.concat(vim.tbl_map(render_entry, ctx.entries), '\n\n')
end

---@param lines string[]
---@param first? integer 1-based inclusive
---@param last? integer 1-based inclusive
---@return string
function M.numbered(lines, first, last)
  local out = {}
  for i = first or 1, last or #lines do
    out[#out + 1] = ('%5d| %s'):format(i, lines[i])
  end
  return table.concat(out, '\n')
end

local OUTPUT = [[
Output format: output only JSON Lines, one JSON object per line, with no prose, no markdown and no code fences. Each object has exactly these keys:
{"line": <integer>, "symbol": "<name>", "summary": "<at most 80 characters>", "detail": "<2-5 sentences>"}]]

local COMMON = [[
You annotate source code for an experienced engineer reading an unfamiliar codebase. Do not explain basics or restate what the code says.

You receive "# Context" (LSP call-hierarchy and reference data for the file's symbols) followed by "# Source" (the file, with line numbers shown as "  N| code").

What to write, in priority order:
1. Connections first: who calls this symbol, what it calls, and the end-user route that reaches it when the context allows it, written like `POST /orders → OrdersController.create → here`.
2. Idioms only when non-obvious: explain JS/TS and Python idioms (decorators, closures, generators, metaclasses, promise chains, type tricks) only when a competent reader could be tripped up.
3. Logic only for genuinely complex functions: a short walkthrough of the steps, never a line-by-line narration.

Honesty: state a connection as fact only when the supplied context backs it. Prefix any connection the context does not back with "likely" (for example "likely called from the HTTP layer"). Never invent callers, routes or callees.

Skip trivial symbols (plain getters, constants, imports, boilerplate). Keep every note short: no walls of text.

]] .. OUTPUT .. [[

"line" is the 1-based line number of the symbol's first line, taken from the numbers shown in the numbered source, not from the context text.]]

local REGION_RULES = [[
Explain the selected lines %d-%d for an experienced engineer. Focus on the behavior, purpose, and important constraints of this excerpt. Base the explanation on the supplied lines and leave out surrounding code and unsupported caller or route claims.
Emit exactly one note with "line": %d and "symbol": "region".

]] .. OUTPUT

local FILE_RULES = [[


First emit an overview note for the whole file with line 0 and "symbol" set to the file name: what the file is for and where it sits in the application. Then emit selected symbol notes in file order. Aim for roughly one symbol note per 20–30 lines across the file. Write fewer when the source has little that needs explanation.
Skip a symbol when its note would restate its name, body or signature. Omit filler such as "pure function, exposed for tests" and only mention test exposure if it explains a non-obvious design decision.]]

---@param mode 'file'|'deep'|'region'
---@param target? { symbol?: string, line: integer, end_line: integer }
---@return string
function M.prompt(mode, target)
  local head = ('Prompt version %d.\n\n'):format(cache.PROMPT_VERSION)
  if mode == 'region' and target then
    return head .. REGION_RULES:format(target.line, target.end_line, target.line)
  end
  if mode == 'deep' and target then
    return head
      .. COMMON
      .. ([[


Deep mode: emit exactly one note, for `%s` (lines %d-%d), with "line": %d. Do not emit an overview or any other note. Its "detail" holds the full route trace, from the end-user entry point down to this symbol, followed by a walkthrough of its logic, in up to 8 sentences. Ignore the 2-5 sentence limit above.]]):format(
        target.symbol,
        target.line,
        target.end_line,
        target.line
      )
  end
  return head .. COMMON .. FILE_RULES
end

---@param ctx AnnotateContext
---@param lines string[]
---@param selection? { start_row: integer, end_row: integer } 0-based inclusive
---@return string
function M.input(ctx, lines, selection)
  if selection then
    return '# Selected source: ' .. ctx.file .. '\n' .. M.numbered(lines, selection.start_row + 1, selection.end_row + 1)
  end
  return '# Context\n' .. M.render(ctx) .. '\n\n# Source: ' .. ctx.file .. '\n' .. M.numbered(lines)
end

M.limits = {
  file = { depth_in = 3, depth_out = 1, callers = 5, callees = 10, symbols = 40, budget_ms = 1500 },
  deep = { depth_in = 5, depth_out = 1, callers = 5, callees = 10, symbols = 1, budget_ms = 3000 },
}

local CALLABLE = { [6] = true, [9] = true, [12] = true }
local NESTED = { [5] = true, [6] = true, [9] = true, [12] = true }
local TOP_LEVEL = { [13] = true, [14] = true }
local ROOT_REFERENCES = 3
local FALLBACK_REFERENCES = 10

---@param result? lsp.DocumentSymbol[]
---@return AnnotateSymbol[]
function M.flatten(result)
  local out = {}
  local function walk(list, top)
    for _, s in ipairs(list or {}) do
      if NESTED[s.kind] or (top and TOP_LEVEL[s.kind]) then
        out[#out + 1] = {
          name = s.name,
          kind = s.kind,
          start_row = s.range.start.line,
          sel_row = s.selectionRange.start.line,
          sel_col = s.selectionRange.start.character,
          end_row = s.range['end'].line,
        }
      end
      walk(s.children, false)
    end
  end
  walk(result, true)
  return out
end

---@param symbols AnnotateSymbol[]
---@param row integer 0-based
---@return AnnotateSymbol|nil
function M.enclosing(symbols, row)
  local best
  for _, s in ipairs(symbols) do
    if CALLABLE[s.kind] and s.start_row <= row and row <= s.end_row then
      if not best or s.end_row - s.start_row <= best.end_row - best.start_row then
        best = s
      end
    end
  end
  return best
end

---@param bufnr integer
---@param method string
---@return vim.lsp.Client|nil
local function client_for(bufnr, method)
  return vim.lsp.get_clients({ bufnr = bufnr, method = method })[1]
end

---@param bufnr integer
---@param cb fun(symbols: AnnotateSymbol[])
function M.symbols(bufnr, cb)
  local client = client_for(bufnr, 'textDocument/documentSymbol')
  if not client then
    return cb({})
  end
  client:request('textDocument/documentSymbol', { textDocument = vim.lsp.util.make_text_document_params(bufnr) }, function(err, result)
    cb(err and {} or M.flatten(result))
  end, bufnr)
end

-- tsserver answers references only inside documents the client has open,
-- so gather opens a root's file itself when no buffer holds it. The count
-- per client and URI spans overlapping runs: closing on one run's finish
-- would pull the document out from under the other run, and closing a
-- document the user opened meanwhile would drop it from the server.
---@type table<integer, table<string, integer>>
local borrowed = {}

---@param client vim.lsp.Client
---@param uri string
---@return boolean
local function buffer_holds(client, uri)
  local fname = uri_to_fname(uri)
  local real = vim.uv.fs_realpath(fname) or fname
  for b in pairs(client.attached_buffers) do
    local name = vim.api.nvim_buf_get_name(b)
    if (vim.uv.fs_realpath(name) or name) == real then
      return true
    end
  end
  return false
end

---@param client vim.lsp.Client
---@param uri string
---@param text string
---@return boolean borrowed whether the caller must call give_back
local function borrow(client, uri, text)
  local counts = borrowed[client.id] or {}
  borrowed[client.id] = counts
  if counts[uri] then
    counts[uri] = counts[uri] + 1
    return true
  end
  if buffer_holds(client, uri) then
    return false
  end
  counts[uri] = 1
  client:notify('textDocument/didOpen', {
    textDocument = {
      uri = uri,
      languageId = vim.filetype.match({ filename = uri_to_fname(uri) }) or '',
      version = 0,
      text = text,
    },
  })
  return true
end

---@param client vim.lsp.Client
---@param uri string
local function give_back(client, uri)
  local counts = borrowed[client.id]
  counts[uri] = counts[uri] - 1
  if counts[uri] > 0 then
    return
  end
  counts[uri] = nil
  -- the user opened the file mid-run: Neovim's didOpen already reached the
  -- server, so the document is theirs now and must stay open
  if not buffer_holds(client, uri) then
    client:notify('textDocument/didClose', { textDocument = { uri = uri } })
  end
end

---@param bufnr integer
---@param client? vim.lsp.Client
---@return string
local function workspace_root(bufnr, client)
  local root = vim.fs.root(bufnr, '.git') or (client and client.root_dir) or vim.fn.getcwd()
  return vim.uv.fs_realpath(root) or root
end

---@param bufnr integer
---@param mode 'file'|'deep'|'region'
---@param target_row? integer 0-based
---@param cb fun(ctx: AnnotateContext)
---@return (fun())? cancel
function M.gather(bufnr, mode, target_row, cb)
  local client = mode ~= 'region' and client_for(bufnr, 'textDocument/documentSymbol') or nil
  local root = workspace_root(bufnr, client)
  local function realpath(fname)
    return vim.uv.fs_realpath(fname) or fname
  end
  local function relative(fname)
    local real = realpath(fname)
    return vim.fs.relpath(root, real) or real
  end
  ---@type AnnotateContext
  local ctx = { root = root, file = relative(vim.api.nvim_buf_get_name(bufnr)), symbols = {}, entries = {} }
  if not client then
    vim.schedule(function()
      cb(ctx)
    end)
    return
  end

  local limits = M.limits[mode]
  local done, pending, in_flight, opened = false, 0, {}, {}
  local timer
  ---@type { symbol: AnnotateSymbol, outgoing: AnnotateRef[], references: AnnotateRef[], callers: table[], roots: table<string, AnnotateRef[]> }[]
  local states = {}

  local function finish(timed_out, cancelled)
    if done then
      return
    end
    done = true
    ctx.incomplete = timed_out
    if timer and not timer:is_closing() then
      timer:close()
    end
    local incomplete = {}
    for id, owner in pairs(in_flight) do
      if owner ~= true then
        incomplete[owner] = true
      end
      client:cancel_request(id)
    end
    for uri in pairs(opened) do
      give_back(client, uri)
    end
    if cancelled then
      return
    end
    for _, st in ipairs(states) do
      local incoming = {}
      for _, node in ipairs(st.callers) do
        if node.leaf then
          local path = {}
          local n = node
          while n do
            table.insert(path, 1, n.ref)
            n = n.parent
          end
          incoming[#incoming + 1] = path
        end
      end
      ctx.entries[#ctx.entries + 1] = {
        symbol = st.symbol.name,
        line = st.symbol.sel_row + 1,
        incoming = incoming,
        outgoing = st.outgoing,
        references = st.references,
        incomplete = incomplete[st],
      }
    end
    cb(ctx)
  end

  local function request(st, method, params, handler)
    if done then
      return
    end
    local id
    pending = pending + 1
    local ok, req_id = client:request(method, params, function(err, result)
      if id then
        in_flight[id] = nil
      end
      if done then
        return
      end
      pending = pending - 1
      if not err then
        handler(result or {})
      end
      if pending == 0 then
        finish()
      end
    end, bufnr)
    if ok and req_id then
      id = req_id
      in_flight[id] = st or true
    else
      pending = pending - 1
    end
  end

  local files = {}
  local function file_lines(fname)
    if not files[fname] then
      local buf = vim.fn.bufnr(fname)
      if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
        files[fname] = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      elseif vim.fn.filereadable(fname) == 1 then
        files[fname] = vim.fn.readfile(fname)
      else
        files[fname] = {}
      end
    end
    return files[fname]
  end

  ---@param uri string
  ---@param first integer 0-based
  ---@param last integer 0-based, inclusive
  local function slice(uri, first, last)
    local lines = file_lines(uri_to_fname(uri))
    return vim.list_slice(lines, math.max(1, first + 1), math.min(#lines, last + 1))
  end

  ---@param name string
  ---@param loc lsp.Location
  ---@return AnnotateRef
  local function reference(name, loc)
    local row = loc.range.start.line
    return {
      name = name,
      file = relative(uri_to_fname(loc.uri)),
      line = row + 1,
      text = slice(loc.uri, row, row),
      text_line = row + 1,
    }
  end

  ---@param uri string
  local function ensure_open(uri)
    if not opened[uri] then
      local text = table.concat(file_lines(uri_to_fname(uri)), '\n') .. '\n'
      opened[uri] = borrow(client, uri, text) or nil
    end
  end

  local function references(st, uri, pos, cap, name, into)
    ensure_open(uri)
    request(st, 'textDocument/references', {
      textDocument = { uri = uri },
      position = pos,
      context = { includeDeclaration = false },
    }, function(locs)
      for i = 1, math.min(cap, #locs) do
        into[#into + 1] = reference(name, locs[i])
      end
    end)
  end

  local function walk_incoming(st, item, parent, level, per_level)
    request(st, 'callHierarchy/incomingCalls', { item = item }, function(calls)
      if #calls == 0 then
        if parent then
          local row = item.selectionRange.start.line
          parent.ref.text_line = math.max(1, row - 3 + 1)
          parent.ref.text = slice(item.uri, row - 3, row + 1)
          local key = item.uri .. ':' .. row
          if not st.roots[key] then
            st.roots[key] = {}
            references(st, item.uri, item.selectionRange.start, ROOT_REFERENCES, item.name, st.roots[key])
          end
          parent.ref.references = st.roots[key]
        end
        return
      end
      if level > limits.depth_in then
        return
      end
      for _, call in ipairs(calls) do
        per_level[level] = per_level[level] or 0
        if per_level[level] >= limits.callers then
          break
        end
        per_level[level] = per_level[level] + 1
        local from = call.from
        local node = {
          parent = parent,
          leaf = true,
          ref = {
            name = from.name,
            file = relative(uri_to_fname(from.uri)),
            line = from.selectionRange.start.line + 1,
          },
        }
        if parent then
          parent.leaf = false
        end
        st.callers[#st.callers + 1] = node
        walk_incoming(st, from, node, level + 1, per_level)
      end
    end)
  end

  local hierarchy = client:supports_method('textDocument/prepareCallHierarchy', bufnr)
  local uri = vim.lsp.util.make_text_document_params(bufnr).uri

  local function gather_symbol(symbol)
    local st = { symbol = symbol, outgoing = {}, references = {}, callers = {}, roots = {} }
    states[#states + 1] = st
    local pos = { line = symbol.sel_row, character = symbol.sel_col }
    if not hierarchy then
      references(st, uri, pos, FALLBACK_REFERENCES, symbol.name, st.references)
      return
    end
    request(st, 'textDocument/prepareCallHierarchy', { textDocument = { uri = uri }, position = pos }, function(items)
      local item = items[1]
      if not item then
        return
      end
      walk_incoming(st, item, nil, 1, {})
      request(st, 'callHierarchy/outgoingCalls', { item = item }, function(calls)
        for _, call in ipairs(calls) do
          if #st.outgoing >= limits.callees then
            break
          end
          local to = call.to
          if vim.startswith(to.uri, 'file:') then
            local file = vim.fs.relpath(root, realpath(uri_to_fname(to.uri)))
            if file then
              st.outgoing[#st.outgoing + 1] = {
                name = to.name,
                file = file,
                line = to.selectionRange.start.line + 1,
              }
            end
          end
        end
      end)
    end)
  end

  timer = vim.defer_fn(function()
    finish(true)
  end, limits.budget_ms)
  request(nil, 'textDocument/documentSymbol', { textDocument = { uri = uri } }, function(result)
    ctx.symbols = M.flatten(result)
    if mode == 'deep' then
      local symbol = target_row and M.enclosing(ctx.symbols, target_row)
      if symbol then
        gather_symbol(symbol)
      end
      return
    end
    local taken = 0
    for _, symbol in ipairs(ctx.symbols) do
      if CALLABLE[symbol.kind] and taken < limits.symbols then
        taken = taken + 1
        gather_symbol(symbol)
      end
    end
  end)
  if pending == 0 then
    finish()
  end
  return function()
    finish(nil, true)
  end
end

return M
