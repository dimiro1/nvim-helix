-- Generated from fnl/tests/test_worktrees.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local wt = require("config.worktrees")
local worktrunk = require("config.worktrunk")
local pickers = require("config.pickers")
local live, child = dofile("tests/helpers/editor.lua")
local T = test.new_set()
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local neq = _local_1_.neq
local WT_JSON = vim.json.encode({schema = 2, repo = {default_branch = "main"}, items = {{branch = "main", head = {short_sha = "abc123d"}, worktree = {path = "/repos/app", main = true, changes = {diff = {added = 0, deleted = 0}}, detached = false}}, {branch = "feature/login", head = {short_sha = "def456a"}, worktree = {path = "/repos/app.feat", changes = {diff = {added = 12, deleted = 3}}, detached = false}, default_branch = {ahead = 2, behind = 5}}, {branch = vim.NIL, head = {short_sha = "0123abc"}, worktree = {path = "/repos/app.review", detached = true, changes = {diff = {added = 0, deleted = 0}}}, default_branch = {ahead = 0, behind = 0}}, {branch = "stale", head = {short_sha = "9999999"}}}})
local worktrunk_results = test.new_set()
T["Worktrunk results"] = worktrunk_results
local function _2_()
  eq(worktrunk.parse_list(WT_JSON), {{path = "/repos/app", branch = "main", head = "abc123d", main = true, added = 0, deleted = 0}, {path = "/repos/app.feat", branch = "feature/login", head = "def456a", added = 12, deleted = 3, ahead = 2, behind = 5, base = "main"}, {path = "/repos/app.review", head = "0123abc", detached = true, added = 0, deleted = 0, ahead = 0, behind = 0, base = "main"}})
  return nil
end
worktrunk_results["reads worktrees with their status, skipping branch rows"] = _2_
local function _3_()
  eq(worktrunk.parse_list(""), nil)
  eq(worktrunk.parse_list("not json"), nil)
  eq(worktrunk.parse_list("{\"schema\": 2}"), nil)
  eq(worktrunk.parse_list("{\"items\": {}}"), nil)
  eq(worktrunk.parse_list("{\"items\": [null]}"), nil)
  eq(worktrunk.parse_list("{\"items\": [{\"worktree\": {\"path\": \"\"}}]}"), nil)
  eq(worktrunk.parse_list("{\"items\": []}"), {})
  return nil
end
worktrunk_results["rejects output it cannot read"] = _3_
local function _4_()
  local result, err = worktrunk.switch_result(nil, "launch failed")
  eq(result, nil)
  eq(err, "launch failed")
  result, err = worktrunk.switch_result({code = 2, stdout = "bad json"})
  eq(result, nil)
  eq(err, "Worktrunk failed: exit status 2")
  result, err = worktrunk.switch_result({code = 0, stdout = "{\"path\":\"\"}"})
  eq(result, nil)
  eq(vim.startswith(assert(err), "invalid Worktrunk JSON"), true)
  result, err = worktrunk.switch_result({code = 0, signal = 15, stdout = "{\"path\":\"/partial\"}"})
  eq(result, {path = "/partial"})
  eq(err, "Worktrunk failed: signal 15")
  return nil
end
worktrunk_results["a failed switch preserves its diagnostic even without a path"] = _4_
local function _5_()
  local result, err = worktrunk.switch_result({code = 1, stdout = "{\"path\": \"/repos/app.feat\", \"created_branch\": true}", stderr = "setup failed"})
  eq(result, {path = "/repos/app.feat", created_branch = true})
  eq(err, "Worktrunk failed: setup failed")
  return nil
end
worktrunk_results["preserves both a created path and its failure"] = _5_
T.status = test.new_set()
local function _6_()
  eq(pickers.worktree_status({added = 12, deleted = 3, ahead = 2, behind = 5, base = "main"}), "+12 -3 uncommitted \194\183 2 ahead, 5 behind main")
  return nil
end
T.status["spells out uncommitted lines and commits against the default branch"] = _6_
local function _7_()
  eq(pickers.worktree_status({added = 0, deleted = 4, ahead = 0, behind = 0, base = "main"}), "-4 uncommitted")
  eq(pickers.worktree_status({added = 7, deleted = 0}), "+7 uncommitted")
  eq(pickers.worktree_status({added = 0, deleted = 0, ahead = 3, behind = 0, base = "main"}), "3 ahead of main")
  eq(pickers.worktree_status({added = 0, deleted = 0, ahead = 0, behind = 1, base = "main"}), "1 behind main")
  return nil
end
T.status["leaves out zero counts"] = _7_
local function _8_()
  eq(pickers.worktree_status({path = "/r", branch = "main"}), "")
  eq(pickers.worktree_status({added = 0, deleted = 0, ahead = 0, behind = 0, base = "main"}), "")
  return nil
end
T.status["is empty for entries without counts and clean worktrees"] = _8_
local function _9_()
  eq(pickers.worktree_status({ahead = 1}), "1 ahead of the default branch")
  return nil
end
T.status["names the default branch generically when wt did not"] = _9_
T.labels = test.new_set()
local function _10_()
  eq(pickers.worktree_labels({{path = "/repos/app", branch = "main", added = 226, deleted = 10, ahead = 0, behind = 0}, {path = "/repos/app.feature", branch = "feature/login", ahead = 2, behind = 5, base = "main"}, {path = "/r", head = "abc123d", detached = true}, {path = "/d", detached = true}}, "/repos/app"), {"main           /repos/app          (current)  +226 -10 uncommitted", "feature/login  /repos/app.feature  2 ahead, 5 behind main", "abc123d        /r", "detached       /d"})
  return nil
end
T.labels["line up name and path columns, then marker and status"] = _10_
local function _11_()
  eq(pickers.worktree_labels({{path = "/a", branch = "main"}, {path = "/a.long", branch = "f"}}), {"main  /a", "f     /a.long"})
  return nil
end
T.labels["match entries without a root as plain columns"] = _11_
T.session_file = test.new_set()
local function _12_()
  local a = wt.session_file("/repos/app")
  local b = wt.session_file("/repos/app-feat")
  neq(a, b)
  eq(a, wt.session_file("/repos/app"))
  eq(string.find(vim.fs.basename(a), "/", 1, true), nil)
  return nil
