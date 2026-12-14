-- Generated from fnl/tests/test_annotate.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local eventually = _local_1_.eventually
local T = test.new_set()
local child = test.new_child_neovim()
local function boot()
  child.restart({"-u", "init.lua"})
  local function _2_()
    _G.A = require("config.annotate")
    _G.R = require("config.annotate_render")
    _G.notices = {}
    local function _3_(msg, level)
      table.insert(_G.notices, {msg = msg, level = (level or vim.log.levels.INFO)})
      return nil
    end
    vim.notify = _3_
    local base = vim.fn.tempname()
    vim.env.XDG_CACHE_HOME = (base .. "/cache")
    _G.C = require("config.annotate_cache")
    local function _4_(key)
      local id = (key or _G.A.state[_G.buf].key)
      local entry = assert(_G.C.read(id), "Missing annotation cache entry")
      assert((type(entry) == "table"))
      return entry
    end
    _G.cache_entry = _4_
    _G.fixtures = (base .. "/fixtures")
    _G.bin = (base .. "/bin")
    _G.repo = (base .. "/repo")
    for _, dir in ipairs({(_G.fixtures .. "/notes"), _G.bin, _G.repo}) do
      vim.fn.mkdir(dir, "p")
    end
    local cwd = vim.fn.getcwd()
    vim.fn.system({"cp", "-R", (cwd .. "/tests/fixtures/annotate/notes/."), (_G.fixtures .. "/notes")})
    vim.fn.system({"cp", "-R", (cwd .. "/tests/fixtures/annotate/py/."), _G.repo})
    vim.fn.system({"git", "init", "-q", _G.repo})
    for _, backend in ipairs({"claude", "codex"}) do
      assert(vim.uv.fs_symlink((cwd .. "/tests/helpers/fake-annotate.py"), (_G.bin .. "/" .. backend)))
    end
    vim.env.PATH = (_G.bin .. ":" .. vim.env.PATH)
    vim.env.NVIM_ANNOTATE_FIXTURES = _G.fixtures
    vim.env.NVIM_ANNOTATE_NOTES = "service.jsonl"
    vim.cmd.edit((_G.repo .. "/service.py"))
    _G.buf = vim.api.nvim_get_current_buf()
    local function _5_()
      local path = (_G.fixtures .. "/requests.jsonl")
      if (vim.fn.filereadable(path) == 0) then
        return {}
      else
        return vim.tbl_map(vim.json.decode, vim.fn.readfile(path))
      end
    end
    _G.requests = _5_
    local function _7_(ns)
      return #vim.api.nvim_buf_get_extmarks(_G.buf, (ns or _G.R.ns), 0, -1, {})
    end
    _G.marks = _7_
    local function _8_()
      return _G.notices[#_G.notices]
    end
    _G.last = _8_
    local function _9_(key)
      return ((key ~= nil) and (vim.fn.filereadable((_G.C.dir() .. "/" .. key .. ".json")) == 1))
    end
    _G.cached = _9_
    local function _10_()
      return #vim.fn.glob((_G.C.dir() .. "/*.json"), false, true)
    end
    _G.entries = _10_
    local function _11_()
      vim.cmd(("bwipeout " .. _G.buf))
      vim.cmd.edit((_G.repo .. "/service.py"))
      _G.buf = vim.api.nvim_get_current_buf()
      return nil
    end
    _G.reopen = _11_
    local function _12_()
      local function _13_(n)
        return {n.line, n.end_line, n.symbol, n.scope, (n.stale or false)}
      end
      return vim.tbl_map(_13_, _G.R.notes(_G.buf))
    end
    _G.summary = _12_
    local function _14_()
      local function _15_(n)
        return (n.msg:find("^Annotated") ~= nil)
      end
      return #vim.tbl_filter(_15_, _G.notices)
    end
    _G.completions = _14_
    return nil
  end
  child.lua_func(_2_)
  return nil
end
local function await_idle(timeout)
  local function _16_()
    local function _17_()
      return _G.A.busy()
    end
    return child.lua_func(_17_)
  end
  return eventually(_16_, false, (timeout or 10000))
end
local function await_spawn()
  local function _18_()
    local function _19_()
      return (_G.A.jobs[_G.buf] ~= nil)
    end
    return child.lua_func(_19_)
  end
  return eventually(_18_, true)
end
local function await_mark()
  local function _20_()
    local function _21_()
      return (_G.marks() > 0)
    end
    return child.lua_func(_21_)
  end
  return eventually(_20_, true)
end
local function summary()
  local function _22_()
    return _G.summary()
  end
  return child.lua_func(_22_)
end
local function requests()
  local function _23_()
    return _G.requests()
  end
  return child.lua_func(_23_)
end
local function last_notice()
  local function _24_()
    return _G.last()
  end
  return child.lua_func(_24_)
end
local function completions()
  local function _25_()
    return _G.completions()
  end
  return child.lua_func(_25_)
end
T.run = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local function _26_()
  local function _27_()
    local cancelled = false
    local function _28_()
      local function _29_()
        cancelled = true
        return nil
      end
      return _29_
    end
    require("config.annotate.context")["gather"] = _28_
    _G.A.run(0, "file")
    local track = vim.api.nvim_get_namespaces().annotate_track
    local count = vim.api.nvim_buf_line_count(_G.buf)
    for _, opts in ipairs({{}, {range = {2, 1}}, {range = {1, (count + 1)}}, {range = {1, 2.5}}}) do
      _G.A.run(0, "region", opts)
      assert((_G.last().msg == "Annotate: invalid line range"))
      assert((_G.A.busy(0) and not cancelled and (_G.marks(track) == count)))
    end
    _G.A.clear(0)
    assert((cancelled and not _G.A.busy() and (_G.marks(track) == 0)))
    return nil
  end
  child.lua_func(_27_)
  return nil
end
T.run["an invalid selection leaves the pending request and snapshot intact"] = _26_
local function _30_()
  local function _31_()
    local ranges = require("config.annotate.ranges")
    local source = ranges.snapshot(_G.buf)
    local symbols = {{name = "other", start_row = 0, sel_row = 0, end_row = 5}, {name = "charge", start_row = 0, sel_row = 0, end_row = 1}}
    _G.R.place(_G.buf, {line = 1, summary = "note", detail = "detail"}, {start_row = 0, end_row = 1})
    vim.api.nvim_buf_set_lines(_G.buf, 0, 0, false, {"# inserted"})
    local range = assert(ranges.symbol(source, symbols, "charge", 0))
    assert(((range.start_row == 1) and (range.end_row == 2)))
    source.release()
    assert(((_G.marks(vim.api.nvim_get_namespaces().annotate_track) == 0) and (_G.marks() == 1)))
    return nil
  end
  child.lua_func(_31_)
  return nil
end
T.run["tracks the matching symbol across edits before releasing only its own marks"] = _30_
local function _32_()
  local function _33_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_33_)
  local function _34_()
    return _G.notices[1]
  end
  eq(child.lua_func(_34_), {msg = "Annotating service.py\226\128\166", level = vim.log.levels.INFO})
  await_spawn()
  local function _35_()
    local seen
    local function _36_()
      return (_G.marks() > 0)
    end
    seen = vim.wait(2000, _36_, 10)
    return {seen, _G.A.busy(), _G.A.busy(_G.buf)}
  end
  eq(child.lua_func(_35_), {true, true, true})
  await_idle()
  local function _37_()
    local function _38_(n)
      return {n.line, n.end_line, n.symbol, n.scope}
    end
    return vim.tbl_map(_38_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_37_), {{0, 1, "service.py", "file"}, {1, 2, "charge", "file"}, {5, 6, "place_order", "file"}})
  local notice = last_notice()
  eq(notice.level, vim.log.levels.INFO)
  eq((notice.msg:match("^Annotated 2 symbols in %d+s, skipped 1 malformed$") ~= nil), true, notice.msg)
  local function _39_()
    return _G.marks(vim.api.nvim_get_namespaces().annotate_track)
  end
  eq(child.lua_func(_39_), 0)
  local function _40_()
    return {_G.A.busy(), _G.A.busy(_G.buf), (_G.A.jobs[_G.buf] == nil)}
  end
  eq(child.lua_func(_40_), {false, false, true})
  return nil
