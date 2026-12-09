local cache = require('config.annotate_cache')
local context = require('config.annotate_context')
local render = require('config.annotate_render')
local stream = require('config.annotate_stream')

local M = {}

M.model = 'sonnet'
--- A key into annotate_stream.backends.
M.backend = 'claude'

---@type table<integer, table<string, vim.SystemObj>>
M.jobs = {}

---@class AnnotateBufferState
---@field key? string the cache entry this buffer's notes were last written to
---@field cacheable boolean the completed notes can be persisted now
---@field failed_refresh? number time a failed file run left a complete cache entry in place
---@field file_done boolean the file notes come from a completed file run or a complete entry

---@type table<integer, AnnotateBufferState>
M.state = {}

local TRACK = vim.api.nvim_create_namespace('annotate_track')

---@class AnnotateRun
---@field bufnr integer
---@field key string
---@field scope 'file'|'deep'
---@field prompt string
---@field fixed? { start_row: integer, end_row: integer } snapshot rows every note is forced onto
---@field lines string[] the buffer when the run started
---@field marks integer[] a TRACK mark per snapshot line, following it through edits
---@field started number
---@field placed table<integer, true> note marks produced by the run
---@field symbols_placed integer
---@field skipped integer
---@field events fun(chunk: string): string[]
---@field notes fun(chunk: string): string[]
---@field proc? vim.SystemObj
---@field error? string
---@field done? boolean the backend reported a finished result

-- Every run in flight, from the snapshot through context gathering to the
-- process exit; M.jobs holds only the spawned processes.
---@type table<integer, table<string, AnnotateRun>>
local runs = {}

---@return string
local function program()
  return stream.backends[M.backend].argv(M.model, '')[1]
end

---@param msg string
local function fail(msg)
  vim.notify('Annotate: ' .. msg, vim.log.levels.ERROR)
end

---@param bufnr integer
---@return AnnotateBufferState
local function status(bufnr)
  M.state[bufnr] = M.state[bufnr] or { cacheable = false, file_done = false }
  return M.state[bufnr]
end

--- Writes the buffer's note set under its current content and drops the
--- entry it replaces.
---@param bufnr integer
---@param notes AnnotateNote[]
local function persist(bufnr, notes)
  local st = status(bufnr)
  local key = cache.key(M.model, cache.content(bufnr))
  cache.write(key, { version = 1, file_done = st.file_done, notes = notes })
  if st.key and st.key ~= key then
    cache.delete(st.key)
  end
  st.key = key
end