end
T.session_file["is stable and distinct per root"] = _12_
local function _13_()
  local base = vim.fn.tempname()
  local old = (base .. "/old directory")
  local new = (base .. "/new directory")
  local source = wt.session_file(old)
  local target = wt.session_file(new)
  local function command(root)
    return ("cd " .. vim.fn.fnameescape(root))
  end
  eq(vim.fn.writefile({command(old)}, source), 0)
  eq(wt.move_session(old, old), true)
  eq(vim.fn.readfile(source), {command(old)})
  eq(wt.move_session(old, new), true)
  eq(vim.fn.filereadable(source), 0)
  eq(vim.fn.readfile(target), {command(new)})
  wt.delete_session(new)
  eq(vim.fn.filereadable(target), 0)
  return nil
end
T.session_file["relocation rewrites escaped paths and preserves a session moved to itself"] = _13_
local function _14_()
  local old = (vim.fn.tempname() .. "/repo")
  local new = (old .. "-renamed")
  local source = wt.session_file(old)
  local target = wt.session_file(new)
  eq(vim.fn.writefile({("cd " .. old), ("edit " .. old .. "/file.txt")}, source), 0)
  eq(wt.move_session(old, new), true)
  local lines = vim.fn.readfile(target)
  wt.delete_session(new)
  eq(lines, {("cd " .. new), ("edit " .. new .. "/file.txt")})
  return nil
end
T.session_file["relocation rewrites each occurrence only once when the old path is a prefix"] = _14_
local function _15_()
  local old = vim.fn.tempname()
  local new = vim.fn.tempname()
  local source = wt.session_file(old)
  local target = wt.session_file(new)
  eq(vim.fn.writefile({"saved layout"}, source), 0)
  eq(vim.fn.mkdir(target), 1)
  local moved, err = wt.move_session(old, new)
  local lines = vim.fn.readfile(source)
  wt.delete_session(old)
  vim.fn.delete(target, "d")
  eq(moved, nil)
  eq(err, "cannot relocate workspace session")
  eq(lines, {"saved layout"})
  return nil
end
T.session_file["a failed relocation keeps the source session available"] = _15_
T["in a live instance"] = live
local function _16_()
  local root
  local function _17_()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir((tmp .. "/proj/.git"), "p")
    vim.fn.mkdir((tmp .. "/proj/sub"), "p")
    vim.cmd.edit((tmp .. "/proj/sub/file.txt"))
    local got = require("config.worktrees").workspace_root()
    return {got = vim.uv.fs_realpath(got), want = vim.uv.fs_realpath((tmp .. "/proj"))}
  end
  root = child.lua_func(_17_)
  eq(root.got, root.want)
  return nil
end
live["workspace_root finds the vcs root"] = _16_
local function _18_()
  local root
  local function _19_()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir((tmp .. "/plain"), "p")
    vim.fn.chdir((tmp .. "/plain"))
    vim.cmd.enew()
    return {got = require("config.worktrees").workspace_root(), want = vim.uv.cwd()}
  end
  root = child.lua_func(_19_)
  eq(root.got, root.want)
  return nil
end
live["workspace_root falls back to cwd without vcs"] = _18_
local function _20_()
  local got
  local function _21_()
    local tmp = vim.fn.tempname()
    for _, repo in ipairs({"a", "b"}) do
      vim.fn.mkdir((tmp .. "/" .. repo .. "/.git"), "p")
    end
    tmp = assert(vim.uv.fs_realpath(tmp))
    vim.fn.chdir((tmp .. "/a"))
    vim.cmd.edit((tmp .. "/b/file.txt"))
    local wt0 = require("config.worktrees")
    return {workspace = (vim.uv.fs_realpath(wt0.workspace_root()) == (tmp .. "/b")), current = (vim.uv.fs_realpath(wt0.current_root()) == (tmp .. "/a"))}
  end
  got = child.lua_func(_21_)
  eq(got, {workspace = true, current = true})
  return nil
end
live["workspace_root follows the buffer, current_root the cwd"] = _20_
local function _22_()
  local got
  local function _23_()
    local wt0 = require("config.worktrees")
    local tmp = vim.fn.tempname()
    vim.fn.mkdir((tmp .. "/sub"), "p")
    vim.cmd.edit((tmp .. "/sub/file.txt"))
    local want = vim.uv.fs_realpath((tmp .. "/sub"))
    local named = (vim.uv.fs_realpath(wt0.buffer_dir()) == want)
    local by_handle = (vim.uv.fs_realpath(wt0.buffer_dir(vim.api.nvim_get_current_buf())) == want)
    vim.cmd.enew()
    return {named = named, by_handle = by_handle, nameless = (wt0.buffer_dir() == vim.uv.cwd())}
  end
  got = child.lua_func(_23_)
  eq(got, {named = true, by_handle = true, nameless = true})
  return nil
end
live["buffer_dir is the file directory, else cwd"] = _22_
local function _24_()
  local got
  local function _25_()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir((tmp .. "/active/.git"), "p")
    vim.fn.mkdir((tmp .. "/browse/.git"), "p")
    vim.fn.mkdir((tmp .. "/browse/sub"), "p")
    tmp = assert(vim.uv.fs_realpath(tmp))
    vim.cmd.cd(vim.fn.fnameescape((tmp .. "/active")))
    vim.cmd.edit(vim.fn.fnameescape((tmp .. "/browse/sub")))
    local listed_cwd = nil
    local function _26_(cwd)
      listed_cwd = cwd
      return {}
    end
    require("config.worktrunk")["list"] = _26_
    require("config.pickers").worktrees()
    local wt0 = require("config.worktrees")
    return {vim.bo.filetype, (wt0.buffer_dir() == (tmp .. "/browse/sub")), (wt0.workspace_root() == (tmp .. "/browse")), (wt0.current_root() == (tmp .. "/active")), (listed_cwd == (tmp .. "/active"))}
  end
  got = child.lua_func(_25_)
  eq(got, {"directory", true, true, true, true})
  return nil
end
live["browsing another repository keeps workspace selection anchored to the window cwd"] = _24_
local function setup_repo_with_fake_wt(output, code)
  local function _27_(output0, code0)
    local base = vim.fn.tempname()
    local repo = (base .. "/main")
    vim.fn.mkdir(repo, "p")
    local function git(...)
      local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t"}
      vim.list_extend(cmd, {...})
      vim.fn.system(cmd)
      return nil
    end
    git("init", "-q", "-b", "main")
    git("config", "user.name", "Worktree tests")
    git("config", "user.email", "worktrees@example.invalid")
    git("config", "commit.gpgsign", "false")
    git("config", "core.hooksPath", "/dev/null")
    git("commit", "-q", "--allow-empty", "-m", "init")
    git("worktree", "add", "-q", "-b", "feat", (base .. "/feat"))
    _G.repo = repo
    if output0 then
      local bin = (base .. "/bin")
      vim.fn.mkdir(bin, "p")
      vim.fn.writefile({output0}, (bin .. "/out.json"))
      vim.fn.writefile({"#!/bin/sh", ("cat \"" .. bin .. "/out.json\""), ("exit " .. code0)}, (bin .. "/wt"))
      vim.fn.setfperm((bin .. "/wt"), "rwxr-xr-x")
      vim.env.PATH = (bin .. ":" .. vim.env.PATH)
      return nil
    else
      return nil
    end
  end
  child.lua_func(_27_, (output or false), (code or 0))
  return nil
