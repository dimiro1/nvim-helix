local cache = require('config.annotate.cache')
local context = require('config.annotate.context')
local render = require('config.annotate.render')
local stream = require('config.annotate.stream')

local M = {}

local function backend_path()
  return vim.fn.stdpath('state') .. '/annotate-backend'
end

local function default_backend()
  local configured = vim.g.annotate_backend
  if stream.backends[configured] then return configured end
  local ok, lines = pcall(vim.fn.readfile, backend_path(), '', 1)
  return ok and stream.backends[lines[1]] and lines[1] or 'claude'
end

M.models = vim.tbl_extend('force', { claude = 'sonnet', codex = 'gpt-6-luna' }, vim.g.annotate_models or {})
M.backend = default_backend()

---@type table<integer, vim.SystemObj>
M.jobs = {}

---@class AnnotateBufferState
---@field backend string
---@field model string
---@field key? string the cache entry this buffer's notes were last written to
---@field dirty? boolean completed notes still need to be written
---@field file_done boolean the file notes come from a completed file run or a complete entry

---@type table<integer, AnnotateBufferState>
M.state = {}

local TRACK = vim.api.nvim_create_namespace('annotate_track')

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

---@class AnnotateRun
---@field bufnr integer
---@field backend string
---@field model string
---@field scope 'file'|'deep'|'region'
---@field prompt string
---@field fixed? { start_row: integer, end_row: integer } snapshot rows every note is forced onto
---@field lines string[] the buffer when the run started
---@field changedtick integer the buffer version sent to the model
---@field marks integer[] a TRACK mark per snapshot line, following it through edits
---@field started number
---@field received_note? boolean at least one valid and anchored note arrived
---@field symbols_placed integer
---@field skipped integer
---@field events fun(chunk: string): string[]
---@field notes fun(chunk: string): string[]
---@field cancel_context? fun()
---@field error? string
---@field done? boolean the backend reported a finished result

-- One run per buffer, from the snapshot to process exit.
---@type table<integer, AnnotateRun>
local runs = {}

---@param msg string
local function fail(msg)
  vim.notify('Annotate: ' .. msg, vim.log.levels.ERROR)
end

---@param bufnr integer
---@param rendered? boolean
local function refresh(bufnr, rendered)
  for _, win in ipairs(vim.fn.win_findbuf(bufnr)) do
    render.refresh(win, rendered)
  end
end

---@param bufnr integer
local function persist(bufnr)
  local st = M.state[bufnr]
  if not st or runs[bufnr] or vim.bo[bufnr].modified then
    return
  end
  local key = cache.key(bufnr, st.backend, st.model)
  if key == st.key and not st.dirty then
    return
  end
  local notes = render.notes(bufnr)
  if not st.file_done and #notes == 0 then
    return
  end
  if not cache.write(key, { version = 1, file_done = st.file_done, notes = notes }) then
    return fail('could not write annotation cache')
  end
  if st.key and st.key ~= key then
    cache.delete(st.key)
  end
  st.key, st.dirty = key, nil
end

---@class AnnotateNote
---@field line integer
---@field symbol string
---@field summary string
---@field detail string
---@field scope? 'file'|'deep'
---@field stale? boolean
---@field end_line? integer

---@class AnnotateCacheEntry
---@field version 1
---@field file_done boolean
---@field notes AnnotateNote[]

---@param bufnr integer
---@param backend string
---@param model string
---@param key string
---@param entry? AnnotateCacheEntry
local function restore(bufnr, backend, model, key, entry)
  render.clear(bufnr)
  M.state[bufnr] = { backend = backend, model = model, file_done = entry ~= nil and entry.file_done == true }
  if not entry then
    return
  end
  local count = vim.api.nvim_buf_line_count(bufnr)
  for _, note in ipairs(entry.notes) do
    local valid = type(note) == 'table' and type(note.line) == 'number'
      and type(note.summary) == 'string' and type(note.detail) == 'string'
    if valid and note.line <= count then
      local start = math.max(note.line - 1, 0)
      local finish = type(note.end_line) == 'number' and note.end_line - 1 or start
      render.place(bufnr, note, { start_row = start, end_row = math.max(start, finish) })
    end
  end
  M.state[bufnr].key = key
  render.attach(bufnr)
  refresh(bufnr, true)