end
T.run["streams notes in while the process runs"] = _32_
local function _41_()
  child.cmd("Annotate")
  await_idle()
  local reqs = requests()
  eq(#reqs, 1)
  for _, needle in ipairs({"# Context", "# Source: service.py", "    1| def charge(cart):"}) do
    eq((string.find(reqs[1].stdin, needle, 1, true) ~= nil), true, needle)
  end
  eq(reqs[1].argv[3], "--model")
  eq(reqs[1].argv[4], "sonnet")
  local function _42_()
    return require("config.annotate_context").prompt("file")
  end
  eq(reqs[1].argv[2], child.lua_func(_42_))
  return nil
end
T.run["sends the gathered context and the numbered source"] = _41_
local function _43_()
  local function _44_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_44_)
  await_mark()
  local function _45_()
    vim.api.nvim_buf_set_lines(_G.buf, 0, 0, false, {"# a", "# b", "# c", "# d", "# e"})
    return nil
  end
  child.lua_func(_45_)
  await_idle()
  local got
  local function _46_()
    local out = {}
    for _, n in ipairs(_G.R.notes(_G.buf)) do
      out[n.symbol] = n.line
    end
    return {out, vim.fn.search("^def place_order", "nw"), vim.fn.search("^def charge", "nw")}
  end
  got = child.lua_func(_46_)
  eq(got[2], 10)
  eq(got[1].place_order, got[2])
  eq(got[1].charge, got[3])
  return nil
end
T.run["keeps notes on their symbols when lines are inserted mid-stream"] = _43_
local function _47_()
  local function _48_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.5"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_48_)
  await_spawn()
  local function _49_()
    _G.first = _G.A.jobs[_G.buf]
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_49_)
  await_idle(20000)
  local function _50_()
    return {_G.first:is_closing(), _G.first:wait(1000).signal}
  end
  eq(child.lua_func(_50_), {true, 15})
  eq(completions(), 1)
  local function _51_()
    return #_G.R.notes(_G.buf)
  end
  eq(child.lua_func(_51_), 3)
  return nil
end
T.run["a re-run kills the previous process and completes once"] = _47_
local function _52_()
  local function _53_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_53_)
  await_mark()
  local function _54_()
    _G.proc = _G.A.jobs[_G.buf]
    vim.v.errmsg = ""
    vim.cmd(("bwipeout! " .. _G.buf))
    return nil
  end
  child.lua_func(_54_)
  await_idle(1000)
  local function _55_()
    vim.wait(1500)
    return nil
  end
  child.lua_func(_55_)
  local function _56_()
    return {vim.v.errmsg, _G.proc:wait(1000).signal, _G.R.state[_G.buf], _G.completions()}
  end
  eq(child.lua_func(_56_), {"", 15, vim.NIL, 0})
  return nil
end
T.run["wiping the buffer mid-run cancels it without errors"] = _52_
local function _57_()
  local function _58_()
    for _, client in ipairs(vim.lsp.get_clients()) do
      client:stop(true)
    end
    local function _59_()
      return (#vim.lsp.get_clients() == 0)
    end
    assert(vim.wait(5000, _59_, 10))
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_58_)
  await_idle()
  local reqs = requests()
  eq((string.find(reqs[1].stdin, "(no LSP context available)", 1, true) ~= nil), true)
  local function _60_()
    return (package.loaded["config.annotate.documents"] == nil)
  end
  eq(child.lua_func(_60_), true)
  local function _61_()
    local function _62_(n)
      return {n.symbol, n.line, n.end_line}
    end
    return vim.tbl_map(_62_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_61_), {{"service.py", 0, 1}, {"charge", 1, 2}, {"place_order", 5, 6}})
  return nil
end
T.run["without an LSP, note ranges come from treesitter"] = _57_
local function _63_()
  child.cmd("Annotate")
  await_idle()
  child.type_keys("G")
  local function _64_()
    return _G.R.state[_G.buf].notes[_G.R.state[_G.buf].expanded].symbol
  end
  eq(child.lua_func(_64_), "place_order")
  child.type_keys("gg", "j")
  local function _65_()
    return _G.R.state[_G.buf].notes[_G.R.state[_G.buf].expanded].symbol
  end
  eq(child.lua_func(_65_), "charge")
  return nil
end
T.run["moving into a symbol expands its note"] = _63_
T.deep = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local function _66_()
  local function _67_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_67_)
  await_idle()
  local reqs = requests()
  eq(#reqs, 1)
  eq((string.find(reqs[1].argv[2], "exactly one", 1, true) ~= nil), true)
  eq((string.find(reqs[1].argv[2], "`place_order` (lines 5-6)", 1, true) ~= nil), true, reqs[1].argv[2])
  local function _68_()
    local function _69_(n)
      return {n.symbol, n.line, n.scope, (n.detail:find("POST /orders", 1, true) ~= nil)}
    end
    return vim.tbl_map(_69_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_68_), {{"place_order", 5, "deep", true}})
  local function _70_()
    return ((_G.A.jobs[_G.buf] == nil) and (_G.A.busy() == false))
  end
  eq(child.lua_func(_70_), true)
  eq(completions(), 1)
  return nil
end
T.deep["function scope sends one deep request for the function under the cursor"] = _66_
local function _71_()
  local function _72_()
    vim.api.nvim_buf_set_lines(_G.buf, 5, 6, false, {"    x = 1", "    y = 2", "    return charge(cart)"})
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.env.NVIM_ANNOTATE_DELAY = "0.5"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_72_)
  await_spawn()
  local function _73_()
    _G.first = _G.A.jobs[_G.buf]
    vim.api.nvim_win_set_cursor(0, {7, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_73_)
  await_idle(20000)
  local function _74_()
    return {_G.first:is_closing(), _G.first:wait(1000).signal}
  end
  eq(child.lua_func(_74_), {true, 15})
  eq(completions(), 1)
  eq(summary(), {{5, 8, "place_order", "deep", false}})
  return nil
end
T.deep["re-running from another line of the function replaces the active run"] = _71_
local function _75_()
  local function _76_()
    local function _77_()
      return nil
    end
    require("config.annotate_context")["enclosing"] = _77_
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_76_)
  await_idle()
  local reqs = requests()
  eq(#reqs, 1)
  eq((string.find(reqs[1].argv[2], "`place_order` (lines 5-6)", 1, true) ~= nil), true, reqs[1].argv[2])
  local function _78_()
    local function _79_(n)
      return {n.symbol, n.line, n.scope}
    end
    return vim.tbl_map(_79_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_78_), {{"place_order", 5, "deep"}})
  return nil