end
local function listed()
  local function _29_()
    local function _30_(e)
      return {branch = e.branch, ahead = (e.ahead or false)}
    end
    return vim.tbl_map(_30_, assert(require("config.worktrunk").list(_G.repo)))
  end
  return child.lua_func(_29_)
end
local function _31_()
  setup_repo_with_fake_wt(WT_JSON, 0)
  local function _32_()
    return require("config.worktrunk").available()
  end
  eq(child.lua_func(_32_), true)
  eq(listed(), {{branch = "main", ahead = false}, {branch = "feature/login", ahead = 2}, {ahead = 0}})
  return nil
end
live["list uses Worktrunk when wt is installed"] = _31_
local function _33_()
  setup_repo_with_fake_wt("{\"path\":\"/partial\",\"branch\":\"topic\",\"created_branch\":true}", 7)
  local function _34_()
    local wt0 = require("config.worktrunk")
    local result, err
    local function _35_()
      return wt0.create(_G.repo, {branch = "topic"})
    end
    result, err = vim.async.run(_35_):wait(5000)
    return {result, err}
  end
  eq(child.lua_func(_34_), {{path = "/partial", branch = "topic", created_branch = true}, "Worktrunk failed: exit status 7"})
  return nil
end
live["async creation returns the checkout alongside a failed hook"] = _33_
local function _36_()
  local function _37_()
    local wt0 = require("config.worktrunk")
    local root = vim.fn.tempname()
    local paths = {"bare", "one", "two", "pruned", "main"}
    for i, path in ipairs(paths) do
      paths[i] = (root .. "/" .. path)
      vim.fn.mkdir(paths[i], "p")
    end
    local records = {}
    for i, field in ipairs({"bare", "branch refs/heads/topic", "branch refs/heads/topic", "prunable missing", "branch refs/heads/main"}) do
      records[i] = ("worktree " .. paths[i] .. "\0" .. field .. "\0\0")
    end
    local calls = {}
    local timed_out = false
    local system = vim.system
    local function _38_(argv, opts)
      local function _39_(_, timeout)
        table.insert(calls, {argv[1], timeout, (opts.cwd == root), (opts.env and opts.env.COMPLETE)})
        if timed_out then
          return {code = 124, stdout = "ignored"}
        else
          local text = (((argv[1] == "git") and table.concat(records)) or "base\tDescription\n")
          return {code = 0, stdout = text}
        end
      end
      return {wait = _39_}
    end
    rawset(vim, "system", _38_)
    local targets = wt0.complete(root, {"switch", "--no-hooks", ""})
    local items_list = wt0.complete(root, {"switch", "--base", ""})
    timed_out = true
    local git_timeout = wt0.complete(root, {"switch", ""})
    local wt_timeout = wt0.complete(root, {"switch", "--branches", ""})
    rawset(vim, "system", system)
    return {vim.deep_equal(targets, {paths[2], paths[3], "main"}), items_list, git_timeout, wt_timeout, calls}
  end
  eq(child.lua_func(_37_), {true, {"base"}, {}, {}, {{"git", 150, true}, {"wt", 150, true, "fish"}, {"git", 150, true}, {"wt", 150, true, "fish"}}})
  return nil
end
live["completion bounds both waits and falls back to paths for ambiguous branches"] = _36_
local function _41_()
  setup_repo_with_fake_wt("boom", 1)
  local function _42_()
    local entries, err = require("config.worktrunk").list(_G.repo)
    return {(entries == nil), (string.find(assert(err), "Worktrunk failed", 1, true) ~= nil)}
  end
  eq(child.lua_func(_42_), {true, true})
  return nil
end
live["list reports a Worktrunk failure"] = _41_
local function _43_()
  setup_repo_with_fake_wt("not json", 0)
  local function _44_()
    local entries, err = require("config.worktrunk").list(_G.repo)
    return {(entries == nil), (string.find(assert(err), "invalid Worktrunk JSON", 1, true) ~= nil)}
  end
  eq(child.lua_func(_44_), {true, true})
  return nil
end
live["list reports unreadable Worktrunk output"] = _43_
local function _45_()
  setup_repo_with_fake_wt(nil)
  local function _46_()
    local function _47_()
      return false
    end
    require("config.worktrunk")["available"] = _47_
    return nil
  end
  child.lua_func(_46_)
  local function _48_()
    local entries, err = require("config.worktrunk").list(_G.repo)
    return {(entries == nil), (string.find(assert(err), "Worktrunk (wt) is required", 1, true) ~= nil)}
  end
  eq(child.lua_func(_48_), {true, true})
  return nil
end
live["missing Worktrunk is an explicit dependency error"] = _45_
local function _49_()
  local function _50_()
    local notice = nil
    local function _51_(message, level)
      notice = {message, level}
      return nil
    end
    vim.notify = _51_
    local function _52_()
      return false
    end
    require("config.worktrunk")["available"] = _52_
    require("config.pickers").worktrees()
    assert(notice)
    return {(string.find(notice[1], "Worktrunk (wt) is required", 1, true) ~= nil), notice[2]}
  end
  eq(child.lua_func(_50_), {true, vim.log.levels.ERROR})
  return nil