end

---@param run AnnotateRun
---@return boolean
local function live(run)
  return runs[run.bufnr] == run and vim.api.nvim_buf_is_loaded(run.bufnr)
end

---@param run AnnotateRun
local function release(run)
  runs[run.bufnr], M.jobs[run.bufnr] = nil, nil
  if vim.api.nvim_buf_is_valid(run.bufnr) then
    for _, id in ipairs(run.marks) do
      vim.api.nvim_buf_del_extmark(run.bufnr, TRACK, id)
    end
  end
end

---@param bufnr integer
local function stop(bufnr)
  local run = runs[bufnr]
  if not run then
    return
  end
  local proc = M.jobs[bufnr]
  release(run)
  if run.cancel_context then
    run.cancel_context()
  end
  if proc and not proc:is_closing() then
    proc:kill('sigterm')
  end
  render.finish(bufnr, false)
  refresh(bufnr)
end

---@param run AnnotateRun
---@param row integer 0-based row in the snapshot
---@return integer|nil row 0-based row in the buffer now
local function track(run, row)
  local id = run.marks[row + 1]
  return id and vim.api.nvim_buf_get_extmark_by_id(run.bufnr, TRACK, id, {})[1]
end

--- The last row of the largest treesitter node that starts on `row`, short of
--- the whole tree.
---@param bufnr integer
---@param row integer
---@return integer|nil
local function node_end(bufnr, row)
  local parser = vim.treesitter.get_parser(bufnr, nil, { error = false })
  if not parser then
    return nil
  end
  parser:parse({ row, row + 1 })
  local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ''
  local col = (line:find('%S') or 1) - 1
  local node = parser:named_node_for_range({ row, col, row, col }, { ignore_injections = true })
  local best
  while node and node:parent() and node:start() == row do
    best = node
    node = node:parent()
  end
  if not best then
    return nil
  end
  local _, _, end_row, end_col = best:range()
  return (end_col == 0 and end_row > row) and end_row - 1 or end_row
end

--- A symbol named like the note beats one that isn't; then the larger wins.
---@param a AnnotateSymbol
---@param b? AnnotateSymbol
---@param name string
---@return boolean
local function fits(a, b, name)
  if not b then
    return true
  end
  if (a.name == name) ~= (b.name == name) then
    return a.name == name
  end
  return a.end_row - a.start_row > b.end_row - b.start_row
end

---@param run AnnotateRun
---@param symbols AnnotateSymbol[]
---@param note AnnotateNote
---@param row integer 0-based anchor row in the snapshot
---@return { start_row: integer, end_row: integer }|nil
local function range_for(run, symbols, note, row)
  if note.line == 0 then
    return { start_row = 0, end_row = 0 }
  end
  local start = track(run, row)
  if not start then
    return nil
  end
  local best
  for _, s in ipairs(symbols) do
    if s.start_row <= row and row <= s.sel_row and fits(s, best, note.symbol) then
      best = s
    end
  end
  local finish = best and track(run, best.end_row) or node_end(run.bufnr, start) or start
  return { start_row = start, end_row = math.max(start, finish) }
end

---@param run AnnotateRun
---@param symbols AnnotateSymbol[]
---@param line string
local function on_note(run, symbols, line)
  local note, why = stream.parse_note(line)
  if not note then
    if why == 'malformed' then
      run.skipped = run.skipped + 1
    end
    return
  end
  if run.scope == 'region' and (run.received_note or note.symbol ~= 'region' or note.line ~= run.fixed.start_row + 1) then
    run.skipped = run.skipped + 1
    return
  end
  local range
  if run.fixed then
    local start, finish = track(run, run.fixed.start_row), track(run, run.fixed.end_row)
    range = start and { start_row = start, end_row = math.max(start, finish or start) }
  else
    local row = render.anchor(run.lines, note)
    range = row and range_for(run, symbols, note, row)
  end
  if not range then
    run.skipped = run.skipped + 1
    return
  end
  note.scope = run.scope == 'file' and 'file' or 'deep'
  if note.line ~= 0 or run.fixed then
    note.line = range.start_row + 1
  end
  run.received_note = true
  note.stale = vim.api.nvim_buf_get_changedtick(run.bufnr) ~= run.changedtick or nil
  if render.place(run.bufnr, note, range, true) and note.line ~= 0 then
    run.symbols_placed = run.symbols_placed + 1
  end
  render.attach(run.bufnr)
  refresh(run.bufnr, true)
