-- Generated from fnl/tests/test_annotate_cache.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local neq = _local_1_.neq
local matches = _local_1_.matches
local contains = _local_1_.contains
local function prepare()
  local root = vim.fn.tempname()
  local stdpath = vim.fn.stdpath
  local function _2_(what)
    if (what == "cache") then
      return root
    else
      return stdpath(what)
    end
  end
  vim.fn.stdpath = _2_
  local cache = require("config.annotate.cache")
  assert((cache == require("config.annotate_cache")))
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, (root .. "/source.lua"))
  local function key(model, content, backend)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, {content})
    return cache.key(buf, (backend or "claude"), model)
  end
  local function seed(data)
    local id = key("m", "x")
    local path = (cache.dir() .. "/" .. id .. ".json")
    vim.fn.mkdir(cache.dir(), "p")
    vim.fn.writefile({data}, path)
    return cache.read(id), path
  end
  _G.fixture = {root = root, cache = cache, key = key, seed = seed}
  return nil
end
local function restart()
  child.restart({"--cmd", "let $XDG_STATE_HOME = tempname()", "-u", "init.lua"})
  return child.lua_func(prepare)
end
local function log_path()
  return (child.fn.stdpath("log") .. "/annotate.log")
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local entry = {version = 1, file_done = true, notes = {{line = 3, symbol = "foo", summary = "does foo", detail = "long foo", scope = "file", end_line = 9}, {line = 12, symbol = "bar", summary = "does bar", detail = "long bar", scope = "deep", stale = true}}}
local function write_entry()
  local function _4_(data)
    local cache = _G.fixture.cache
    local key = _G.fixture.key
    return assert(cache.write(key("m", "x"), data))
  end
  return child.lua_func(_4_, entry)
end
local function _5_()
  local function _6_()
    return _G.fixture.cache.PROMPT_VERSION
  end
  eq(child.lua_func(_6_), 3)
  return nil
end
T["PROMPT_VERSION is 3"] = _5_
local function _7_()
  local function _8_()
    return _G.fixture.cache.dir()
  end
  local function _9_()
    return _G.fixture.root
  end
  eq(child.lua_func(_8_), (child.lua_func(_9_) .. "/annotate"))
  return nil
end
T["dir lives under the cache directory"] = _7_
local function _10_()
  local buf = child.api.nvim_create_buf(false, true)
  child.api.nvim_buf_set_lines(buf, 0, -1, false, {"a", "b", "c"})
  local function _11_(b)
    return _G.fixture.cache.content(b)
  end
  eq(child.lua_func(_11_, buf), "a\nb\nc")
  return nil