end
live["picker surfaces the missing dependency"] = _49_
local function _53_()
  eq(vim.fn.executable("wt"), 1, "Worktrunk is required")
  local help = vim.system({"wt", "--help"}, {text = true}):wait()
  local help_text = ((help.stdout or "") .. (help.stderr or ""))
  eq((help_text:find("worktrunk.dev", 1, true) ~= nil), true, "wt must be Worktrunk")
  eq(help.code, 0, help.stderr)
  setup_repo_with_fake_wt(nil)
  local got
  local function _54_()
    local feat = (vim.fs.dirname(_G.repo) .. "/feat")
    local path = (feat .. "/tracked.txt")
    local function git(...)
      local cmd = {"git", "-C", feat, "-c", "user.email=t@t", "-c", "user.name=t"}
      vim.list_extend(cmd, {...})
      local result = vim.system(cmd, {text = true}):wait()
      assert((result.code == 0), result.stderr)
      return nil
    end
    vim.fn.writefile({"first", "second", "third"}, path)
    git("add", "tracked.txt")
    git("commit", "-q", "-m", "feature commit")
    vim.fn.writefile({"FIRST", "second", "third", "fourth"}, path)
    local out = {}
    for _, entry in ipairs(assert(require("config.worktrunk").list(_G.repo))) do
      out[entry.branch] = {added = entry.added, deleted = entry.deleted, ahead = entry.ahead, behind = entry.behind, base = entry.base}
    end
    return out
  end
  got = child.lua_func(_54_)
  eq(got, {main = {added = 0, deleted = 0}, feat = {added = 2, deleted = 1, ahead = 1, behind = 0, base = "main"}})
  return nil
end
live["real Worktrunk reports uncommitted lines and branch divergence"] = _53_
local function _55_()
  local function _56_()
    return (vim.api.nvim_get_commands({}).Worktrees ~= nil)
  end
  eq(child.lua_func(_56_), true)
  return nil
end
live[":Worktrees command is registered"] = _55_
local function setup_wt_command()
  setup_repo_with_fake_wt(nil)
  local function _57_()
    local base = vim.fs.dirname(_G.repo)
    vim.env.WORKTRUNK_CONFIG_PATH = (base .. "/worktrunk.toml")
    vim.env.WORKTRUNK_SYSTEM_CONFIG_PATH = (base .. "/no-system.toml")
    vim.env.WORKTRUNK_WORKTREE_PATH = nil
    vim.fn.writefile({"worktree-path = \"../extra trees/{{ branch | sanitize }}\""}, vim.env.WORKTRUNK_CONFIG_PATH)
    vim.cmd.cd(_G.repo)
    _G.repo = vim.uv.cwd()
    local function _58_()
      _G.first_visit = vim.uv.cwd()
      return nil
    end
    require("config.worktrees")["on_first_visit"] = _58_
    return nil
  end
  child.lua_func(_57_)
  return nil