end

---@param run AnnotateRun
---@param symbols AnnotateSymbol[]
---@param chunk string
local function on_stdout(run, symbols, chunk)
  local backend = stream.backends[run.backend]
  for _, line in ipairs(run.events(chunk)) do
    local event = backend.parse(line)
    if event and event.error then
      run.error = event.error
    elseif event and event.done then
      run.done = true
    elseif event and event.text then
      for _, note in ipairs(run.notes(event.text)) do
        on_note(run, symbols, note)
      end
    end
  end
end

---@param run AnnotateRun
---@param success boolean
local function complete(run, success)
  release(run)
  local file = run.scope == 'file'
  render.finish(run.bufnr, success, success and file)
  refresh(run.bufnr)

  if success then
    local st = M.state[run.bufnr]
    st.file_done = st.file_done or file
    st.dirty = true
  end
  persist(run.bufnr)
end

---@param run AnnotateRun
---@param symbols AnnotateSymbol[]
---@param out vim.SystemCompleted
local function on_exit(run, symbols, out)
  -- the model's last note often lacks a trailing newline
  on_stdout(run, symbols, '\n')
  for _, note in ipairs(run.notes('\n')) do
    on_note(run, symbols, note)
  end
  local cmd = run.backend
  local problem = run.error
  if not problem then
    if out.code ~= 0 then
      local stderr = vim.split(vim.trim(out.stderr or ''), '\n')
      problem = stderr[#stderr] ~= '' and stderr[#stderr] or ('%s exited with code %d'):format(cmd, out.code)
    elseif out.signal ~= 0 then
      problem = ('%s killed by signal %d'):format(cmd, out.signal)
    elseif not run.done then
      problem = cmd .. ' exited without a result'
    elseif not run.received_note then
      problem = cmd .. ' returned no valid annotations'
    end
  end
  complete(run, not problem)
  if problem then
    return fail(problem)
  end
  local count = run.symbols_placed
  local seconds = math.floor((vim.uv.hrtime() - run.started) / 1e9 + 0.5)
  local msg = ('Annotated %d symbol%s in %ds'):format(count, count == 1 and '' or 's', seconds)
  if run.skipped > 0 then
    msg = msg .. (', skipped %d malformed'):format(run.skipped)
  end
  vim.notify(msg, vim.log.levels.INFO)
end

---@param run AnnotateRun
---@param ctx AnnotateContext
local function spawn(run, ctx)
  local backend = stream.backends[run.backend]
  local cwd = ctx.root
  if backend.isolated then
    local dir, err = vim.uv.fs_mkdtemp(vim.fn.tempname() .. '-annotate-XXXXXX')
    if not dir then
      complete(run, false)
      return fail('could not create Codex working directory: ' .. tostring(err))
    end
    cwd = dir
  end
  local argv = backend.argv(run.model, run.prompt)
  local ok, proc = pcall(vim.system, argv, {
    cwd = cwd,
    stdin = context.input(ctx, run.lines, run.scope == 'region' and run.fixed or nil),
    text = true,
    stdout = function(_, data)
      if data then
        vim.schedule(function()
          if live(run) then
            on_stdout(run, ctx.symbols, data)
          end
        end)
      end
    end,
  }, function(out)
    if backend.isolated then
      vim.uv.fs_rmdir(cwd)
    end
    vim.schedule(function()
      if live(run) then
        on_exit(run, ctx.symbols, out)
      end
    end)
  end)
  if not ok then
    if backend.isolated then
      vim.uv.fs_rmdir(cwd)
    end
    complete(run, false)
    return fail(tostring(proc))
  end
  M.jobs[run.bufnr] = proc
end

---@param bufnr? integer
---@return boolean
function M.busy(bufnr)
  if bufnr == nil then
    return next(runs) ~= nil
  end
  return runs[bufnr == 0 and vim.api.nvim_get_current_buf() or bufnr] ~= nil
end

-- Definitions only: matching on the words "function" or "method" would also
-- take call nodes (Lua function_call, Java method_invocation).
local FUNCTION_NODES = {}
for _, kind in ipairs({
  'function_definition',
  'function_declaration',
  'generator_function_declaration',
  'method_definition',
  'method_declaration',
  'arrow_function',
  'function_expression',
  'function_item',
  'method',
  'function',
}) do
  FUNCTION_NODES[kind] = true
end

---@param bufnr integer
---@param row integer 0-based
---@return { name: string, sel_row: integer, end_row: integer }|nil
local function ts_function(bufnr, row)
  local parser = vim.treesitter.get_parser(bufnr, nil, { error = false })
  if not parser then
    return nil
  end
  parser:parse({ row, row + 1 })
  local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ''
  local col = (line:find('%S') or 1) - 1
  local node = parser:named_node_for_range({ row, col, row, col }, { ignore_injections = true })
  while node do
    local kind = node:type()
    if FUNCTION_NODES[kind] then
      local name = node:field('name')[1]
      local end_row, end_col = select(3, node:range()), select(4, node:range())
      return {
        name = name and vim.treesitter.get_node_text(name, bufnr) or 'function',
        sel_row = node:start(),
        end_row = (end_col == 0 and end_row > node:start()) and end_row - 1 or end_row,
      }
    end
    node = node:parent()
  end
  return nil
end

---@param bufnr integer
---@param scope 'file'|'deep'|'region'
---@param prompt string
---@return AnnotateRun
local function begin(bufnr, scope, prompt)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local st = M.state[bufnr]
  ---@type AnnotateRun
  local run = {
    bufnr = bufnr,
    backend = st.backend,
    model = st.model,
    scope = scope,
    prompt = prompt,
    lines = lines,
    changedtick = vim.api.nvim_buf_get_changedtick(bufnr),
    marks = {},
    started = vim.uv.hrtime(),
    symbols_placed = 0,
    skipped = 0,
    events = stream.splitter(),
    notes = stream.splitter(),
  }
  for i = 1, #lines do
    run.marks[i] = vim.api.nvim_buf_set_extmark(bufnr, TRACK, i - 1, 0, {})
  end
  runs[bufnr] = run
  vim.notify('Annotating ' .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ':t') .. '…', vim.log.levels.INFO)
  return run
