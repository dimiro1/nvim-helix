-- Generated from fnl/tests/test_claude.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local eq = test.expect.equality
local child = test.new_child_neovim()
local function prepare()
  local base = vim.fn.tempname()
  local repo = (base .. "/main")
  local feat = (base .. "/feat")
  vim.fn.mkdir(repo, "p")
  local function git(...)
    local cmd = {"git", "-C", repo, "-c", "user.email=t@t", "-c", "user.name=t", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"}
    local result = vim.system(vim.list_extend(cmd, {...}), {text = true}):wait()
    return assert((result.code == 0), result.stderr)
  end
  git("init", "-q", "-b", "main")
  git("commit", "-q", "--allow-empty", "-m", "init")
  git("worktree", "add", "-q", "-b", "feat", feat)
  local worktrees = require("config.worktrees")
  local function _1_()
    return nil
  end
  worktrees.on_first_visit = _1_
  vim.cmd.cd(repo)
  local bin = (base .. "/bin")
  local log = (bin .. "/log")
  local executable = (bin .. "/claude")
  vim.fn.mkdir(bin, "p")
  vim.fn.writefile({"#!/bin/sh", ("echo \"$(pwd -P) $*\" >> " .. vim.fn.shellescape(log)), "exec sleep 600"}, executable)
  vim.fn.setfperm(executable, "rwxr-xr-x")
  local terminal = require("claudecode.terminal")
  terminal.setup({provider = "native"}, executable)
  local function starts(count)
    local function _2_()
      return ((1 == vim.fn.filereadable(log)) and (#vim.fn.readfile(log) >= count))
    end
    assert(vim.wait(5000, _2_))
    return vim.tbl_map(vim.trim, vim.fn.readfile(log))
  end
  _G.workspace = {repo = worktrees.canonical(repo), feat = worktrees.canonical(feat), log = log, starts = starts, worktrees = worktrees, terminal = terminal}
  return nil
end
local function restart()
  child.restart({"-u", "init.lua"})
  return child.lua_func(prepare)
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local function _3_()
  local result
  local function _4_()
    local terminal = _G.workspace.terminal
    local worktrees = _G.workspace.worktrees
    local repo = _G.workspace.repo
    local feat = _G.workspace.feat
    local starts = _G.workspace.starts
    local log = _G.workspace.log
    terminal.open()
    starts(1)
    local first = terminal.get_active_terminal_bufnr()
    assert(worktrees.switch(feat))
    local launches = starts(2)
    local second = terminal.get_active_terminal_bufnr()
    local saved = table.concat(vim.fn.readfile(worktrees.session_file(repo)), "\n")
    local hidden = (vim.fn.bufwinid(second) == -1)
    vim.cmd("ClaudeCode")
    return {(launches[1] == vim.uv.fs_realpath(repo)), (launches[2] == (vim.uv.fs_realpath(feat) .. " --continue")), vim.api.nvim_buf_is_valid(first), ((second ~= nil) and (second ~= first)), (saved:find("term://", 1, true) == nil), hidden, (vim.fn.bufwinid(second) ~= -1), #vim.fn.readfile(log)}
  end
  result = child.lua_func(_4_)
  eq(result, {true, true, false, true, true, true, true, 2})
  return nil
end
T["a switch restarts a running Claude hidden in the target, continuing there"] = _3_
local function _5_()
  local function _6_()
    local terminal = _G.workspace.terminal
    local worktrees = _G.workspace.worktrees
    local feat = _G.workspace.feat
    local repo = _G.workspace.repo
    local starts = _G.workspace.starts
    assert(worktrees.switch(feat))
    terminal.open()
    starts(1)
    assert(worktrees.evacuate(feat, repo))
    return (starts(2)[2] == (vim.uv.fs_realpath(repo) .. " --continue"))
  end
  eq(child.lua_func(_6_), true)
  return nil
end
T["leaving a removed worktree restarts Claude in the main one"] = _5_
local function _7_()
  local function _8_()
    local worktrees = _G.workspace.worktrees
    local feat = _G.workspace.feat
    local log = _G.workspace.log
    assert(worktrees.switch(feat))
    vim.wait(200)
    return {(require("config.claude").running() == nil), vim.fn.filereadable(log)}
  end
  eq(child.lua_func(_8_), {true, 0})
  return nil
end
T["a switch starts no Claude when none was running"] = _7_
local function _9_()
  local result
  local function _10_()
    local claude = require("config.claude")
    local terminal = _G.workspace.terminal
    local starts = _G.workspace.starts
    local worktrees = _G.workspace.worktrees
    local feat = _G.workspace.feat
    terminal.open()
    starts(1)
    local function _11_()
      assert(not claude.running())
      claude.setup()
      return claude.setup()
    end
    vim.api.nvim_create_autocmd("User", {pattern = "WorkspaceSave", once = true, callback = _11_})
    assert(worktrees.switch(feat))
    local launches = starts(2)
    local buf = terminal.get_active_terminal_bufnr()
    vim.api.nvim_exec_autocmds("User", {pattern = "WorkspaceEnter"})
    return {#vim.api.nvim_get_autocmds({group = "config.claude"}), #launches, (launches[2] == (vim.uv.fs_realpath(feat) .. " --continue")), (buf == terminal.get_active_terminal_bufnr()), (vim.fn.bufwinid(buf) == -1)}
  end
  result = child.lua_func(_10_)
  eq(result, {2, 2, true, true, true})
  return nil
end
T["repeating setup during a switch keeps exactly one pending restart"] = _9_
local function _12_()
  local patterns
  local function _13_()
    local function _14_(autocmd)
      return autocmd.pattern
    end
    return vim.tbl_map(_14_, vim.api.nvim_get_autocmds({group = "config.claude"}))
  end
  patterns = child.lua_func(_13_)
  table.sort(patterns)
  eq(patterns, {"WorkspaceEnter", "WorkspaceLeave"})
  return nil
end
T["the integration listens only to workspace leave and enter"] = _12_
return T