end
local function _59_()
  local function _60_()
    local calls = 0
    local function _61_()
      return {{branch = "main", path = vim.uv.cwd()}}
    end
    require("config.worktrunk")["list"] = _61_
    local function _62_(items, opts, choose)
      assert(((opts.kind == "worktree") and (#items == 1)))
      calls = (calls + 1)
      choose(nil)
      return nil
    end
    vim.ui.select = _62_
    local commands = require("config.worktrunk_command")
    commands.setup()
    commands.setup()
    local registered = vim.api.nvim_get_commands({})
    for name, nargs in pairs({Worktrees = "0", Wt = "*", WtCreate = "+", WtRemove = "*"}) do
      local cmd = assert(registered[name])
      assert(((cmd.nargs == nargs) and (cmd.bang == (name == "WtRemove"))), name)
      assert((cmd.desc and (cmd.desc ~= "")), name)
    end
    vim.cmd.Worktrees()
    vim.cmd.Wt()
    vim.cmd("Wt switch")
    return calls
  end
  eq(child.lua_func(_60_), 3)
  return nil
end
live["Worktrunk setup preserves command attributes and bare picker shortcuts"] = _59_
local function _63_()
  setup_repo_with_fake_wt("", 0)
  local function _64_()
    vim.cmd.cd(_G.repo)
    local jobstart = vim.fn.jobstart
    local notify = vim.notify
    local notices = {}
    local files = {}
    local function _65_(msg)
      table.insert(notices, msg)
      return nil
    end
    vim.notify = _65_
    local function _66_(argv)
      assert(((argv[1] == "sh") and (argv[4] == "wt") and (vim.fn.filereadable(argv[5]) == 0)))
      table.insert(files, argv[5])
      vim.fn.writefile({"partial output"}, argv[5])
      return -1
    end
    vim.fn.jobstart = _66_
    local win = vim.api.nvim_get_current_win()
    vim.cmd("Wt switch feat")
    vim.cmd("WtCreate topic")
    vim.fn.jobstart = jobstart
    vim.notify = notify
    assert(((#files == 2) and (files[1] ~= files[2])))
    return {(vim.api.nvim_get_current_win() == win), vim.fn.filereadable(files[1]), vim.fn.filereadable(files[2]), notices}
  end
  eq(child.lua_func(_64_), {true, 0, 0, {"Worktrunk: cannot start wt", "Worktrunk: cannot start wt"}})
  return nil
end
live["a failed launch releases the switch and cleans up its output file"] = _63_
local function _67_()
  setup_wt_command()
  local function _68_()
    local function has(line, candidate)
      return vim.tbl_contains(vim.fn.getcompletion(line, "cmdline"), candidate)
    end
    return {has("Wt sw", "switch"), has("Wt switch --cr", "--create"), has("Wt switch f", "feat"), has("Wt switch -c new --base ", "feat"), has("Wt switch -c new --base=ma", "--base=main"), has("Wt switch -c f", "feat"), has("WtCreate new --ba", "--base"), has("WtCreate new --base ", "feat"), has("WtCreate new --base=ma", "--base=main"), has("WtCreate f", "feat"), has("WtRemove f", "feat"), has("WtRemove! --force-d", "--force-delete")}
  end
  eq(child.lua_func(_68_), {true, true, true, true, true, false, true, true, true, false, true, true})
  return nil
end
live["Worktrunk commands complete subcommands, flags, branches, and bases"] = _67_
local function _69_()
  setup_wt_command()
  local function _70_()
    local function git(root, ...)
      local cmd = {"git", "-C", root, "-c", "user.email=t@t", "-c", "user.name=t"}
      local result = vim.system(vim.list_extend(cmd, {...}), {text = true}):wait()
      assert((result.code == 0), result.stderr)
      return nil
    end
    local base = vim.fs.dirname(_G.repo)
    local detached = (base .. "/detached worktree")
    local escaped = vim.fn.fnameescape(detached)
    git(_G.repo, "branch", "feat-unchecked")
    git(_G.repo, "worktree", "add", "-q", "--detach", detached)
    local other = (base .. "/other repo")
    vim.fn.mkdir(other, "p")
    git(other, "init", "-q", "-b", "other")
    git(other, "commit", "-q", "--allow-empty", "-m", "init")
    local function complete(line)
      return vim.fn.getcompletion(line, "cmdline")
    end
    local targets = complete("Wt switch ")
    table.sort(targets)
    local expected = {"main", "feat", escaped}
    table.sort(expected)
    local selected = complete(("Wt switch " .. vim.fn.fnameescape((base .. "/detached wor"))))
    assert((selected[1] == escaped), vim.inspect(selected))
    local explicit = complete(("Wt -C " .. vim.fn.fnameescape(other) .. " switch "))
    local flags = complete("Wt switch --no-hooks ")
    table.sort(flags)
    local fuzzy = complete("Wt switch eat")
    local branches = complete("Wt switch --branches feat-un")
    local bases = complete("WtCreate new --base feat-un")
    vim.cmd(("Wt switch " .. selected[1]))
    local function _71_()
      return (_G.first_visit ~= nil)
    end
    assert(vim.wait(5000, _71_))
    return {vim.deep_equal(targets, expected), explicit, vim.deep_equal(flags, expected), vim.tbl_contains(fuzzy, "feat"), vim.tbl_contains(branches, "feat-unchecked"), vim.tbl_contains(bases, "feat-unchecked"), (vim.uv.cwd() == detached)}
  end
  eq(child.lua_func(_70_), {true, {"other"}, true, true, true, true, true})
  return nil
end
live[":Wt switch completes existing checkouts and accepts an escaped detached path"] = _69_
local function _72_()
  setup_wt_command()
  local function _73_()
    local function git(root, ...)
      local cmd = {"git", "-C", root, "-c", "user.email=t@t", "-c", "user.name=t"}
      local result = vim.system(vim.list_extend(cmd, {...}), {text = true}):wait()
      assert((result.code == 0), result.stderr)
      return vim.trim(result.stdout)
    end
    local worktrees = require("config.worktrees")
    local base = vim.fs.dirname(_G.repo)
    git((base .. "/feat"), "commit", "-q", "--allow-empty", "-m", "a different base")
    local head = git((base .. "/feat"), "rev-parse", "HEAD")
    vim.fn.mkdir((_G.repo .. "/.config"), "p")
    vim.fn.writefile({"[pre-start]", "test = \"echo approved > marker\""}, (_G.repo .. "/.config/wt.toml"))
    vim.cmd("Wt switch -c topic --base feat")
    local term = vim.api.nvim_get_current_buf()
    local function _74_()
      return string.find(table.concat(vim.api.nvim_buf_get_lines(term, 0, -1, false), "\n"), "Allow and remember")
    end
    assert(vim.wait(5000, _74_))
    vim.api.nvim_chan_send(vim.bo[term].channel, "y\r")
    local function _75_()
      return (_G.first_visit ~= nil)
    end
    assert(vim.wait(5000, _75_))
    local target = (base .. "/extra trees/topic")
    return {(vim.uv.cwd() == target), (_G.first_visit == target), vim.fn.filereadable(worktrees.session_file(_G.repo)), (git(target, "rev-parse", "HEAD") == head), vim.fn.readfile((target .. "/marker"))[1]}
  end
  eq(child.lua_func(_73_), {true, true, 1, true, "approved"})
  return nil
end
live[":Wt creates and enters a worktree at the configured path after hook approval"] = _72_
local function _76_()
  setup_wt_command()
  local function _77_()
    local source = (_G.repo .. "/keep.txt")
    vim.fn.writefile({"restore me"}, source)
    vim.cmd.edit(source)
    vim.cmd("WtCreate topic --base feat")
    local function _78_()
      return (_G.first_visit ~= nil)
    end
    assert(vim.wait(5000, _78_))
    local target = (vim.fs.dirname(_G.repo) .. "/extra trees/topic")
    local entered = ((vim.uv.cwd() == target) and (_G.first_visit == target))
    local function _79_(items, opts, on_choice)
      local main
      local function _80_(item)
        return vim.startswith(opts.format_item(item), "main ")
      end
      main = vim.iter(items):find(_80_)
      assert(main, "main workspace missing from the picker")
      return on_choice(main)
    end
    vim.ui.select = _79_
    vim.cmd("Worktrees")
    return {entered, (vim.uv.cwd() == _G.repo), (vim.api.nvim_buf_get_name(0) == source)}
  end
  eq(child.lua_func(_77_), {true, true, true})
  return nil
end
live[":WtCreate enters the new workspace and the picker can restore the previous one"] = _76_
local function _81_()
  setup_wt_command()
  local function _82_()
    local notice = nil
    local function _83_(message)
      notice = message
      return nil
    end
    vim.notify = _83_
    vim.cmd("Wt switch --no-hooks -c incomplete --execute false")
    local function _84_()
      return (notice ~= nil)
    end
    assert(vim.wait(5000, _84_))
    local target = (vim.fs.dirname(_G.repo) .. "/extra trees/incomplete")
    return {(vim.uv.cwd() == _G.repo), vim.fn.isdirectory(target), (string.find(assert(notice), target, 1, true) ~= nil)}
  end
  eq(child.lua_func(_82_), {true, 1, true})
  return nil
end
live[":Wt reports a partially created worktree and stays in the workspace"] = _81_
local function _85_()
  setup_repo_with_fake_wt("", 0)
  local function _86_()
    vim.cmd.cd(_G.repo)
    local root = vim.uv.cwd()
    local notice = nil
    local function _87_(message)
      notice = message
      return nil
    end
    vim.notify = _87_
    vim.cmd("Wt switch --branches")
    local term = vim.api.nvim_get_current_buf()
    local function _88_()
      return not vim.api.nvim_buf_is_valid(term)
    end
    assert(vim.wait(5000, _88_))
    return {(vim.uv.cwd() == root), (notice == nil)}
  end
  eq(child.lua_func(_86_), {true, true})
  return nil
end
live[":Wt closes a cancelled Worktrunk picker"] = _85_
local function _89_()
  setup_wt_command()
  local function _90_()
    local notice = nil
    local function _91_(message)
      notice = message
      return nil
    end
    vim.notify = _91_
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"unsaved"})
    vim.cmd("Wt switch -c blocked")
    return {vim.api.nvim_get_current_line(), (vim.uv.cwd() == _G.repo), vim.fn.isdirectory((vim.fs.dirname(_G.repo) .. "/extra trees/blocked")), (string.find(assert(notice), "unsaved buffers", 1, true) ~= nil)}
  end
  eq(child.lua_func(_90_), {"unsaved", true, 0, true})
  return nil
end
live[":Wt leaves unsaved changes in place before creating a worktree"] = _89_
local function setup_inside_feature()
  setup_wt_command()
  local function _92_()
    local worktrees = require("config.worktrees")
    _G.feat = worktrees.canonical((vim.fs.dirname(_G.repo) .. "/feat"))
    local function _93_(root, ...)
      local cmd = {"git", "-C", root, "-c", "user.email=t@t", "-c", "user.name=t"}
      local result = vim.system(vim.list_extend(cmd, {...}), {text = true}):wait()
      assert((result.code == 0), result.stderr)
      return vim.trim(result.stdout)
    end
    _G.git = _93_
    local function _94_(path)
      local checkouts = require("config.worktrunk").checkouts(_G.repo)
      local function _95_(entry)
        return (worktrees.canonical(entry.path) == path)
      end
      return vim.iter(assert(checkouts)):any(_95_)
    end
    _G.registered = _94_
    vim.fn.writefile({"main"}, (_G.repo .. "/keep.txt"))
    vim.cmd.edit((_G.repo .. "/keep.txt"))
    assert(worktrees.switch(_G.feat))
    vim.fn.writefile({"feat"}, (_G.feat .. "/feat.txt"))
    _G.git(_G.feat, "add", "feat.txt")
    _G.git(_G.feat, "commit", "-q", "-m", "feature file")
    vim.cmd.edit((_G.feat .. "/feat.txt"))
    assert(worktrees.switch(_G.repo))
    assert(worktrees.switch(_G.feat))
    assert((vim.fn.filereadable(worktrees.session_file(_G.feat)) == 1))
    return nil
  end
  child.lua_func(_92_)
  return nil
end
local function _96_()
  setup_inside_feature()
  local function _97_()
    local worktrees = require("config.worktrees")
    local notice = nil
    local function _98_(message)
      notice = message
      return nil
    end
    vim.notify = _98_
    vim.cmd("WtRemove")
    local function _99_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _99_))
    local output = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    local main_buf = vim.api.nvim_win_get_buf(vim.fn.win_getid(1))
    local floating = (vim.api.nvim_win_get_config(0).relative ~= "")
    vim.api.nvim_feedkeys("q", "x", false)
    return {_G.registered(_G.feat), vim.fn.filereadable(worktrees.session_file(_G.feat)), (vim.api.nvim_buf_get_name(main_buf) == (_G.repo .. "/keep.txt")), floating, (output:find("feat", 1, true) ~= nil), (vim.api.nvim_win_get_config(0).relative == ""), (string.find(assert(notice), ("entered " .. _G.repo), 1, true) ~= nil), (output:find("cannot change directory", 1, true) == nil), (output:find("Switched to worktree for main", 1, true) ~= nil)}
  end
  eq(child.lua_func(_97_), {false, 0, true, true, true, true, true, true, true})
  return nil
end
live[":WtRemove leaves the removed workspace for main and keeps Worktrunk output"] = _96_
local function _100_()
  setup_inside_feature()
  local function _101_()
    vim.v.errmsg = ""
    vim.cmd("WtRemove --foreground")
    local function _102_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _102_))
    return {vim.fn.isdirectory(_G.feat), vim.v.errmsg}
  end
  eq(child.lua_func(_101_), {0, ""})
  return nil