end

---@param bufnr integer
---@param scope 'file'|'function'|'region'
---@param opts? { force?: boolean, range?: integer[], row?: integer }
function M.run(bufnr, scope, opts)
  opts = opts or {}
  bufnr = bufnr == 0 and vim.api.nvim_get_current_buf() or bufnr
  if vim.bo[bufnr].buftype ~= '' or vim.api.nvim_buf_get_name(bufnr) == '' then
    return fail('buffer has no file')
  end
  local backend, model = M.backend, M.models[M.backend]
  local key = cache.key(bufnr, backend, model)
  local entry = cache.read(key)
  if scope == 'file' and not opts.force and entry and entry.file_done then
    stop(bufnr)
    restore(bufnr, backend, model, key, entry)
    return vim.notify('Annotations restored from cache', vim.log.levels.INFO)
  end
  if vim.fn.executable(backend) == 0 then
    return fail(backend .. ' not found on PATH')
  end

  stop(bufnr)
  local st = M.state[bufnr]
  if not st or st.backend ~= backend or st.model ~= model then
    restore(bufnr, backend, model, key, entry)
  end

  if scope == 'file' then
    local run = begin(bufnr, 'file', context.prompt('file'))
    run.cancel_context = context.gather(bufnr, 'file', nil, function(ctx)
      if live(run) then
        spawn(run, ctx)
      end
    end)
    return
  end

  if scope == 'region' then
    local first, last = opts.range[1], opts.range[2]
    local run = begin(bufnr, 'region', context.prompt('region', { line = first, end_line = last }))
    run.fixed = { start_row = first - 1, end_row = last - 1 }
    run.cancel_context = context.gather(bufnr, 'region', nil, function(ctx)
      if live(run) then
        spawn(run, ctx)
      end
    end)
    return
  end

  local win = vim.fn.bufwinid(bufnr)
  local row = opts.row or vim.api.nvim_win_get_cursor(win ~= -1 and win or 0)[1] - 1
  local run = begin(bufnr, 'deep', '')
  run.cancel_context = context.gather(bufnr, 'deep', row, function(ctx)
    if not live(run) then
      return
    end
    local symbol = context.enclosing(ctx.symbols, row) or ts_function(bufnr, row)
    if not symbol then
      complete(run, false)
      return fail('no function under cursor')
    end
    run.fixed = { start_row = symbol.sel_row, end_row = symbol.end_row }
    run.prompt = context.prompt('deep', { symbol = symbol.name, line = symbol.sel_row + 1, end_line = symbol.end_row + 1 })
    spawn(run, ctx)
  end)
