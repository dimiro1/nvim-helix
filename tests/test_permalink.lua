-- Generated from fnl/tests/test_permalink.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local T = test.new_set()
local eq = test.expect.equality
local permalink = require("config.permalink")
local remote = test.new_set()
T.parse_remote = remote
local function _1_()
  return eq(permalink.parse_remote("git@github.com:dimiro1/demo.git"), {host = "github.com", path = "dimiro1/demo"})
end
remote["reads scp-like ssh remotes and strips .git"] = _1_
local function _2_()
  return eq(permalink.parse_remote("https://gitlab.com/group/sub/repo"), {host = "gitlab.com", path = "group/sub/repo"})
end
remote["reads https remotes with nested groups"] = _2_
local function _3_()
  return eq(permalink.parse_remote("ssh://git@codeberg.org:2222/dimiro1/dotfiles.git"), {host = "codeberg.org", path = "dimiro1/dotfiles"})
end
remote["reads ssh:// remotes, dropping user and port"] = _3_
local function _4_()
  eq(permalink.parse_remote("/local/bare/repo.git"), nil)
  return eq(permalink.parse_remote(""), nil)
end
remote["rejects what it cannot parse"] = _4_
local anchor = test.new_set()
T.anchor = anchor
local function _5_()
  return eq(permalink.anchor(permalink.hosts[1], nil), "")
end
anchor["is empty without a range"] = _5_
local function _6_()
  for _, spec in ipairs(permalink.hosts) do
    eq(permalink.anchor(spec, {7, 7}), "#L7", spec.name)
  end
  return nil
end
anchor["uses the shared single-line form on every host"] = _6_
local function _7_()
  local hosts
  do
    local tbl_21_ = {}
    for _, spec in ipairs(permalink.hosts) do
      local k_22_, v_23_ = spec.name, spec
      if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
        tbl_21_[k_22_] = v_23_
      else
      end
    end
    hosts = tbl_21_
  end
  eq(permalink.anchor(hosts.GitHub, {3, 9}), "#L3-L9")
  eq(permalink.anchor(hosts.Codeberg, {3, 9}), "#L3-L9")
  eq(permalink.anchor(hosts.GitLab, {3, 9}), "#L3-9")
  return eq(permalink.anchor(hosts.GitHub, {9, 3}), "#L3-L9")
end
anchor["formats ranges per host and normalizes order"] = _7_
local build = test.new_set()
T.build = build
local function _9_()
  return eq(permalink.build("git@github.com:dimiro1/demo.git", {path = "lua/config/permalink.lua", commit = "abc123", range = {3, 3}}), "https://github.com/dimiro1/demo/blob/abc123/lua/config/permalink.lua#L3")
end
build["assembles a github blob url"] = _9_
local function _10_()
  return eq(permalink.build("https://gitlab.com/group/repo.git", {path = "src/a.lua", commit = "abc123", range = {10, 20}}), "https://gitlab.com/group/repo/-/blob/abc123/src/a.lua#L10-20")
end
build["assembles a gitlab url with /-/blob and its range style"] = _10_
local function _11_()
  return eq(permalink.build("git@codeberg.org:dimiro1/.emacs.d.git", {path = "user-lisp/d1-git-permalink.el", commit = "abc123", range = {10, 20}}), "https://codeberg.org/dimiro1/.emacs.d/src/commit/abc123/user-lisp/d1-git-permalink.el#L10-L20")
end
build["assembles a codeberg src/commit url"] = _11_
local function _12_()
  return eq(permalink.build("git@github.com:u/r.git", {path = "dir with space/\206\187#1?%.lua", commit = "abc"}), "https://github.com/u/r/blob/abc/dir%20with%20space/%CE%BB%231%3F%25.lua")
end
build["percent-encodes path bytes that hosts misread"] = _12_
local function _13_()
  return eq(permalink.build("git@github.com:u/r.git", {}), "https://github.com/u/r")
end
build["returns the repository root url without a path"] = _13_
local function _14_()
  local function fails(origin, options, message)
    local url, err = permalink.build(origin, options)
    eq(url, nil)
    return eq(err, message)
  end
  fails("git@bitbucket.org:u/r.git", {}, "unsupported git host: bitbucket.org")
  fails("not a remote", {}, "cannot parse git remote: not a remote")
  return fails("git@github.com:u/r.git", {path = "a.txt"}, "no commit to pin the link to")
end
build["fails on unsupported hosts, unparseable remotes, missing commit"] = _14_
local live, child = dofile("tests/helpers/editor.lua")
T["in a live instance"] = live
local function record_messages()
  _G.messages = {}
  local function _15_(msg, level)
    return table.insert(_G.messages, {msg = msg, level = level})
  end
  vim.notify = _15_
  return nil