end
T.deep["without LSP symbols the treesitter ancestor is the function"] = _75_
local function _80_()
  for _, example in ipairs({{"top.py", "print('x')"}, {"top.lua", "print('x')"}}) do
    local function _81_(content, file)
      local function _82_()
        return nil
      end
      require("config.annotate_context")["enclosing"] = _82_
      _G.notices = {}
      vim.fn.writefile({content}, (_G.repo .. "/" .. file))
      vim.cmd.edit((_G.repo .. "/" .. file))
      vim.api.nvim_win_set_cursor(0, {1, 2})
      vim.cmd("Annotate function")
      return nil
    end
    child.lua_func(_81_, example[2], example[1])
    await_idle()
    eq(last_notice(), {msg = "Annotate: no function under cursor", level = vim.log.levels.ERROR}, example[1])
  end
  local function _83_()
    vim.wait(300)
    return nil
  end
  child.lua_func(_83_)
  eq(requests(), {})
  return nil
end
T.deep["without LSP symbols a top-level call is not a function"] = _80_
local function _84_()
  local function _85_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_85_)
  await_idle()
  local function _86_()
    vim.env.NVIM_ANNOTATE_NOTES = "service.jsonl"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_86_)
  await_idle()
  local function _87_()
    local out = {}
    for _, n in ipairs(_G.R.notes(_G.buf)) do
      out[n.symbol] = {n.scope, (n.detail:find("POST /orders", 1, true) ~= nil)}
    end
    return out
  end
  eq(child.lua_func(_87_), {["service.py"] = {"file", false}, charge = {"file", false}, place_order = {"deep", true}})
  return nil
end
T.deep["the deep note wins over a later file run"] = _84_
local function _88_()
  local function _89_()
    local context = require("config.annotate_context")
    local gather = context.gather
    local function _90_(b, scope, row, cb)
      if (scope == "file") then
        _G.late_context = cb
        local function _91_()
          _G.cancelled = true
          return nil
        end
        return _91_
      else
        return gather(b, scope, row, cb)
      end
    end
    context.gather = _90_
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_89_)
  local function _93_()
    return {_G.A.busy(_G.buf), (_G.A.jobs[_G.buf] == nil), #_G.requests()}
  end
  eq(child.lua_func(_93_), {true, true, 0})
  local function _94_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    _G.late_context({root = _G.repo, file = "service.py", symbols = {}, entries = {}})
    return nil
  end
  child.lua_func(_94_)
  await_idle()
  local function _95_()
    return {_G.cancelled, #_G.requests(), _G.completions(), _G.R.notes(_G.buf)[1].scope}
  end
  eq(child.lua_func(_95_), {true, 1, 1, "deep"})
  return nil
end
T.deep["a deep request cancels file context gathering before the model starts"] = _88_
for _, backend in ipairs({"claude", "codex"}) do
  local function _96_()
    local function _97_()
      vim.fn.writefile({"function M.setup()", "  vim.api.nvim_create_user_command('Annotate', run)", "  vim.api.nvim_create_autocmd('ColorScheme', {", "    callback = function()", "      render.highlights()", "    end,", "  })", "  vim.api.nvim_create_autocmd('BufUnload', cleanup)", "end"}, (_G.repo .. "/annotate.lua"))
      vim.cmd.edit((_G.repo .. "/annotate.lua"))
      _G.buf = vim.api.nvim_get_current_buf()
      vim.fn.writefile({vim.json.encode({line = 3, symbol = "region", summary = "Restore annotation colors after a scheme change", detail = "Changing colorschemes resets highlight groups. This callback restores the annotation colors."}), vim.json.encode({line = 1, symbol = "M.setup", summary = "Set up all commands", detail = "Set up everything."})}, (_G.fixtures .. "/notes/region.jsonl"))
      vim.env.NVIM_ANNOTATE_NOTES = "region.jsonl"
      local context = require("config.annotate_context")
      local gather = context.gather
      local function _98_(b, mode, row, cb)
        if (mode == "deep") then
          cb({root = _G.repo, file = "annotate.lua", symbols = {{name = "M.setup", kind = 12, start_row = 0, sel_row = 0, sel_col = 11, end_row = 8}}, entries = {{symbol = "M.setup", line = 1, incoming = {}, outgoing = {}, references = {}}}})
          return nil
        else
          return gather(b, mode, row, cb)
        end
      end
      context.gather = _98_
      return nil
    end
    child.lua_func(_97_)
    child.cmd(("AnnotateBackend " .. backend))
    child.type_keys("3GV4j:Annotate<CR>")
    await_idle()
    local reqs = requests()
    eq(#reqs, 1)
    eq(reqs[1].stdin, table.concat({"# Selected source: annotate.lua", "    3|   vim.api.nvim_create_autocmd('ColorScheme', {", "    4|     callback = function()", "    5|       render.highlights()", "    6|     end,", "    7|   })"}, "\n"))
    local prompt = (((backend == "claude") and reqs[1].argv[2]) or reqs[1].argv[#reqs[1].argv])
    contains(prompt, "selected lines 3-7")
    eq(prompt:find("M.setup", 1, true), nil)
    local function _100_()
      return (package.loaded["config.annotate.documents"] == nil)
    end
    eq(child.lua_func(_100_), true)
    eq(summary(), {{3, 7, "region", "deep", false}})
    local function _101_()
      return _G.R.notes(_G.buf)[1].summary
    end
    eq(child.lua_func(_101_), "Restore annotation colors after a scheme change")
    return nil
  end
  T.deep[("a selection inside setup sends only the selected lines to " .. backend)] = _96_
end
local function _102_()
  local function _103_()
    vim.api.nvim_win_set_cursor(0, {3, 0})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_103_)
  await_idle()
  eq(last_notice(), {msg = "Annotate: no function under cursor", level = vim.log.levels.ERROR})
  local function _104_()
    vim.wait(300)
    return nil
  end
  child.lua_func(_104_)
  eq(requests(), {})
  local function _105_()
    return {_G.A.busy(), (_G.A.jobs[_G.buf] == nil), _G.marks(vim.api.nvim_get_namespaces().annotate_track)}
  end
  eq(child.lua_func(_105_), {false, true, 0})
  return nil
end
T.deep["no function under the cursor refuses without spawning"] = _102_
T.refuse = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local function _106_()
  for _, setup in ipairs({"enew | setlocal buftype=nofile", "enew", "help help"}) do
    local function _107_(setup0)
      _G.notices = {}
      vim.cmd(setup0)
      vim.cmd("Annotate")
      return nil
    end
    child.lua_func(_107_, setup)
    local function _108_()
      return _G.notices
    end
    eq(child.lua_func(_108_), {{msg = "Annotate: buffer has no file", level = vim.log.levels.ERROR}})
    local function _109_()
      return _G.A.busy()
    end
    eq(child.lua_func(_109_), false)
  end
  local function _110_()
    vim.wait(300)
    return nil
  end
  child.lua_func(_110_)
  eq(requests(), {})
  return nil
end
T.refuse["buffers without a file"] = _106_
local function _111_()
  local function _112_()
    vim.env.PATH = vim.fn.tempname()
    vim.fn.mkdir(vim.env.PATH, "p")
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_112_)
  local function _113_()
    return _G.notices
  end
  eq(child.lua_func(_113_), {{msg = "Annotate: claude not found on PATH", level = vim.log.levels.ERROR}})
  local function _114_()
    return _G.A.busy()
  end
  eq(child.lua_func(_114_), false)
  return nil
end
T.refuse["claude missing from PATH"] = _111_
T.errors = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local function _115_()
  local function _116_()
    local system = vim.system
    local function _117_(argv, opts, callback)
      if (argv[1] ~= "codex") then
        return system(argv, opts, callback)
      else
        _G.workdir = opts.cwd
        assert((vim.fn.isdirectory(_G.workdir) == 1))
        error("launch failed", 0)
        return nil
      end
    end
    rawset(vim, "system", _117_)
    vim.cmd("AnnotateBackend codex")
    vim.cmd("1,2Annotate")
    local function _119_()
      return not _G.A.busy()
    end
    assert(vim.wait(10000, _119_, 10))
    assert((_G.last().msg == "Annotate: launch failed"))
    assert((vim.fn.isdirectory(_G.workdir) == 0))
    assert(((_G.A.jobs[_G.buf] == nil) and (_G.entries() == 0)))
    assert((_G.marks(vim.api.nvim_get_namespaces().annotate_track) == 0))
    return nil
  end
  child.lua_func(_116_)
  return nil
end
T.errors["launch failure releases tracking marks and the isolated Codex directory"] = _115_
local function _120_()
  local function _121_()
    vim.env.NVIM_ANNOTATE_FAIL = "error"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_121_)
  await_idle()
  eq(last_notice(), {msg = "Annotate: injected failure", level = vim.log.levels.ERROR})
  eq(completions(), 0)
  return nil
end
T.errors["an error result is reported"] = _120_
local function _122_()
  local function _123_()
    vim.env.NVIM_ANNOTATE_FAIL = "exit"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_123_)
  await_idle()
  eq(last_notice(), {msg = "Annotate: boom", level = vim.log.levels.ERROR})
  eq(completions(), 0)
  return nil
end
T.errors["a failed exit reports the last stderr line"] = _122_
local function _124_()
  local function _125_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_125_)
  await_mark()
  local function _126_()
    _G.A.jobs[_G.buf]:kill(9)
    return nil
  end
  child.lua_func(_126_)
  await_idle()
  eq(last_notice(), {msg = "Annotate: claude killed by signal 9", level = vim.log.levels.ERROR})
  local function _127_()
    return #_G.R.notes(_G.buf)
  end
  eq(child.lua_func(_127_), 0)
  eq(completions(), 0)
  return nil