end

---@param bufnr integer
function M.clear(bufnr)
  bufnr = bufnr == 0 and vim.api.nvim_get_current_buf() or bufnr
  stop(bufnr)
  render.clear(bufnr)
  local st = M.state[bufnr]
  if st and st.key then
    cache.delete(st.key)
  end
  M.state[bufnr] = nil
end

function M.setup()
  vim.api.nvim_create_user_command('Annotate', function(cmd)
    local bufnr = vim.api.nvim_get_current_buf()
    if cmd.args ~= '' and cmd.args ~= 'function' and cmd.args ~= 'clear' then
      return fail('unknown argument ' .. cmd.args)
    end
    if cmd.args == 'clear' then
      return M.clear(bufnr)
    end
    if cmd.range > 0 then
      return M.run(bufnr, 'region', { force = cmd.bang, range = { cmd.line1, cmd.line2 } })
    end
    M.run(bufnr, cmd.args == 'function' and 'function' or 'file', { force = cmd.bang })
  end, {
    nargs = '?',
    bang = true,
    range = true,
    complete = function(arglead)
      return vim.tbl_filter(function(arg)
        return vim.startswith(arg, arglead)
      end, { 'function', 'clear' })
    end,
    desc = 'Annotate the file, the function under the cursor or a range',
  })

  vim.api.nvim_create_user_command('AnnotateBackend', function(cmd)
    local backend = cmd.args ~= '' and cmd.args or M.backend
    if not stream.backends[backend] then
      return fail('unknown backend ' .. backend)
    end
    if cmd.bang then
      local ok, result = pcall(function()
        local path = backend_path()
        vim.fs.mkdir(vim.fs.dirname(path), { parents = true })
        return vim.fn.writefile({ backend }, path)
      end)
      if not ok or result ~= 0 then
        return fail('could not save the default backend')
      end
    end
    M.backend = backend
    local action = cmd.bang and 'Saved annotation backend' or 'Annotation backend'
    vim.notify(('%s: %s (%s)'):format(action, backend, M.models[backend]), vim.log.levels.INFO)
  end, {
    nargs = '?',
    bang = true,
    complete = function(arglead)
      return vim.tbl_filter(function(name)
        return vim.startswith(name, arglead)
      end, vim.fn.sort(vim.tbl_keys(stream.backends)))
    end,
    desc = 'Show, select, or save the annotation backend',
  })

  -- Forget in-memory notes on unload or reread without deleting the cache.
  local function unload(buf)
    if runs[buf] or render.state[buf] then
      stop(buf)
      render.clear(buf)
    end
    M.state[buf] = nil
  end

  local function restore_cached(buf)
    if vim.bo[buf].buftype ~= '' or vim.api.nvim_buf_get_name(buf) == '' then
      return
    end
    local backend, model = M.backend, M.models[M.backend]
    local key = cache.key(buf, backend, model)
    local entry = cache.read(key)
    if entry then
      restore(buf, backend, model, key, entry)
    end
  end

  require('config.autocmds').annotate(render, unload, restore_cached, persist)
end

return M