end
live[":WtRemove leaves cleanly when the worktree directory is already gone"] = _100_
local function _103_()
  setup_inside_feature()
  local function _104_()
    vim.fn.writefile({"draft"}, (_G.feat .. "/untracked.txt"))
    vim.cmd("WtRemove")
    local term = vim.api.nvim_get_current_buf()
    vim.fn.jobwait({vim.bo[term].channel}, 10000)
    vim.wait(100)
    local kept = {(vim.uv.cwd() == _G.feat), _G.registered(_G.feat), vim.fn.filereadable((_G.feat .. "/untracked.txt"))}
    vim.cmd.close()
    vim.cmd("WtRemove!")
    local function _105_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _105_))
    return {kept, _G.registered(_G.feat)}
  end
  eq(child.lua_func(_104_), {{true, true, 1}, false})
  return nil
end
live[":WtRemove keeps a dirty worktree and :WtRemove! discards it"] = _103_
local function _106_()
  setup_inside_feature()
  local function _107_()
    local notices = {}
    local function _108_(message)
      return table.insert(notices, message)
    end
    vim.notify = _108_
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"unsaved"})
    local windows = #vim.api.nvim_list_wins()
    vim.cmd("WtRemove!")
    vim.cmd("Wt merge")
    vim.cmd("Wt step prune")
    local function _109_(m)
      return (m:find("unsaved buffers", 1, true) ~= nil)
    end
    return {#notices, vim.tbl_count(vim.tbl_filter(_109_, notices)), (#vim.api.nvim_list_wins() == windows), (vim.uv.cwd() == _G.feat), _G.registered(_G.feat), vim.api.nvim_get_current_line()}
  end
  eq(child.lua_func(_107_), {3, 3, true, true, true, "unsaved"})
  return nil
end
live["removing commands wait for unsaved buffers"] = _106_
local function _110_()
  setup_inside_feature()
  local function _111_()
    local worktrees = require("config.worktrees")
    assert(worktrees.switch(_G.repo))
    local session = worktrees.session_file(_G.feat)
    assert((vim.fn.filereadable(session) == 1))
    vim.cmd("Wt remove feat")
    local function _112_()
      return (vim.fn.filereadable(session) == 0)
    end
    assert(vim.wait(10000, _112_))
    return {(vim.uv.cwd() == _G.repo), _G.registered(_G.feat), vim.fn.filereadable(worktrees.session_file(_G.repo))}
  end
  eq(child.lua_func(_111_), {true, false, 1})
  return nil
end
live[":Wt remove of another worktree drops its session and stays put"] = _110_
local function _113_()
  setup_inside_feature()
  local function _114_()
    local worktrees = require("config.worktrees")
    _G.git(_G.feat, "commit", "-q", "--allow-empty", "-m", "feature work")
    local head = _G.git(_G.feat, "rev-parse", "HEAD")
    vim.cmd("Wt merge --yes --no-hooks --no-commit --no-rebase")
    local function _115_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _115_))
    return {(_G.git(_G.repo, "rev-parse", "main") == head), _G.registered(_G.feat), vim.fn.filereadable(worktrees.session_file(_G.feat))}
  end
  eq(child.lua_func(_114_), {true, false, 0})
  return nil