end
T.errors["a process killed from outside rolls back the notes it streamed"] = _124_
local function _128_()
  local function _129_()
    vim.env.NVIM_ANNOTATE_FAIL = "truncate"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_129_)
  await_idle()
  eq(last_notice(), {msg = "Annotate: claude exited without a result", level = vim.log.levels.ERROR})
  local function _130_()
    return #_G.R.notes(_G.buf)
  end
  eq(child.lua_func(_130_), 0)
  eq(completions(), 0)
  return nil
end
T.errors["a run that exits cleanly without a result fails"] = _128_
T.cache = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local THREE = {{0, 1, "service.py", "file", false}, {1, 2, "charge", "file", false}, {5, 6, "place_order", "file", false}}
local function _131_()
  child.cmd("Annotate")
  await_idle()
  local function _132_()
    return (_G.A.state[_G.buf].key == _G.C.key(_G.buf, _G.A.backend, _G.A.models[_G.A.backend]))
  end
  eq(child.lua_func(_132_), true)
  local function _133_()
    return (_G.A.state[_G.buf].dirty == nil)
  end
  eq(child.lua_func(_133_), true)
  local entry
  local function _134_()
    return _G.C.read(_G.A.state[_G.buf].key)
  end
  entry = child.lua_func(_134_)
  eq(entry.version, 1)
  eq(entry.file_done, true)
  local function _135_(n)
    return {n.line, n.end_line, n.symbol, n.scope}
  end
  eq(vim.tbl_map(_135_, entry.notes), {{0, 1, "service.py", "file"}, {1, 2, "charge", "file"}, {5, 6, "place_order", "file"}})
  return nil
end
T.cache["a finished run is written under the content key"] = _131_
local function _136_()
  child.cmd("Annotate")
  await_idle()
  local function _137_()
    vim.cmd(("bwipeout " .. _G.buf))
    vim.fn.delete((_G.fixtures .. "/requests.jsonl"))
    vim.cmd.edit((_G.repo .. "/service.py"))
    _G.buf = vim.api.nvim_get_current_buf()
    return {_G.summary(), _G.A.busy(), (_G.A.state[_G.buf].dirty == nil), vim.fn.filereadable((_G.fixtures .. "/requests.jsonl"))}
  end
  eq(child.lua_func(_137_), {THREE, false, true, 0})
  child.type_keys("G")
  local function _138_()
    return _G.R.state[_G.buf].notes[_G.R.state[_G.buf].expanded].symbol
  end
  eq(child.lua_func(_138_), "place_order")
  return nil
end
T.cache["reopening an unchanged file restores the notes without a request"] = _136_
local function _139_()
  child.cmd("Annotate")
  await_idle()
  child.cmd("Annotate")
  local function _140_()
    return {_G.A.busy(), _G.last()}
  end
  eq(child.lua_func(_140_), {false, {msg = "Annotations restored from cache", level = vim.log.levels.INFO}})
  local function _141_()
    vim.wait(300)
    return nil
  end
  child.lua_func(_141_)
  eq(#requests(), 1)
  eq(summary(), THREE)
  return nil
end
T.cache["plain Annotate reuses the cache"] = _139_
local function _142_()
  child.cmd("Annotate")
  await_idle()
  local function _143_()
    vim.env.PATH = ""
    _G.reopen()
    local restored = _G.summary()
    vim.cmd("Annotate")
    return {vim.fn.executable("claude"), restored, _G.summary(), #_G.requests()}
  end
  eq(child.lua_func(_143_), {0, THREE, THREE, 1})
  local function _144_()
    return _G.last().msg
  end
  eq(child.lua_func(_144_), "Annotations restored from cache")
  return nil
end
T.cache["a restore needs no claude on PATH"] = _142_
local function _145_()
  child.cmd("Annotate")
  await_idle()
  local function _146_()
    _G.key = _G.A.state[_G.buf].key
    local entry = _G.cache_entry(_G.key)
    local first = vim.tbl_get(entry, "notes", 1)
    _G.C.write(_G.key, vim.tbl_extend("force", entry, {notes = {first}}))
    vim.cmd("Annotate!")
    return nil
  end
  child.lua_func(_146_)
  local function _147_()
    return _G.A.busy(_G.buf)
  end
  eq(child.lua_func(_147_), true)
  await_idle()
  eq(#requests(), 2)
  local function _148_()
    return {(_G.A.state[_G.buf].key == _G.key), #vim.tbl_get(_G.cache_entry(_G.key), "notes"), vim.tbl_get(_G.cache_entry(_G.key), "file_done")}
  end
  eq(child.lua_func(_148_), {true, 3, true})
  return nil
end
T.cache["bang refreshes and rewrites the entry"] = _145_
local function _149_()
  child.cmd("Annotate")
  await_idle()
  local function _150_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_150_)
  await_idle()
  local function _151_()
    local old = vim.fn.readfile((_G.fixtures .. "/notes/service.jsonl"))
    vim.fn.writefile({old[2]}, (_G.fixtures .. "/notes/overview.jsonl"))
    vim.env.NVIM_ANNOTATE_NOTES = "overview.jsonl"
    vim.cmd("Annotate!")
    return nil
  end
  child.lua_func(_151_)
  await_idle()
  local expected = {THREE[1], {5, 6, "place_order", "deep", false}}
  eq(summary(), expected)
  local function _152_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_152_), expected)
  return nil
end
T.cache["a refresh drops omitted file notes and keeps deep notes"] = _149_
local function _153_()
  local function _154_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_154_)
  await_idle()
  local function _155_()
    return {_G.cached(_G.A.state[_G.buf].key), vim.tbl_get(_G.cache_entry(), "file_done")}
  end
  eq(child.lua_func(_155_), {true, false})
  local function _156_()
    vim.env.NVIM_ANNOTATE_NOTES = "service.jsonl"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_156_)
  await_idle()
  eq(#requests(), 2)
  local entry
  local function _157_()
    return _G.C.read(_G.A.state[_G.buf].key)
  end
  entry = child.lua_func(_157_)
  eq(entry.file_done, true)
  local scopes = {}
  for _, n in ipairs(entry.notes) do
    scopes[n.symbol] = n.scope
  end
  eq(scopes, {["service.py"] = "file", charge = "file", place_order = "deep"})
  return nil
end
T.cache["a deep-only entry does not stop a file run"] = _153_
local function _158_()
  child.cmd("Annotate")
  await_idle()
  local function _159_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_159_)
  await_idle()
  local function _160_()
    return vim.tbl_get(_G.cache_entry(), "file_done")
  end
  eq(child.lua_func(_160_), true)
  local function _161_()
    _G.reopen()
    local function _162_(n)
      return {n.symbol, n.scope}
    end
    return vim.tbl_map(_162_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_161_), {{"service.py", "file"}, {"charge", "file"}, {"place_order", "deep"}})
  return nil