---@param bufnr integer
local function save_completed(bufnr)
  local st = status(bufnr)
  local notes = render.notes(bufnr, true)
  st.cacheable = runs[bufnr] == nil and not st.failed_refresh and (st.file_done or #notes > 0)
  if st.cacheable and not vim.bo[bufnr].modified then
    persist(bufnr, notes)
  end
end

---@param bufnr integer
---@param key string
---@param entry AnnotateCacheEntry
local function restore(bufnr, key, entry)
  render.clear(bufnr)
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
  render.attach(bufnr)
  for _, win in ipairs(vim.fn.win_findbuf(bufnr)) do
    render.refresh(win, true)
  end
  local st = status(bufnr)
  st.key, st.failed_refresh, st.file_done = key, nil, entry.file_done == true
  st.cacheable = runs[bufnr] == nil
end

---@param run AnnotateRun
---@return boolean
local function live(run)
  return runs[run.bufnr] ~= nil and runs[run.bufnr][run.key] == run and vim.api.nvim_buf_is_loaded(run.bufnr)
end

---@param run AnnotateRun
local function release(run)
  if vim.api.nvim_buf_is_valid(run.bufnr) then
    for _, id in ipairs(run.marks) do
      vim.api.nvim_buf_del_extmark(run.bufnr, TRACK, id)
    end
  end
  local by_key, jobs = runs[run.bufnr], M.jobs[run.bufnr]
  if by_key and by_key[run.key] == run then
    by_key[run.key] = nil
    if jobs then
      jobs[run.key] = nil
    end
  end
  if by_key and next(by_key) == nil then
    runs[run.bufnr] = nil
  end
  if jobs and next(jobs) == nil then
    M.jobs[run.bufnr] = nil
  end
end

---@param bufnr integer
---@param key string
local function cancel(bufnr, key)
  local run = runs[bufnr] and runs[bufnr][key]
  if not run then
    return
  end
  if run.proc and not run.proc:is_closing() then
    run.proc:kill('sigterm')
  end
  render.finish(bufnr, run.placed, false)
  release(run)
end

---@param bufnr integer
local function stop(bufnr)
  for key in pairs(runs[bufnr] or {}) do
    cancel(bufnr, key)
  end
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
  note.scope = run.scope
  if note.line ~= 0 or run.fixed then
    note.line = range.start_row + 1
  end
  local id = render.place(run.bufnr, note, range, true)
  if id then
    run.placed[id] = true
    if note.line ~= 0 then
      run.symbols_placed = run.symbols_placed + 1
    end
  end
  render.attach(run.bufnr)
  for _, win in ipairs(vim.fn.win_findbuf(run.bufnr)) do
    render.refresh(win, true)
  end
end

---@param run AnnotateRun
---@param symbols AnnotateSymbol[]
---@param chunk string
local function on_stdout(run, symbols, chunk)
  local backend = stream.backends[M.backend]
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
  render.finish(run.bufnr, run.placed, success, success and file)
  for _, win in ipairs(vim.fn.win_findbuf(run.bufnr)) do
    render.refresh(win)
  end

  local st = status(run.bufnr)
  if success then
    st.file_done = st.file_done or file
    if file or (st.failed_refresh and run.started > st.failed_refresh) then
      st.failed_refresh = nil
    end
  elseif file and st.key then
    local cached = cache.read(st.key)
    if cached and cached.file_done then
      -- A deep run overlapping this failed refresh cannot rewrite the entry.
      st.failed_refresh = vim.uv.hrtime()
    end
  end
  save_completed(run.bufnr)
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
  local cmd = program()
  local problem = run.error
  if not problem then
    if out.code ~= 0 then
      local stderr = vim.split(vim.trim(out.stderr or ''), '\n')
      problem = stderr[#stderr] ~= '' and stderr[#stderr] or ('%s exited with code %d'):format(cmd, out.code)
    elseif out.signal ~= 0 then
      problem = ('%s killed by signal %d'):format(cmd, out.signal)
    elseif not run.done then
      problem = cmd .. ' exited without a result'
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
  local argv = stream.backends[M.backend].argv(M.model, run.prompt)
  local ok, proc = pcall(vim.system, argv, {
    cwd = ctx.root,
    stdin = context.input(ctx, run.lines),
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
    vim.schedule(function()
      if live(run) then
        on_exit(run, ctx.symbols, out)
      end
    end)
  end)
  if not ok then
    complete(run, false)
    return fail(tostring(proc))
  end
  run.proc = proc
  M.jobs[run.bufnr] = M.jobs[run.bufnr] or {}
  M.jobs[run.bufnr][run.key] = proc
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
---@param key string
---@param scope 'file'|'deep'
---@param prompt string
---@return AnnotateRun
local function begin(bufnr, key, scope, prompt)
  cancel(bufnr, key)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  ---@type AnnotateRun
  local run = {
    bufnr = bufnr,
    key = key,
    scope = scope,
    prompt = prompt,
    lines = lines,
    marks = {},
    started = vim.uv.hrtime(),
    placed = {},
    symbols_placed = 0,
    skipped = 0,
    events = stream.splitter(),
    notes = stream.splitter(),
  }
  for i = 1, #lines do
    run.marks[i] = vim.api.nvim_buf_set_extmark(bufnr, TRACK, i - 1, 0, {})
  end
  runs[bufnr] = runs[bufnr] or {}
  runs[bufnr][key] = run
  status(bufnr).cacheable = false
  vim.notify('Annotating ' .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ':t') .. '…', vim.log.levels.INFO)
  return run
end

--- The job's real key is only known once the LSP has named the function, so
--- a re-run from another line of the same function still replaces it.
---@param run AnnotateRun
---@param key string
local function rekey(run, key)
  if run.key == key then
    return
  end
  runs[run.bufnr][run.key] = nil
  cancel(run.bufnr, key)
  run.key = key
  runs[run.bufnr] = runs[run.bufnr] or {}
  runs[run.bufnr][key] = run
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
  if scope == 'file' and not opts.force then
    local key = cache.key(M.model, cache.content(bufnr))
    local entry = cache.read(key)
    if entry and entry.file_done then
      if runs[bufnr] then
        return vim.notify('Annotations are in progress', vim.log.levels.INFO)
      end
      restore(bufnr, key, entry)
      return vim.notify('Annotations restored from cache', vim.log.levels.INFO)
    end
  end
  local cmd = program()
  if vim.fn.executable(cmd) == 0 then
    return fail(cmd .. ' not found on PATH')
  end

  if scope == 'file' then
    local run = begin(bufnr, 'file', 'file', context.prompt('file'))
    return context.gather(bufnr, 'file', nil, function(ctx)
      if live(run) then
        spawn(run, ctx)
      end
    end)
  end

  local first, last
  if scope == 'region' then
    first, last = opts.range[1] - 1, opts.range[2] - 1
  end
  local win = vim.fn.bufwinid(bufnr)
  local row = first or (opts.row or vim.api.nvim_win_get_cursor(win ~= -1 and win or 0)[1] - 1)
  local run = begin(bufnr, first and ('region:%d-%d'):format(first, last) or ('function:' .. row), 'deep', '')
  context.gather(bufnr, 'deep', row, function(ctx)
    if not live(run) then
      return
    end
    local target = context.enclosing(ctx.symbols, row)
    local name = target and target.name
    if scope == 'function' then
      target = target and { name = target.name, sel_row = target.sel_row, end_row = target.end_row }
        or ts_function(bufnr, row)
      if not target then
        complete(run, false)
        return fail('no function under cursor')
      end
      first, last, name = target.sel_row, target.end_row, target.name
      rekey(run, 'function:' .. first)
    end
    run.fixed = { start_row = first, end_row = last }
    run.prompt = context.prompt('deep', { symbol = name or 'region', line = first + 1, end_line = last + 1 })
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
    desc = 'Annotate the file, the function under the cursor or a range with notes from claude',
  })

  local group = vim.api.nvim_create_augroup('config.annotate', { clear = true })
  vim.api.nvim_create_autocmd('CursorMoved', {
    group = group,
    callback = function(ev)
      if render.state[ev.buf] then
        render.refresh(0)
      end
    end,
  })
  vim.api.nvim_create_autocmd('WinScrolled', {
    group = group,
    callback = function(ev)
      local win = tonumber(ev.match)
      if win and vim.api.nvim_win_is_valid(win) and render.state[vim.api.nvim_win_get_buf(win)] then
        render.refresh(win)
      end
    end,
  })
  vim.api.nvim_create_autocmd('ColorScheme', {
    group = group,
    callback = function()
      render.highlights()
    end,
  })
  -- :bdelete only unloads, and the empty buffer it leaves would hash and
  -- persist as if its notes were gone.
  vim.api.nvim_create_autocmd({ 'BufUnload', 'BufWipeout' }, {
    group = group,
    callback = function(ev)
      if runs[ev.buf] or render.state[ev.buf] then
        stop(ev.buf)
        render.clear(ev.buf)
      end
      M.state[ev.buf] = nil
    end,
  })
  vim.api.nvim_create_autocmd('BufReadPost', {
    group = group,
    callback = function(ev)
      if runs[ev.buf] or render.state[ev.buf] then
        stop(ev.buf)
        render.clear(ev.buf)
      end
      M.state[ev.buf] = nil
      if vim.bo[ev.buf].buftype ~= '' then
        return
      end
      local key = cache.key(M.model, cache.content(ev.buf))
      local entry = cache.read(key)
      if entry then
        restore(ev.buf, key, entry)
      end
    end,
  })
  vim.api.nvim_create_autocmd('BufWritePost', {
    group = group,
    callback = function(ev)
      local st = M.state[ev.buf]
      if st and st.cacheable then
        persist(ev.buf, render.notes(ev.buf, true))
      end
    end,
  })
end

return M