end
live[":Wt merge enters main once the merged worktree is deregistered"] = _113_
local function _116_()
  setup_inside_feature()
  local function _117_()
    local worktrees = require("config.worktrees")
    local dev = (vim.fs.dirname(_G.repo) .. "/dev")
    _G.git(_G.repo, "worktree", "add", "-q", "-b", "dev", dev)
    dev = worktrees.canonical(dev)
    _G.git(_G.feat, "commit", "-q", "--allow-empty", "-m", "feature work")
    local head = _G.git(_G.feat, "rev-parse", "HEAD")
    vim.cmd("Wt merge dev --yes --no-hooks --no-commit --no-rebase")
    local entered
    local function _118_()
      local cwd = vim.uv.cwd()
      return ((cwd ~= nil) and (worktrees.canonical(cwd) == dev))
    end
    entered = vim.wait(10000, _118_)
    return {entered, (_G.git(dev, "rev-parse", "HEAD") == head), _G.registered(_G.feat)}
  end
  eq(child.lua_func(_117_), {true, true, false})
  return nil
end
live[":Wt merge into another branch enters the worktree Worktrunk directs to"] = _116_
local function _119_()
  setup_inside_feature()
  local function _120_()
    local worktrees = require("config.worktrees")
    _G.git(_G.repo, "merge", "-q", "--ff-only", "feat")
    vim.cmd("Wt step prune --yes --min-age 0s")
    local function _121_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _121_))
    return {_G.registered(_G.feat), vim.fn.filereadable(worktrees.session_file(_G.feat))}
  end
  eq(child.lua_func(_120_), {false, 0})
  return nil
end
live[":Wt step prune leaves a merged current worktree for main"] = _119_
local function _122_()
  setup_inside_feature()
  local function _123_()
    vim.cmd.edit(vim.fn.fnameescape(_G.feat))
    assert((vim.bo.filetype == "directory"))
    local directory = vim.api.nvim_get_current_buf()
    vim.cmd("WtRemove")
    local function _124_()
      return (vim.uv.cwd() == _G.repo)
    end
    assert(vim.wait(10000, _124_))
    return {vim.api.nvim_buf_is_loaded(directory), _G.registered(_G.feat)}
  end
  eq(child.lua_func(_123_), {false, false})
  return nil
end
live["leaving a removed worktree unloads its open directory buffer"] = _122_
local function _125_()
  local function _126_()
    local base = vim.fn.tempname()
    local repo = (base .. "/main")
    vim.fn.mkdir(repo, "p")
    local function git(...)
      local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t"}
      vim.list_extend(cmd, {...})
      vim.fn.system(cmd)
      return nil
    end
    git("init", "-q", "-b", "main")
    vim.fn.writefile({"alpha"}, (repo .. "/a.txt"))
    git("add", ".")
    git("commit", "-q", "-m", "init")
    vim.cmd.cd(repo)
    local function _127_(items, opts, on_choice)
      _G.worktree_menu = {prompt = opts.prompt, label = opts.format_item(items[1])}
      on_choice(nil)
      return nil
    end
    vim.ui.select = _127_
    return nil
  end
  child.lua_func(_126_)
  local cwd = child.fn.getcwd()
  child.type_keys("<Space>W")
  local menu
  local function _128_()
    return _G.worktree_menu
  end
  menu = child.lua_func(_128_)
  local function _129_()
    return require("config.pickers").PROMPTS.worktrees
  end
  eq(menu.prompt, child.lua_func(_129_))
  eq(vim.endswith(menu.label, "(current)"), true)
  eq(child.fn.getcwd(), cwd)
  return nil
end
live["Space W shows the shared prompt and marks the active checkout"] = _125_
local function _130_()
  local dirs
  local function _131_()
    local workspaces = require("config.worktrees")
    local from = vim.fn.tempname()
    local to = vim.fn.tempname()
    vim.fn.mkdir(from, "p")
    vim.fn.mkdir(to, "p")
    vim.cmd.cd(from)
    local calls = {}
    local function _132_(opts)
      table.insert(calls, opts.cwd)
      return nil
    end
    require("fzf-lua")["files"] = _132_
    assert(workspaces.switch(to))
    assert(workspaces.switch(from))
    return {calls, workspaces.canonical(to)}
  end
  dirs = child.lua_func(_131_)
  eq(dirs[1], {dirs[2]})
  return nil
end
live["startup opens the file picker only on a first workspace visit"] = _130_
local function _133_()
  local result
  local function _134_()
    local worktrees = require("config.worktrees")
    local function _135_()
      return nil
    end
    worktrees.on_first_visit = _135_
    local base = vim.fn.tempname()
    local repo = (base .. "/main")
    vim.fn.mkdir(repo, "p")
    local function git(...)
      local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t"}
      vim.list_extend(cmd, {...})
      vim.fn.system(cmd)
      return nil
    end
    git("init", "-q", "-b", "main")
    vim.fn.writefile({"alpha"}, (repo .. "/a.txt"))
    git("add", ".")
    git("commit", "-q", "-m", "init")
    git("worktree", "add", "-q", (base .. "/feat"), "-b", "feat")
    vim.cmd.cd(repo)
    vim.cmd.edit((repo .. "/a.txt"))
    local ok1 = worktrees.switch((base .. "/feat"))
    local cwd_is_feat = (vim.uv.fs_realpath(assert(vim.uv.cwd())) == vim.uv.fs_realpath((base .. "/feat")))
    local first_visit_buffer = vim.api.nvim_buf_get_name(0)
    vim.cmd.edit((base .. "/feat/b.txt"))
    vim.cmd("silent write")
    local ok2 = worktrees.switch(repo)
    local back_in_main = vim.fs.basename(vim.api.nvim_buf_get_name(0))
    local ok3 = worktrees.switch((base .. "/feat"))
    local back_in_feat = vim.fs.basename(vim.api.nvim_buf_get_name(0))
    return {ok1 = ok1, ok2 = ok2, ok3 = ok3, cwd_is_feat = cwd_is_feat, first_visit_buffer = first_visit_buffer, back_in_main = back_in_main, back_in_feat = back_in_feat}
  end
  result = child.lua_func(_134_)
  eq(result.ok1, true)
  eq(result.cwd_is_feat, true)
  eq(result.first_visit_buffer, "")
  eq(result.ok2, true)
  eq(result.back_in_main, "a.txt")
  eq(result.ok3, true)
  eq(result.back_in_feat, "b.txt")
  return nil