end
T["content joins buffer lines with newlines"] = _10_
local function _12_()
  local key
  local function _13_()
    return _G.fixture.key("sonnet", "a")
  end
  key = child.lua_func(_13_)
  eq(#key, 64)
  matches(key, "^%x+$")
  return nil
end
T["key is 64 hex characters"] = _12_
local function _14_()
  local keys
  local function _15_()
    local key = _G.fixture.key
    return {key("sonnet", "a"), key("haiku", "a"), key("sonnet", "b"), key("sonnet", "a", "codex")}
  end
  keys = child.lua_func(_15_)
  eq(#vim.fn.uniq(vim.fn.sort(keys)), 4)
  return nil
end
T["key differs by backend, model and content"] = _14_
local function _16_()
  local keys
  local function _17_()
    local base = vim.fn.tempname()
    local file = (base .. "/source.lua")
    vim.fn.mkdir((base .. "/left/.git"), "p")
    vim.fn.mkdir((base .. "/right/.git"), "p")
    vim.fn.writefile({"return 1"}, file)
    local function worktree_key(worktree)
      local name = (base .. "/" .. worktree .. "/source.lua")
      assert(vim.uv.fs_symlink(file, name))
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_name(buf, name)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, {"return 1"})
      assert((vim.uv.fs_realpath(name) == vim.uv.fs_realpath(file)))
      local id = _G.fixture.cache.key(buf, "claude", "sonnet")
      vim.api.nvim_buf_delete(buf, {force = true})
      return id
    end
    return {left = worktree_key("left"), right = worktree_key("right")}
  end
  keys = child.lua_func(_17_)
  neq(keys.left, keys.right)
  return nil
end
T["key differs for the same canonical source in two worktrees"] = _16_
local function _18_()
  local function _19_()
    local dir = _G.fixture.root
    local key = _G.fixture.key
    local cache = _G.fixture.cache
    local parent = vim.uv.fs_realpath(vim.fs.dirname(dir))
    local root = vim.fs.joinpath(parent, vim.fs.basename(dir))
    local file = (root .. "/source.lua")
    local fields = {cache.PROMPT_VERSION, "claude", "m", root, file, "c"}
    local before = key("m", "c")
    assert((before == vim.fn.sha256(table.concat(fields, "\0"))))
    vim.fn.mkdir(root, "p")
    vim.fn.writefile({"c"}, file)
    return assert((key("m", "c") == before))
  end
  child.lua_func(_19_)
  return nil
end
T["key uses canonical paths even before a new file exists"] = _18_
local function _20_()
  write_entry()
  local function _21_()
    return _G.fixture.cache.read(_G.fixture.key("m", "x"))
  end
  eq(child.lua_func(_21_), entry)
  return nil
end
T["write then read round-trips an entry"] = _20_
local function _22_()
  local function _23_()
    return (_G.fixture.cache.read(_G.fixture.key("m", "never")) == nil)
  end
  eq(child.lua_func(_23_), true)
  eq(child.fn.filereadable(log_path()), 0)
  return nil
end
T["read of an unwritten key is nil"] = _22_
local function _24_()
  local function _25_()
    local data = "{\"version\":1,\"file_done\":false,\"notes\":[{\"line\":3,\"symbol\":\"x\",\"summary\":\"a\",\"detail\":\"b\"}]}"
    local stored, path = _G.fixture.seed(data)
    assert(vim.deep_equal(stored, vim.json.decode(data)))
    return assert((vim.fn.readfile(path)[1] == data))
  end
  child.lua_func(_25_)
  return nil
end
T["reads an existing version 1 entry without rewriting it"] = _24_
local function rejected_3f(json)
  local function _26_(data)
    return (_G.fixture.seed(data) == nil)
  end
  return child.lua_func(_26_, json)
end
local function _27_()
  local function _28_()
    local function _29_(msg)
      return error(msg)
    end
    vim.notify = _29_
    return nil
  end
  child.lua_func(_28_)
  eq(rejected_3f("{\"notes\":[\"private note\""), true)
  local warning = child.fn.readfile(log_path())[2]
  contains(warning, "[WARN]")
  contains(warning, "invalid annotation cache JSON")
  eq(warning:find("private note", 1, true), nil)
  return nil
end
T["corrupt JSON is a cache miss with a warning that omits the notes"] = _27_
local function _30_()
  eq(rejected_3f(vim.json.encode({version = 2})), true)
  return nil
end
T["read of a wrong version is nil"] = _30_
local function _31_()
  eq(rejected_3f(vim.json.encode({version = 1, file_done = true, notes = "x"})), true)
  contains(child.fn.readfile(log_path())[2], "invalid annotation cache entry")
  return nil
end
T["read of an entry whose notes are not a list is nil"] = _31_
local function _32_()
  write_entry()
  local function _33_()
    local cache = _G.fixture.cache
    local key = _G.fixture.key
    local id = key("m", "x")
    cache.delete(id)
    assert((cache.read(id) == nil))
    return assert(pcall(cache.delete, id))
  end
  child.lua_func(_33_)
  eq(child.fn.filereadable(log_path()), 0)
  return nil
end
T["delete removes the entry and is idempotent"] = _32_
local function _34_()
  local function _35_()
    local function _36_()
      return nil, "permission denied: private-path", "EACCES"
    end
    vim.uv.fs_unlink = _36_
    return _G.fixture.cache.delete("private-key")
  end
  child.lua_func(_35_)
  local warning = child.fn.readfile(log_path())[2]
  contains(warning, "could not remove annotation cache file")
  contains(warning, "EACCES")
  eq(warning:find("private-", 1, true), nil)
  return nil
end
T["a failed delete records the filesystem code without the cache path"] = _34_
local function _37_()
  local prefix = "{\"version\":1,\"file_done\":true,\"notes\":"
  for _, notes in ipairs({"{}", "{\"line\":1}", "null"}) do
    eq(rejected_3f((prefix .. notes .. "}")), true, notes)
  end
  local function _38_(data)
    return _G.fixture.seed(data)
  end
  eq(child.lua_func(_38_, (prefix .. "[]}")), {version = 1, file_done = true, notes = {}})
  return nil
end
T["notes must be an array, even when empty"] = _37_
local function _39_()
  local function _40_()
    local key = _G.fixture.key
    local cache = _G.fixture.cache
    local id = key("m", "x")
    local original = {version = 1, file_done = true, notes = {}}
    assert(cache.write(id, original))
    local rename = vim.uv.fs_rename
    local function _41_()
      return nil, "simulated failure"
    end
    vim.uv.fs_rename = _41_
    local saved = cache.write(id, {version = 1, notes = {}, file_done = false})
    vim.uv.fs_rename = rename
    assert(((saved == false) and vim.deep_equal(cache.read(id), original)))
    return assert((#vim.fn.readdir(cache.dir()) == 1))
  end
  child.lua_func(_40_)
  return nil
end
T["failed replacement leaves the previous entry intact and cleans up the temporary file"] = _39_
local function _42_()
  local function _43_()
    local key = _G.fixture.key
    local cache = _G.fixture.cache
    local root = _G.fixture.root
    vim.fn.writefile({"not a directory"}, root)
    return assert((cache.write(key("m", "x"), {version = 1, file_done = true, notes = {}}) == false))
  end
  child.lua_func(_43_)
  return nil
end
T["an unavailable cache directory returns failure without raising"] = _42_
local function _44_()
  write_entry()
  local dir
  local function _45_()
    return _G.fixture.cache.dir()
  end
  dir = child.lua_func(_45_)
  eq(#child.fn.glob((dir .. "/*"), false, true), 1)
  eq(#child.fn.glob((dir .. "/*.json"), false, true), 1)
  return nil
end
T["write leaves no tmp file behind"] = _44_
return T
