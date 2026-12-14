-- Generated from fnl/config/annotate.fnl by make fennel. Edit the Fennel source.
local cache = require("config.annotate.cache")
local prompts = require("config.annotate.prompt")
local ranges = require("config.annotate.ranges")
local render = require("config.annotate.render")
local _local_1_ = require("config.annotate.stream")
local backends = _local_1_.backends
local api = vim.api
local nanoseconds_per_second = 1000000000
local function backend_path()
  return vim.fs.joinpath(vim.fn.stdpath("state"), "annotate-backend")
end
local function default_backend()
  local configured = vim.g.annotate_backend
  if backends[configured] then
    return configured
  else
    local ok, lines = pcall(vim.fn.readfile, backend_path(), "", 1)
    local saved
    if ok then
      saved = lines[1]
    else
      saved = nil
    end
    if (saved and backends[saved]) then
      return saved
    else
      return "claude"
    end
  end
end
local models = vim.tbl_extend("force", {claude = "sonnet", codex = "gpt-6-luna"}, (vim.g.annotate_models or {}))
local runs = {}
local jobs = {}
local state = {}
local annotate = {backend = default_backend(), models = models, jobs = jobs, state = state}
local function buffer(handle)
  if (handle == 0) then
    return api.nvim_get_current_buf()
  else
    return handle
  end
end
local function file_3f(buf)
  return (("" == vim.bo[buf].buftype) and ("" ~= api.nvim_buf_get_name(buf)))
end
local function fail(message)
  return vim.notify(("Annotate: " .. message), vim.log.levels.ERROR)
end
local function refresh(buf, rendered)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    render.refresh(win, rendered)
  end
  return nil