end
live["switching round-trips workspaces"] = _133_
local function _136_()
  setup_wt_command()
  local function _137_()
    local workspaces = require("config.worktrees")
    local missing = (_G.repo .. "/missing")
    vim.cmd.edit((_G.repo .. "/a.txt"))
    vim.cmd.vsplit()
    local buf = vim.api.nvim_get_current_buf()
    local windows = vim.api.nvim_list_wins()
    local seen = {}
    local errors = {}
    local function _138_(ev)
      table.insert(seen, ev.match)
      return nil
    end
    vim.api.nvim_create_autocmd("User", {pattern = {"WorkspaceLeave", "WorkspaceSave", "WorkspaceEnter"}, callback = _138_})
    local notify = vim.notify
    local function _139_(msg, level)
      if ((level == vim.log.levels.ERROR) and msg:find(missing, 1, true)) then
        table.insert(errors, msg)
        return nil
      else
        return nil
      end
    end
    vim.notify = _139_
    local switched = workspaces.switch(missing)
    local saved = workspaces.session_file(_G.repo)
    local written = vim.fn.filereadable(saved)
    vim.fn.writefile({"keep this session"}, saved)
    local evacuated = workspaces.evacuate(_G.repo, missing)
    vim.notify = notify
    local contents = vim.fn.readfile(saved)
    workspaces.delete_session(_G.repo)
    return {switched, evacuated, written, contents, seen, #errors, (vim.uv.cwd() == _G.repo), (vim.api.nvim_get_current_buf() == buf), vim.deep_equal(windows, vim.api.nvim_list_wins())}
  end
  eq(child.lua_func(_137_), {false, false, 0, {"keep this session"}, {}, 2, true, true, true})
  return nil
end
live["an unavailable destination leaves buffers, sessions and hooks untouched"] = _136_
local function _141_()
  setup_wt_command()
  local function _142_()
    local workspaces = require("config.worktrees")
    local seen = {}
    local function _143_(ev)
      table.insert(seen, ev.match)
      return nil
    end
    vim.api.nvim_create_autocmd("User", {pattern = {"WorkspaceLeave", "WorkspaceSave", "WorkspaceEnter"}, callback = _143_})
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"unsaved"})
    local ok = workspaces.switch((_G.repo .. "/."))
    return {ok, seen, vim.bo.modified, vim.api.nvim_get_current_line(), (_G.first_visit == nil)}
  end
  eq(child.lua_func(_142_), {true, {}, true, "unsaved", true})
  return nil
end
live["the current workspace is a no-op even with an unsaved buffer"] = _141_
local function _144_()
  setup_wt_command()
  local function _145_()
    local worktrees = require("config.worktrees")
    local feat = worktrees.canonical((vim.fs.dirname(_G.repo) .. "/feat"))
    local seen = {}
    local function _146_(args)
      return table.insert(seen, {args.match, (args.data.root or args.data.from), args.data.to, vim.uv.cwd()})
    end
    vim.api.nvim_create_autocmd("User", {pattern = {"WorkspaceSave", "WorkspaceLeave", "WorkspaceEnter"}, callback = _146_})
    assert(worktrees.switch(feat))
    return {((seen[1][1] == "WorkspaceLeave") and (seen[1][2] == _G.repo) and (seen[1][3] == feat) and (seen[1][4] == _G.repo)), ((seen[2][1] == "WorkspaceSave") and (seen[2][2] == _G.repo)), ((seen[3][1] == "WorkspaceEnter") and (seen[3][2] == _G.repo) and (seen[3][3] == feat) and (seen[3][4] == feat)), #seen}
  end
  eq(child.lua_func(_145_), {true, true, true, 3})
  return nil
end
live["switching announces leave, save, and enter in order"] = _144_
local function _147_()
  setup_wt_command()
  local function _148_()
    local worktrees = require("config.worktrees")
    local feat = worktrees.canonical((vim.fs.dirname(_G.repo) .. "/feat"))
    assert(worktrees.switch(feat))
    local seen = {}
    local function _149_(args)
      return table.insert(seen, {args.match, args.data.from, args.data.to})
    end
    vim.api.nvim_create_autocmd("User", {pattern = {"WorkspaceSave", "WorkspaceLeave", "WorkspaceEnter"}, callback = _149_})
    assert(worktrees.evacuate(feat, _G.repo))
    local function _150_(event)
      return table.concat(event, " ")
    end
    return vim.tbl_map(_150_, seen)
  end
  local function _151_()
    return require("config.worktrees").canonical((vim.fs.dirname(_G.repo) .. "/feat"))
  end
  local function _152_()
    return _G.repo
  end
  local function _153_()
    return require("config.worktrees").canonical((vim.fs.dirname(_G.repo) .. "/feat"))
  end
  local function _154_()
    return _G.repo
  end
  eq(child.lua_func(_148_), {("WorkspaceLeave " .. child.lua_func(_151_) .. " " .. child.lua_func(_152_)), ("WorkspaceEnter " .. child.lua_func(_153_) .. " " .. child.lua_func(_154_))})
  return nil
end
live["leaving a removed worktree announces it without saving it"] = _147_
local function _155_()
  setup_wt_command()
  local function _156_()
    local feat = require("config.worktrees").canonical((vim.fs.dirname(_G.repo) .. "/feat"))
    local ran = nil
    local function _157_()
      ran = vim.uv.cwd()
      return nil
    end
    assert(require("config.worktrees").switch(feat, _157_))
    return {(ran == feat), (_G.first_visit == nil)}
  end
  eq(child.lua_func(_156_), {true, true})
  return nil
end
live["a switch can run its own first-visit action"] = _155_
local function _158_()
  local result
  local function _159_()
    local worktrees = require("config.worktrees")
    local function _160_()
      return nil
    end
    worktrees.on_first_visit = _160_
    local base = vim.fn.tempname()
    local repo = (base .. "/main")
    vim.fn.mkdir(repo, "p")
    local function git(...)
      local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t"}
      vim.list_extend(cmd, {...})
      vim.fn.system(cmd)
      return nil
    end
    git("init", "-q", "-b", "main")
    vim.fn.writefile({"alpha"}, (repo .. "/a.txt"))
    git("add", ".")
    git("commit", "-q", "-m", "init")
    git("worktree", "add", "-q", (base .. "/feat"), "-b", "feat")
    vim.cmd.cd(repo)
    vim.cmd.edit((repo .. "/a.txt"))
    vim.api.nvim_buf_set_lines(0, -1, -1, false, {"dirty"})
    local ok = worktrees.switch((base .. "/feat"))
    return {ok = ok, cwd_unchanged = (vim.uv.fs_realpath(assert(vim.uv.cwd())) == vim.uv.fs_realpath(repo)), still_modified = vim.bo.modified}
  end
  result = child.lua_func(_159_)
  eq(result.ok, false)
  eq(result.cwd_unchanged, true)
  eq(result.still_modified, true)
  return nil
end
live["switch is blocked while buffers are modified"] = _158_
return T