end
T.cache["a later deep run keeps the entry marked as file-annotated"] = _158_
local function _163_()
  child.cmd("Annotate")
  await_idle()
  local function _164_()
    _G.old = _G.A.state[_G.buf].key
    vim.api.nvim_buf_set_lines(_G.buf, 1, 2, false, {"    return sum(cart)"})
    return nil
  end
  child.lua_func(_164_)
  child.cmd("write")
  local function _165_()
    return {_G.cached(_G.old), _G.cached(_G.A.state[_G.buf].key), (_G.A.state[_G.buf].key ~= _G.old)}
  end
  eq(child.lua_func(_165_), {false, true, true})
  local function _166_()
    return (_G.A.state[_G.buf].key == _G.C.key(_G.buf, _G.A.backend, _G.A.models[_G.A.backend]))
  end
  eq(child.lua_func(_166_), true)
  local function _167_()
    return _G.entries()
  end
  eq(child.lua_func(_167_), 1)
  local function _168_()
    return vim.tbl_get(_G.cache_entry(), "file_done")
  end
  eq(child.lua_func(_168_), true)
  local function _169_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_169_), {{0, 1, "service.py", "file", false}, {1, 2, "charge", "file", true}, {5, 6, "place_order", "file", false}})
  eq(#requests(), 1)
  return nil
end
T.cache["notes survive a save, re-keyed and stale where edited"] = _163_
local function _170_()
  child.cmd("Annotate")
  await_idle()
  local function _171_()
    vim.api.nvim_buf_set_lines(_G.buf, 2, 2, false, {"# a", "# b"})
    return nil
  end
  child.lua_func(_171_)
  child.cmd("write")
  local function _172_()
    _G.reopen()
    local function _173_(n)
      return {n.symbol, n.line, (n.stale or false)}
    end
    return vim.tbl_map(_173_, _G.R.notes(_G.buf))
  end
  eq(child.lua_func(_172_), {{"service.py", 0, false}, {"charge", 1, false}, {"place_order", 7, false}})
  return nil
end
T.cache["saved anchors follow inserted lines"] = _170_
local function _174_()
  local function _175_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_175_)
  await_mark()
  local function _176_()
    vim.api.nvim_buf_set_lines(_G.buf, -1, -1, false, {"# tail"})
    return nil
  end
  child.lua_func(_176_)
  await_idle()
  local function _177_()
    return {_G.entries(), (_G.A.state[_G.buf].key == nil), _G.A.state[_G.buf].dirty}
  end
  eq(child.lua_func(_177_), {0, true, true})
  child.cmd("write")
  local function _178_()
    return {_G.entries(), _G.cached(_G.A.state[_G.buf].key)}
  end
  eq(child.lua_func(_178_), {1, true})
  local function _179_()
    return vim.tbl_get(_G.cache_entry(), "notes")
  end
  eq(#child.lua_func(_179_), 3)
  return nil
end
T.cache["a run that ends on unsaved edits is written by the next save"] = _174_
local function _180_()
  local function _181_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_181_)
  await_mark()
  child.cmd("write")
  local function _182_()
    return {_G.A.busy(_G.buf), _G.entries()}
  end
  eq(child.lua_func(_182_), {true, 0})
  await_idle()
  local function _183_()
    return _G.entries()
  end
  eq(child.lua_func(_183_), 1)
  return nil
end
T.cache["a save while a run is in flight writes nothing"] = _180_
local function _184_()
  local function _185_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.4"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_185_)
  await_spawn()
  local function _186_()
    vim.api.nvim_buf_set_lines(_G.buf, 5, 6, false, {"    return charge(cart) + 1"})
    vim.cmd("write")
    return nil
  end
  child.lua_func(_186_)
  await_idle()
  local function _187_()
    _G.reopen()
    return _G.summary()[3]
  end
  eq(child.lua_func(_187_), {5, 6, "place_order", "file", true})
  return nil
end
T.cache["an edit before a streamed note arrives makes that note stale on reopen"] = _184_
local function _188_()
  child.cmd("Annotate")
  await_idle()
  local function _189_()
    vim.fn.writefile(vim.fn.readfile((_G.repo .. "/service.py")), (_G.repo .. "/copy.py"))
    vim.cmd.edit((_G.repo .. "/copy.py"))
    return nil
  end
  child.lua_func(_189_)
  local function _190_()
    return #_G.R.notes(vim.api.nvim_get_current_buf())
  end
  eq(child.lua_func(_190_), 0)
  eq(summary(), THREE)
  return nil