end
local function last_message()
  local function _16_()
    return _G.messages[#_G.messages]
  end
  return child.lua_func(_16_)
end
local function prepare_repo()
  local clip = {}
  local function copy(lines)
    clip = lines
    return nil
  end
  local function paste()
    return clip
  end
  vim.g.clipboard = {name = "fake", copy = {["+"] = copy, ["*"] = copy}, paste = {["+"] = paste, ["*"] = paste}}
  local repo = vim.fn.tempname()
  vim.fn.mkdir(repo, "p")
  local function git(...)
    local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"}
    local out = vim.fn.systemlist(vim.list_extend(cmd, {...}))
    assert((vim.v.shell_error == 0), table.concat(out, "\n"))
    return out
  end
  git("init", "-q", "-b", "main")
  vim.fn.writefile({"one", "two", "three", "four", "five"}, (repo .. "/a.txt"))
  git("add", ".")
  git("commit", "-q", "-m", "init")
  git("remote", "add", "origin", "git@github.com:dimiro1/demo.git")
  vim.cmd.edit((repo .. "/a.txt"))
  return git("rev-parse", "HEAD")[1]
end
local function expected_link(anchor_text)
  child.lua_func(record_messages)
  local sha = child.lua_func(prepare_repo)
  return ("https://github.com/dimiro1/demo/blob/" .. sha .. "/a.txt#" .. anchor_text)
end
local function intercept_browser()
  local function _17_(url)
    vim.g.opened = url
    return nil
  end
  vim.ui.open = _17_
  return nil
end
local function copy_link()
  local function _18_()
    return require("config.permalink").copy()
  end
  return child.lua_func(_18_)
end
local function _19_()
  eq(child.fn.exists(":Permalink"), 2)
  return eq(child.fn.getcompletion("Permalink ", "cmdline"), {"copy", "open"})
end
live[":Permalink registers both actions for completion"] = _19_
local function _20_()
  local function mapped_3f(lhs, mode)
    return not vim.tbl_isempty(vim.fn.maparg(lhs, mode, false, true))
  end
  for _, lhs in ipairs({"<Leader>l", "<Leader>L"}) do
    for _0, mode in ipairs({"n", "x"}) do
      eq(child.lua_func(mapped_3f, lhs, mode), true, (mode .. " " .. lhs))
    end
  end
  return nil
end
live["space-l and space-L are mapped in normal and visual mode"] = _20_
local function _21_()
  local expected = expected_link("L3")
  child.api.nvim_win_set_cursor(0, {3, 0})
  copy_link()
  eq(child.fn.getreg("+"), expected)
  return eq(last_message(), {msg = ("copied permalink: " .. expected)})
end
live["copy pins the cursor line to the head commit"] = _21_
local function _22_()
  local expected = expected_link("L2-L4")
  child.type_keys("2gg", "V", "2j", " l")
  eq(child.fn.getreg("+"), expected)
  return eq(child.fn.mode(), "n")
end
live["visual space-l copies the line range and leaves visual mode"] = _22_
local function _23_()
  local expected = expected_link("L2-L4")
  child.lua_func(intercept_browser)
  child.type_keys("4gg", "<C-v>", "2k")
  local function _24_()
    return require("config.permalink").current_range()
  end
  eq(child.lua_func(_24_), {4, 2})
  child.type_keys(" L")
  eq(child.g.opened, expected)
  return eq(child.fn.mode(), "n")
end
live["visual space-L opens a reversed block selection in line order"] = _23_
local function _25_()
  local expected = expected_link("L2-L4")
  child.cmd("2,4Permalink")
  return eq(child.fn.getreg("+"), expected)
end
live[":Permalink takes a command range"] = _25_
local function _26_()
  local expected = expected_link("L5")
  child.lua_func(intercept_browser)
  child.api.nvim_win_set_cursor(0, {5, 0})
  local function _27_()
    return require("config.permalink").open()
  end
  child.lua_func(_27_)
  return eq(child.g.opened, expected)
end
live["open routes through vim.ui.open"] = _26_
local function _28_()
  local expected = expected_link("L1-L3")
  local function _29_()
    local function _30_(url)
      vim.g.opened = url
      return nil, "browser unavailable"
    end
    vim.ui.open = _30_
    _G.messages = {}
    return nil
  end
  child.lua_func(_29_)
  child.cmd("1,3Permalink open")
  eq(child.g.opened, expected)
  local function _31_()
    return _G.messages
  end
  return eq(child.lua_func(_31_), {{msg = "browser unavailable", level = vim.log.levels.ERROR}})
end
live[":Permalink open reports browser failure without claiming success"] = _28_
local function _32_()
  local expected = expected_link("L1")
  child.fn.writefile({"six"}, child.fn.expand("%:p"), "a")
  copy_link()
  local message = last_message()
  eq(message.level, vim.log.levels.WARN)
  eq((message.msg:find("uncommitted changes", 1, true) ~= nil), true)
  return eq(child.fn.getreg("+"), expected)
end
live["uncommitted changes downgrade the link with a warning"] = _32_
local function _33_()
  child.lua_func(record_messages)
  copy_link()
  eq(last_message(), {msg = "buffer has no file", level = vim.log.levels.ERROR})
  local function open_file(name, init_3f)
    local dir = child.fn.tempname()
    child.fn.mkdir(dir, "p")
    if init_3f then
      child.fn.systemlist({"git", "-C", dir, "init", "-q"})
    else
    end
    local file = vim.fs.joinpath(dir, name)
    child.fn.writefile({"x"}, file)
    return child.cmd(("edit " .. child.fn.fnameescape(file)))
  end
  open_file("plain.txt", false)
  copy_link()
  eq(last_message().msg, "not in a git repository")
  open_file("a.txt", true)
  copy_link()
  return eq(last_message().msg, "no 'origin' remote")
end
live["errors are reported, not thrown"] = _33_
return T