end
local function persist(buf)
  local st = state[buf]
  if (st and not runs[buf] and not vim.bo[buf].modified) then
    local key = cache.key(buf, st.backend, st.model)
    if (st.dirty or (key ~= st.key)) then
      local notes = render.notes(buf)
      if (st.file_done or (#notes > 0)) then
        if cache.write(key, {version = 1, file_done = st.file_done, notes = notes}) then
          if (st.key and (st.key ~= key)) then
            cache.delete(st.key)
          else
          end
          st.key = key
          st.dirty = nil
          return nil
        else
          return fail("could not write annotation cache")
        end
      else
        return nil
      end
    else
      return nil
    end
  else
    return nil
  end
end
local function cached_range(note, count)
  local and_11_ = ((_G.type(note) == "table") and (nil ~= note.line) and (nil ~= note.summary) and (nil ~= note.detail))
  if and_11_ then
    local line = note.line
    local summary = note.summary
    local detail = note.detail
    local _13_ = type(summary)
    and_11_ = ((("string" == _13_) and (_13_ == type(detail))) and ("number" == type(line)) and ((0 <= line) and (line <= count)) and (0 == (line % 1)))
  end
  if and_11_ then
    local line = note.line
    local summary = note.summary
    local detail = note.detail
    local start = math.max(0, (line - 1))
    local last = (note.end_line or line)
    if (("number" == type(last)) and (0 == (last % 1))) then
      return {start_row = start, end_row = math.max(start, (last - 1))}
    else
      return nil
    end
  else
    return nil
  end
end
local function restore(buf, backend, model, key, entry)
  render.clear(buf)
  state[buf] = {backend = backend, model = model, key = (entry and key), file_done = (true == (entry and entry.file_done))}
  if entry then
    local count = api.nvim_buf_line_count(buf)
    for _, note in ipairs(entry.notes) do
      local range = cached_range(note, count)
      if range then
        render.place(buf, note, range)
      else
      end
    end
    render.attach(buf)
    return refresh(buf, true)
  else
    return nil
  end
end
local function live_3f(run)
  return ((runs[run.buf] == run) and api.nvim_buf_is_loaded(run.buf))
end
local function release(run)
  runs[run.buf] = nil
  jobs[run.buf] = nil
  return run.source.release()
end
local function stop(buf)
  local run = runs[buf]
  if run then
    local proc = jobs[buf]
    release(run)
    if run.cancel then
      run.cancel()
    else
    end
    if (proc and not proc:is_closing()) then
      proc:kill("sigterm")
    else
    end
    render.finish(buf, false)
    return refresh(buf)
  else
    return nil
  end
end
local function complete(run, problem, skipped)
  local buf = run.buf
  local file = (run.scope == "file")
  release(run)
  render.finish(buf, not problem, (not problem and file))
  refresh(buf)
  if not problem then
    local st = state[buf]
    st.file_done = (st.file_done or file)
    st.dirty = true
  else
  end
  persist(buf)
  if problem then
    return fail(problem)
  else
    local count = run.placed
    local seconds = math.floor((((vim.uv.hrtime() - run.started) / nanoseconds_per_second) + 0.5))
    local suffix
    if (skipped > 0) then
      suffix = string.format(", skipped %d malformed", skipped)
    else
      suffix = ""
    end
    local _23_
    if (count == 1) then
      _23_ = ""
    else
      _23_ = "s"
    end
    return vim.notify(string.format("Annotated %d symbol%s in %ds%s", count, _23_, seconds, suffix), vim.log.levels.INFO)
  end
end
local function locate(run, symbols, note)
  if (run.scope == "region") then
    if ((run.placed == 0) and (note.symbol == "region") and (note.line == (run.fixed.start_row + 1))) then
      return ranges.fixed(run.source, run.fixed)
    else
      return nil
    end
  elseif run.fixed then
    return ranges.fixed(run.source, run.fixed)
  elseif (note.line == 0) then
    return {start_row = 0, end_row = 0}
  else
    local row = render.anchor(run.source.lines, note)
    return (row and ranges.symbol(run.source, symbols, note.symbol, row))
  end
end
local function receive(run, symbols, note)
  local range = locate(run, symbols, note)
  if range then
    if (run.scope == "file") then
      note.scope = "file"
    else
      note.scope = "deep"
    end
    if (run.fixed or (note.line ~= 0)) then
      note.line = (range.start_row + 1)
    else
    end
    if (api.nvim_buf_get_changedtick(run.buf) ~= run.source.changedtick) then
      note.stale = true
    else
    end
    if (render.place(run.buf, note, range, true) and (note.line ~= 0)) then
      run.placed = (run.placed + 1)
    else
    end
    render.attach(run.buf)
    refresh(run.buf, true)
    return true
  else
    return nil
  end
end
local function spawn(run, ctx, target)
  local process = require("config.annotate.process")
  local _local_33_ = state[run.buf]
  local backend = _local_33_.backend
  local model = _local_33_.model
  local request = {backend = backend, model = model, root = ctx.root, prompt = prompts.prompt(run.scope, target), input = prompts.input(ctx, run.source.lines, ((run.scope == "region") and run.fixed))}
  local proc, err
  local function _34_(note)
    if live_3f(run) then
      return receive(run, ctx.symbols, note)
    else
      return nil
    end
  end
  local function _36_(problem, skipped)
    if live_3f(run) then
      return complete(run, problem, skipped)
    else
      return nil
    end
  end
  proc, err = process.start(request, _34_, _36_)
  if proc then
    jobs[run.buf] = proc
    return nil
  else
    return complete(run, err)
  end
end
local function prepare(run, ctx, row)
  if (run.scope == "deep") then
    local context = require("config.annotate.context")
    local symbol = (context.enclosing(ctx.symbols, row) or ranges.enclosing(run.buf, row))
    if symbol then
      run.fixed = {start_row = symbol.sel_row, end_row = symbol.end_row}
      return spawn(run, ctx, {symbol = symbol.name, line = (symbol.sel_row + 1), end_line = (symbol.end_row + 1)})
    else
      return complete(run, "no function under cursor")
    end
  elseif (run.scope == "region") then
    return spawn(run, ctx, {line = (run.fixed.start_row + 1), end_line = (run.fixed.end_row + 1)})
  else
    return spawn(run, ctx)
  end
end
local function cursor_row(buf)
  local win = vim.fn.bufwinid(buf)
  local function _41_()
    if (win == -1) then
      return 0
    else
      return win
    end
  end
  return (api.nvim_win_get_cursor(_41_())[1] - 1)
end
local function begin(buf, scope, opts)
  local context = require("config.annotate.context")
  local row = ((scope == "deep") and (opts.row or cursor_row(buf)))
  local run = {buf = buf, scope = scope, source = ranges.snapshot(buf), started = vim.uv.hrtime(), placed = 0}
  if (scope == "region") then
    local first = opts.range[1]
    local last = opts.range[2]
    run.fixed = {start_row = (first - 1), end_row = (last - 1)}
  else
  end
  runs[buf] = run
  vim.notify(("Annotating " .. vim.fn.fnamemodify(api.nvim_buf_get_name(buf), ":t") .. "\226\128\166"), vim.log.levels.INFO)
  local function _43_(ctx)
    if live_3f(run) then
      return prepare(run, ctx, row)
    else
      return nil
    end
  end
  run.cancel = context.gather(buf, scope, row, _43_)
  return nil
end
local function valid_selection_3f(buf, selection)
  if ((_G.type(selection) == "table") and (nil ~= selection[1]) and (nil ~= selection[2])) then
    local first = selection[1]
    local last = selection[2]
    local _45_ = type(first)
    local and_46_ = (("number" == _45_) and (_45_ == type(last)))
    if and_46_ then
      local _47_ = (first % 1)
      and_46_ = ((0 == _47_) and (_47_ == (last % 1)))
    end
    return (and_46_ and ((1 <= first) and (first <= last) and (last <= api.nvim_buf_line_count(buf))))
  else
    return nil
  end
end
local function run(handle, scope, options)
  local buf = buffer(handle)
  local opts = (options or {})
  if not file_3f(buf) then
    return fail("buffer has no file")
  elseif ((scope == "region") and not valid_selection_3f(buf, opts.range)) then
    return fail("invalid line range")
  else
    local backend = annotate.backend
    local model = annotate.models[backend]
    local key = cache.key(buf, backend, model)
    local entry = cache.read(key)
    local st = state[buf]
    if ((scope == "file") and not opts.force and entry and (true == entry.file_done)) then
      stop(buf)
      restore(buf, backend, model, key, entry)
      return vim.notify("Annotations restored from cache", vim.log.levels.INFO)
    elseif (0 == vim.fn.executable(backend)) then
      return fail((backend .. " not found on PATH"))
    else
      stop(buf)
      if (not st or (st.backend ~= backend) or (st.model ~= model)) then
        restore(buf, backend, model, key, entry)
      else
      end
      local _50_
      if (scope == "function") then
        _50_ = "deep"
      else
        _50_ = scope
      end
      return begin(buf, _50_, opts)
    end
  end
end
local function busy(handle)
  if (handle == nil) then
    return (next(runs) ~= nil)
  else
    return (runs[buffer(handle)] ~= nil)
  end
end
local function unload(buf)
  stop(buf)
  if render.state[buf] then
    render.clear(buf)
  else
  end
  state[buf] = nil
  return nil
end
local function clear(handle)
  local buf = buffer(handle)
  local st = state[buf]
  unload(buf)
  if (st and st.key) then
    return cache.delete(st.key)
  else
    return nil
  end
end
local function reread(buf)
  unload(buf)
  if file_3f(buf) then
    local backend = annotate.backend
    local model = annotate.models[backend]
    local key = cache.key(buf, backend, model)
    local entry = cache.read(key)
    if entry then
      return restore(buf, backend, model, key, entry)
    else
      return nil
    end
  else
    return nil
  end
end
local function dispatch(_59_)
  local args = _59_.args
  local bang = _59_.bang
  local range = _59_.range
  local line1 = _59_.line1
  local line2 = _59_.line2
  local buf = api.nvim_get_current_buf()
  if (args == "clear") then
    return annotate.clear(buf)
  elseif ((args ~= "") and (args ~= "function")) then
    return fail(("unknown argument " .. args))
  elseif (range > 0) then
    return annotate.run(buf, "region", {force = bang, range = {line1, line2}})
  else
    local _60_
    if (args == "") then
      _60_ = "file"
    else
      _60_ = "function"
    end
    return annotate.run(buf, _60_, {force = bang})
  end
end
local function save_backend(backend)
  local path = backend_path()
  vim.fs.mkdir(vim.fs.dirname(path), {parents = true})
  return vim.fn.writefile({backend}, path)
end
local function select_backend(_63_)
  local args = _63_.args
  local bang = _63_.bang
  local backend
  if (args == "") then
    backend = annotate.backend
  else
    backend = args
  end
  if not backends[backend] then
    return fail(("unknown backend " .. backend))
  else
    local ok, result
    if bang then
      ok, result = pcall(save_backend, backend)
    else
      ok, result = true, 0
    end
    if (not ok or (result ~= 0)) then
      return fail("could not save the default backend")
    else
      annotate.backend = backend
      local _66_
      if bang then
        _66_ = "Saved annotation backend"
      else
        _66_ = "Annotation backend"
      end
      return vim.notify(string.format("%s: %s (%s)", _66_, backend, annotate.models[backend]), vim.log.levels.INFO)
    end
  end
end
local function completions(choices)
  local function _70_(lead)
    local tbl_26_ = {}
    local i_27_ = 0
    for _, choice in ipairs(choices) do
      local val_28_
      if vim.startswith(choice, lead) then
        val_28_ = choice
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
  return _70_
end
local function setup()
  vim.api.nvim_create_user_command("Annotate", dispatch, {nargs = "?", bang = true, range = true, complete = completions({"function", "clear"}), desc = "Annotate the file, the function under the cursor or a range"})
  vim.api.nvim_create_user_command("AnnotateBackend", select_backend, {nargs = "?", bang = true, complete = completions(vim.fn.sort(vim.tbl_keys(backends))), desc = "Show, select, or save the annotation backend"})
  local group_73_ = vim.api.nvim_create_augroup("config.annotate", {clear = true})
  local function _74_(ev)
    if render.state[ev.buf] then
      render.refresh(0)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("CursorMoved", {callback = _74_, group = group_73_})
  local function _76_(ev)
    if ((ev.win ~= 0) and api.nvim_win_is_valid(ev.win) and render.state[api.nvim_win_get_buf(ev.win)]) then
      render.refresh(ev.win)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinScrolled", {callback = _76_, group = group_73_})
  local function _78_()
    render.highlights()
    return nil
  end
  vim.api.nvim_create_autocmd("ColorScheme", {callback = _78_, group = group_73_})
  local function _79_(ev)
    unload(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd({"BufUnload", "BufWipeout"}, {callback = _79_, group = group_73_})
  local function _80_(ev)
    reread(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadPost", {callback = _80_, group = group_73_})
  local function _81_(ev)
    persist(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufWritePost", {callback = _81_, group = group_73_})
  return nil
end
annotate["setup"] = setup
annotate["run"] = run
annotate["busy"] = busy
annotate["clear"] = clear
return annotate