end
T.cache["identical source in a second file does not restore the first file notes"] = _188_
local function _191_()
  child.cmd("Annotate")
  await_idle()
  local function _192_()
    _G.key = _G.A.state[_G.buf].key
    vim.cmd("Annotate clear")
    return nil
  end
  child.lua_func(_192_)
  local function _193_()
    return {_G.marks(), _G.cached(_G.key), _G.entries(), (_G.A.state[_G.buf] == nil)}
  end
  eq(child.lua_func(_193_), {0, false, 0, true})
  local function _194_()
    _G.reopen()
    return {#_G.R.notes(_G.buf), _G.A.busy()}
  end
  eq(child.lua_func(_194_), {0, false})
  return nil
end
T.cache["clear removes the notes and the entry"] = _191_
local function _195_()
  local function _196_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.3"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_196_)
  await_spawn()
  local function _197_()
    _G.proc = _G.A.jobs[_G.buf]
    vim.cmd("Annotate clear")
    return nil
  end
  child.lua_func(_197_)
  local function _198_()
    return {_G.A.busy(), _G.proc:wait(1000).signal}
  end
  eq(child.lua_func(_198_), {false, 15})
  local function _199_()
    vim.wait(1000)
    return nil
  end
  child.lua_func(_199_)
  local function _200_()
    return {_G.marks(), _G.entries(), _G.completions()}
  end
  eq(child.lua_func(_200_), {0, 0, 0})
  return nil
end
T.cache["clear cancels runs in flight"] = _195_
local function _201_()
  for _, mode in ipairs({"exit", "error", "truncate", "late"}) do
    local function _202_(mode0)
      vim.env.NVIM_ANNOTATE_FAIL = mode0
      vim.cmd("Annotate")
      return nil
    end
    child.lua_func(_202_, mode)
    await_idle()
    child.cmd("write")
    local function _203_()
      return {_G.entries(), (_G.A.state[_G.buf].key == nil), _G.last().level}
    end
    eq(child.lua_func(_203_), {0, true, vim.log.levels.ERROR}, mode)
  end
  return nil
end
T.cache["a failed run is not cached"] = _201_
local function _204_()
  child.cmd("Annotate")
  await_idle()
  local function _205_()
    _G.key = _G.A.state[_G.buf].key
    _G.old = _G.buf
    vim.cmd(("bwipeout " .. _G.buf))
    return nil
  end
  child.lua_func(_205_)
  local function _206_()
    return {_G.cached(_G.key), (_G.A.state[_G.old] == nil), (_G.R.state[_G.old] == nil)}
  end
  eq(child.lua_func(_206_), {true, true, true})
  return nil
end
T.cache["wiping the buffer keeps the entry"] = _204_
local function _207_()
  child.cmd("Annotate")
  await_idle()
  local function _208_()
    _G.key = _G.A.state[_G.buf].key
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.env.NVIM_ANNOTATE_DELAY = "0.5"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_208_)
  await_spawn()
  local function _209_()
    _G.proc = _G.A.jobs[_G.buf]
    vim.v.errmsg = ""
    vim.cmd(("bdelete " .. _G.buf))
    return nil
  end
  child.lua_func(_209_)
  local function _210_()
    return {_G.A.busy(), _G.proc:wait(1000).signal, (_G.A.state[_G.buf] == nil), (_G.R.state[_G.buf] == nil)}
  end
  eq(child.lua_func(_210_), {false, 15, true, true})
  local function _211_()
    vim.wait(1500)
    return nil
  end
  child.lua_func(_211_)
  local function _212_()
    return {vim.v.errmsg, _G.cached(_G.key), _G.entries(), _G.completions()}
  end
  eq(child.lua_func(_212_), {"", true, 1, 1})
  local function _213_()
    vim.cmd.edit((_G.repo .. "/service.py"))
    return _G.summary()
  end
  eq(child.lua_func(_213_), THREE)
  return nil
end
T.cache["deleting the buffer mid-run cancels it and keeps the entry"] = _207_
local function _214_()
  child.cmd("Annotate")
  await_idle()
  local function _215_()
    vim.fn.writefile({"def charge(cart):", "    return 0"}, (_G.repo .. "/service.py"))
    vim.cmd("edit!")
    return nil
  end
  child.lua_func(_215_)
  local function _216_()
    return {#_G.R.notes(_G.buf), _G.marks(), _G.A.busy(), _G.entries()}
  end
  eq(child.lua_func(_216_), {0, 0, false, 1})
  local function _217_()
    vim.wait(300)
    return nil
  end
  child.lua_func(_217_)
  eq(#requests(), 1)
  return nil
end
T.cache["a file changed outside the editor restores nothing"] = _214_
local function _218_()
  child.cmd("Annotate")
  await_idle()
  child.cmd("edit!")
  eq(summary(), THREE)
  return nil
end
T.cache["reloading unchanged content restores the entry"] = _218_
local function _219_()
  local function _220_()
    _G.C.write(_G.C.key(_G.buf, _G.A.backend, _G.A.models[_G.A.backend]), {version = 1, file_done = true, notes = "x"})
    _G.reopen()
    return nil
  end
  child.lua_func(_220_)
  local function _221_()
    return #_G.R.notes(_G.buf)
  end
  eq(child.lua_func(_221_), 0)
  return nil
end
T.cache["an entry whose notes are not a list is ignored"] = _219_
local function _222_()
  local function _223_()
    _G.C.write(_G.C.key(_G.buf, _G.A.backend, _G.A.models[_G.A.backend]), {version = 1, file_done = true, notes = {{line = 1, end_line = 2, symbol = "charge", summary = "s", detail = "d", scope = "file"}, {line = 40, end_line = 41, symbol = "gone", summary = "s", detail = "d", scope = "file"}, {line = 5, end_line = 6, symbol = "place_order", summary = 5, detail = "d", scope = "file"}, {line = -1, summary = "negative", detail = "d"}, {line = 1.5, summary = "fractional", detail = "d"}, {line = 2, end_line = 3.5, summary = "fractional end", detail = "d"}, "junk"}})
    _G.reopen()
    return nil
  end
  child.lua_func(_223_)
  eq(summary(), {{1, 2, "charge", "file", false}})
  return nil
end
T.cache["notes past the end of the file or malformed are skipped on restore"] = _222_
local function _224_()
  local function _225_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.5"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_225_)
  await_mark()
  local function _226_()
    _G.first = _G.A.jobs[_G.buf]
    vim.env.NVIM_ANNOTATE_DELAY = "0"
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_226_)
  await_idle()
  local function _227_()
    return {_G.first:wait(1000).signal, _G.completions(), _G.entries(), vim.tbl_get(_G.cache_entry(), "file_done")}
  end
  eq(child.lua_func(_227_), {15, 1, 1, false})
  local function _228_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_228_), {{5, 6, "place_order", "deep", false}})
  return nil
end
T.cache["a deep request replaces a streaming file run and caches only its own notes"] = _224_
local function _229_()
  child.cmd("Annotate")
  await_idle()
  local function _230_()
    _G.key = _G.A.state[_G.buf].key
    _G.before = vim.fn.readfile((_G.C.dir() .. "/" .. _G.key .. ".json"))
    _G.notices = {}
    return nil
  end
  child.lua_func(_230_)
  local function _231_()
    vim.env.NVIM_ANNOTATE_FAIL = "late"
    vim.cmd("Annotate!")
    return nil
  end
  child.lua_func(_231_)
  await_idle()
  local function _232_()
    return _G.last().msg
  end
  eq(child.lua_func(_232_), "Annotate: lost connection")
  eq(summary(), THREE)
  child.cmd("write")
  local function _233_()
    return {_G.entries(), vim.deep_equal(vim.fn.readfile((_G.C.dir() .. "/" .. _G.key .. ".json")), _G.before)}
  end
  eq(child.lua_func(_233_), {1, true})
  local function _234_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_234_), THREE)
  return nil
end
T.cache["a failed refresh leaves the complete entry untouched"] = _229_
local function _235_()
  child.cmd("Annotate")
  await_idle()
  local function _236_()
    vim.env.NVIM_ANNOTATE_FAIL = "late"
    vim.cmd("Annotate!")
    return nil
  end
  child.lua_func(_236_)
  await_idle()
  local function _237_()
    vim.env.NVIM_ANNOTATE_FAIL = ""
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_237_)
  await_idle()
  local function _238_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_238_), {THREE[1], THREE[2], {5, 6, "place_order", "deep", false}})
  return nil
end
T.cache["new deep work can update a complete entry after a failed refresh"] = _235_
local function _239_()
  local function _240_()
    vim.env.NVIM_ANNOTATE_FAIL = "late"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_240_)
  await_idle()
  local function _241_()
    return {#_G.R.notes(_G.buf), _G.entries()}
  end
  eq(child.lua_func(_241_), {0, 0})
  local function _242_()
    vim.env.NVIM_ANNOTATE_FAIL = ""
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_242_)
  await_idle()
  local function _243_()
    return {_G.completions(), _G.entries()}
  end
  eq(child.lua_func(_243_), {1, 1})
  local function _244_()
    vim.api.nvim_buf_set_lines(_G.buf, 5, 6, false, {"    return charge(cart) + 1"})
    vim.cmd("write")
    return nil
  end
  child.lua_func(_244_)
  local function _245_()
    return {_G.entries(), vim.tbl_get(_G.cache_entry(), "file_done")}
  end
  eq(child.lua_func(_245_), {1, false})
  local function _246_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_246_), {{5, 6, "place_order", "deep", true}})
  return nil
end
T.cache["a failed file run does not block a later deep run or rekey on save"] = _239_
local function _247_()
  child.cmd("Annotate")
  await_idle()
  local function _248_()
    vim.env.NVIM_ANNOTATE_FAIL = "late"
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_248_)
  await_idle()
  eq(summary(), THREE)
  local function _249_()
    vim.api.nvim_buf_set_lines(_G.buf, 5, 6, false, {"    return charge(cart) + 1"})
    local function _250_()
      return _G.R.notes(_G.buf)[3].stale
    end
    vim.wait(100, _250_, 5)
    vim.cmd("write")
    return nil
  end
  child.lua_func(_249_)
  local function _251_()
    return {_G.entries(), vim.tbl_get(_G.cache_entry(), "file_done")}
  end
  eq(child.lua_func(_251_), {1, true})
  local function _252_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_252_), {THREE[1], THREE[2], {5, 6, "place_order", "file", true}})
  return nil
end
T.cache["a failed deep run preserves the cached note it replaced on screen"] = _247_
local function _253_()
  local function _254_()
    vim.env.NVIM_ANNOTATE_NOTES = "deep.jsonl"
    vim.env.NVIM_ANNOTATE_DELAY = "1"
    vim.api.nvim_win_set_cursor(0, {6, 4})
    vim.cmd("Annotate function")
    return nil
  end
  child.lua_func(_254_)
  await_mark()
  local function _255_()
    _G.first = _G.A.jobs[_G.buf]
    vim.env.NVIM_ANNOTATE_NOTES = "service.jsonl"
    vim.env.NVIM_ANNOTATE_DELAY = "0"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_255_)
  await_idle()
  local function _256_()
    return {_G.first:wait(1000).signal, _G.completions(), vim.tbl_get(_G.cache_entry(), "file_done")}
  end
  eq(child.lua_func(_256_), {15, 1, true})
  local function _257_()
    _G.reopen()
    return _G.summary()
  end
  eq(child.lua_func(_257_), THREE)
  return nil
end
T.cache["a file request rolls back a superseded deep run and caches the file notes"] = _253_
local function _258_()
  local function _259_()
    vim.env.NVIM_ANNOTATE_FAIL = "late"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_259_)
  await_idle()
  local function _260_()
    vim.env.NVIM_ANNOTATE_FAIL = ""
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_260_)
  await_idle()
  local function _261_()
    return {(_G.A.state[_G.buf].dirty == nil), _G.entries()}
  end
  eq(child.lua_func(_261_), {true, 1})
  local function _262_()
    return vim.tbl_get(_G.cache_entry(), "file_done")
  end
  eq(child.lua_func(_262_), true)
  return nil
end
T.cache["a successful file run clears a failure"] = _258_
local function _263_()
  local function _264_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.5"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_264_)
  await_mark()
  local function _265_()
    _G.first = _G.A.jobs[_G.buf]
    vim.fn.writefile(vim.fn.readfile((_G.repo .. "/service.py")), (_G.repo .. "/copy.py"))
    vim.cmd.edit((_G.repo .. "/copy.py"))
    _G.copy = vim.api.nvim_get_current_buf()
    vim.env.NVIM_ANNOTATE_DELAY = "0"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_265_)
  await_idle(20000)
  local function _266_()
    return {_G.first:wait(1000).signal, _G.completions(), _G.entries(), (_G.A.state[_G.buf].key ~= _G.A.state[_G.copy].key)}
  end
  eq(child.lua_func(_266_), {0, 2, 2, true})
  return nil
end
T.cache["runs in different buffers finish independently"] = _263_
T.command = test.new_set({hooks = {pre_case = boot, post_once = child.stop}})
local function _267_()
  child.restart({"-u", "NONE", "-n"})
  local function _268_()
    vim.opt.runtimepath:prepend(".")
    vim.env.XDG_CACHE_HOME = vim.fn.tempname()
    vim.env.PATH = vim.fn.tempname()
    vim.g.annotate_backend = "codex"
    vim.g.annotate_models = {codex = "local-test"}
    local annotate = require("config.annotate")
    annotate.setup()
    annotate.setup()
    assert((#vim.api.nvim_get_autocmds({group = "config.annotate"}) == 7))
    local cache = require("config.annotate.cache")
    local render = require("config.annotate.render")
    vim.cmd.edit("tests/test_annotate.lua")
    local key = cache.key(0, "codex", "local-test")
    assert(cache.write(key, {version = 1, file_done = true, notes = {{line = 1, summary = "cached", detail = "detail"}}}))
    vim.cmd("edit!")
    assert((render.notes(0)[1].summary == "cached"))
    vim.cmd("Annotate")
    assert((render.notes(0)[1].summary == "cached"))
    vim.cmd("Annotate clear")
    assert(((#render.notes(0) == 0) and not cache.read(key)))
    for _, module in ipairs({"context", "documents", "process"}) do
      assert(not package.loaded[("config.annotate." .. module)], module)
    end
    for name in pairs(package.loaded) do
      if name:match("^config%.") then
        assert(((name == "config.annotate") or name:match("^config%.annotate%.")), name)
      else
      end
    end
    return nil
  end
  child.lua_func(_268_)
  return nil
end
T.command["standalone setup owns its hooks and restores notes without a backend"] = _267_
local function _270_()
  local function _271_()
    _G.annotation_calls = {}
    local function _272_(bufnr, scope, opts)
      table.insert(_G.annotation_calls, {bufnr, scope, opts})
      return nil
    end
    _G.A.run = _272_
    local function _273_(bufnr)
      table.insert(_G.annotation_calls, {bufnr, "clear"})
      return nil
    end
    _G.A.clear = _273_
    vim.cmd("Annotate")
    vim.cmd("Annotate!")
    vim.cmd("Annotate function")
    vim.cmd("2,3Annotate")
    vim.cmd("Annotate clear")
    vim.cmd("Annotate nonsense")
    return nil
  end
  child.lua_func(_271_)
  local buf
  local function _274_()
    return _G.buf
  end
  buf = child.lua_func(_274_)
  local function _275_()
    return _G.annotation_calls
  end
  eq(child.lua_func(_275_), {{buf, "file", {force = false}}, {buf, "file", {force = true}}, {buf, "function", {force = false}}, {buf, "region", {range = {2, 3}, force = false}}, {buf, "clear"}})
  eq(last_notice(), {msg = "Annotate: unknown argument nonsense", level = vim.log.levels.ERROR})
  return nil
end
T.command["dispatches scopes from the arguments and the range"] = _270_
local function _276_()
  child.cmd("Annotate")
  await_idle()
  local function _277_()
    _G.claude_key = _G.A.state[_G.buf].key
    vim.cmd("AnnotateBackend codex")
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_277_)
  await_idle()
  local request
  local function _278_()
    return _G.requests()[2]
  end
  request = child.lua_func(_278_)
  eq(request.backend, "codex")
  eq(request.argv[(#request.argv - 1)], "gpt-6-luna")
  eq((string.find(request.argv[#request.argv], "Prompt version", 1, true) ~= nil), true)
  contains(request.stdin, "# Source: service.py")
  eq(child.fn.isdirectory(request.cwd), 0)
  eq(summary(), THREE)
  local function _279_()
    return string.match(_G.last().msg, "skipped %d+ malformed$")
  end
  eq(child.lua_func(_279_), "skipped 1 malformed")
  local function _280_()
    return {_G.A.state[_G.buf].backend, (_G.A.state[_G.buf].key ~= _G.claude_key), _G.entries()}
  end
  eq(child.lua_func(_280_), {"codex", true, 2})
  local function _281_()
    _G.codex_key = _G.A.state[_G.buf].key
    vim.cmd("AnnotateBackend claude")
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_281_)
  local function _282_()
    return {#_G.requests(), (_G.A.state[_G.buf].key == _G.claude_key), _G.summary()}
  end
  eq(child.lua_func(_282_), {2, true, THREE})
  local function _283_()
    vim.cmd("AnnotateBackend codex")
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_283_)
  local function _284_()
    return {#_G.requests(), (_G.A.state[_G.buf].key == _G.codex_key), _G.summary()}
  end
  eq(child.lua_func(_284_), {2, true, THREE})
  return nil
end
T.command["switches the backend and restores each backend cache independently"] = _276_
local function _285_()
  local function _286_()
    vim.env.NVIM_ANNOTATE_DELAY = "0.2"
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_286_)
  await_spawn()
  child.cmd("AnnotateBackend codex")
  await_idle()
  local function _287_()
    return {_G.A.backend, _G.A.state[_G.buf].backend, _G.requests()[1].backend, _G.summary()}
  end
  eq(child.lua_func(_287_), {"codex", "claude", "claude", THREE})
  return nil
end
T.command["a backend switch leaves an active run on its original backend"] = _285_
local function _288_()
  local state = vim.fn.tempname()
  local function _289_(...)
    vim.env.XDG_STATE_HOME = ...
    vim.cmd("AnnotateBackend codex")
    vim.cmd("AnnotateBackend!")
    return nil
  end
  child.lua_func(_289_, state)
  local function _290_()
    return _G.last().msg
  end
  eq(child.lua_func(_290_), "Saved annotation backend: codex (gpt-6-luna)")
  local function _291_()
    return _G.A.backend
  end
  eq(child.lua_func(_291_), "codex")
  local function _292_()
    vim.cmd("AnnotateBackend! unknown")
    vim.cmd("AnnotateBackend claude")
    return nil
  end
  child.lua_func(_292_)
  local function _293_()
    return _G.A.backend
  end
  eq(child.lua_func(_293_), "claude")
  eq(vim.fn.readfile((state .. "/nvim/annotate-backend")), {"codex"})
  local startup = ("let $XDG_STATE_HOME = " .. vim.fn.string(state))
  child.restart({"--cmd", startup, "-u", "init.lua"})
  local function _294_()
    return require("config.annotate").backend
  end
  eq(child.lua_func(_294_), "codex")
  child.restart({"--cmd", startup, "--cmd", "let g:annotate_backend = 'claude'", "-u", "init.lua"})
  local function _295_()
    return require("config.annotate").backend
  end
  eq(child.lua_func(_295_), "claude")
  return nil
end
T.command["a saved backend survives startup while a plain switch stays in the session"] = _288_
local function _296_()
  local function _297_()
    vim.cmd("AnnotateBackend codex")
    vim.cmd("Annotate")
    return nil
  end
  child.lua_func(_297_)
  await_idle()
  local function _298_()
    _G.key = _G.A.state[_G.buf].key
    _G.entry = _G.C.read(_G.key)
    return nil
  end
  child.lua_func(_298_)
  for mode, notice in pairs({error = "injected failure", empty = "codex returned no valid annotations", truncate = "codex exited without a result"}) do
    local function _299_(mode0)
      vim.env.NVIM_ANNOTATE_FAIL = mode0
      vim.cmd("Annotate!")
      return nil
    end
    child.lua_func(_299_, mode)
    await_idle()
    local function _300_()
      return {_G.last().msg, _G.summary(), vim.deep_equal(_G.C.read(_G.key), _G.entry)}
    end
    eq(child.lua_func(_300_), {("Annotate: " .. notice), THREE, true})
  end
  return nil
end
T.command["a failed or empty Codex refresh preserves the displayed notes and cache"] = _296_
local function _301_()
  local function _302_()
    local cmd = vim.api.nvim_get_commands({}).Annotate
    return {cmd.nargs, cmd.bang, cmd.range}
  end
  eq(child.lua_func(_302_), {"?", true, "."})
  eq(child.fn.getcompletion("Annotate ", "cmdline"), {"function", "clear"})
  eq(child.fn.getcompletion("Annotate cl", "cmdline"), {"clear"})
  eq(child.fn.getcompletion("Annotate f", "cmdline"), {"function"})
  eq(child.fn.getcompletion("AnnotateBackend ", "cmdline"), {"claude", "codex"})
  eq(child.fn.getcompletion("AnnotateBackend co", "cmdline"), {"codex"})
  child.cmd("AnnotateBackend")
  local function _303_()
    return _G.last().msg
  end
  eq(child.lua_func(_303_), "Annotation backend: claude (sonnet)")
  child.cmd("AnnotateBackend unknown")
  local function _304_()
    return _G.last().msg
  end
  eq(child.lua_func(_304_), "Annotate: unknown backend unknown")
  local events
  local function _305_()
    local out = {}
    for _, au in ipairs(vim.api.nvim_get_autocmds({group = "config.annotate"})) do
      out[au.event] = true
    end
    return out
  end
  events = child.lua_func(_305_)
  eq(events, {CursorMoved = true, WinScrolled = true, ColorScheme = true, BufUnload = true, BufWipeout = true, BufReadPost = true, BufWritePost = true})
  local function _306_()
    return {_G.A.models.claude, _G.A.backend}
  end
  eq(child.lua_func(_306_), {"sonnet", "claude"})
  local function _307_()
    return (require("config.annotate_stream").backends[_G.A.backend] ~= nil)
  end
  eq(child.lua_func(_307_), true)
  return nil
end
T.command["config: the command and its autocmds"] = _301_
return T
