-- Generated from fnl/tests/test_git.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local git = require("config.git")
local T = test.new_set()
local eq = test.expect.equality
local function repository()
  local root = (vim.fn.tempname() .. "/project with spaces")
  vim.fn.mkdir(root, "p")
  assert(git.sync(root, "init", "-q", "-b", "main"))
  return root
end
local function _1_()
  local root = repository()
  local url = "https://github.com/example/fork.git"
  assert(git.sync(root, "remote", "add", "origin", url))
  eq(git.origin(root), url)
  local function _2_()
    return git.origin(root, git.run)
  end
  eq(vim.async.run(_2_):wait(5000), url)
  local output, err = git.head(root)
  eq(output, nil)
  eq(type(err), "string")
  eq(git.branch(root), "main")
  return nil
end
T["sync and async queries read the same origin from the requested repository"] = _1_
local function _3_()
  local base = vim.fn.tempname()
  local root = (base .. "/checkout")
  local head = (base .. "/metadata/HEAD")
  vim.fn.mkdir(root, "p")
  vim.fn.mkdir((base .. "/metadata"), "p")
  vim.fn.writefile({"gitdir: ../metadata"}, (root .. "/.git"))
  eq(git.branch(root), nil)
  vim.fn.writefile({"ref: refs/heads/topic/one"}, head)
  local statusline = require("config.statusline")
  eq(statusline.detect_branch(root), "topic/one")
  vim.fn.writefile({"1234567890abcdef"}, head)
  eq(git.branch(root), "1234567")
  return nil
end
T["relative gitdir pointers resolve against the worktree and tolerate a missing HEAD"] = _3_
local function _4_()
  local root = repository()
  vim.fn.writefile({"original"}, (root .. "/[a].txt"))
  assert(git.sync(root, "add", "--", "[a].txt"))
  assert(git.sync(root, "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "core.hooksPath=/dev/null", "commit", "--no-gpg-sign", "-qm", "init"))
  vim.fn.writefile({"untracked"}, (root .. "/a.txt"))
  local permalink = require("config.permalink")
  eq(permalink.dirty(root, "[a].txt"), false)
  eq(git.dirty(root, "a.txt"), true)
  vim.fn.writefile({"modified"}, (root .. "/[a].txt"))
  eq(git.dirty(root, "[a].txt"), true)
  return nil
end
T["a clean permalink path containing glob characters does not match dirty neighbors"] = _4_
local function _5_()
  local root = repository()
  vim.fn.writefile({"*.tmp"}, (root .. "/.gitignore"))
  for _, name in ipairs({"a\nb.tmp", "a\tb.tmp", "keep.txt"}) do
    vim.fn.writefile({}, (root .. "/" .. name))
  end
  local explorer = require("config.explorer")
  eq(explorer.dir_entries(root), {"../", ".gitignore", "keep.txt"})
  return nil
end
T["the explorer honors ignores for filenames containing newlines and tabs"] = _5_
local function _6_()
  local root = repository()
  local env = {GIT_INDEX_FILE = vim.fn.tempname()}
  local name = " a\nb "
  vim.fn.writefile({}, (root .. "/" .. name))
  assert(git.raw(root, env, "add", "--", name))
  eq(git.raw(root, env, "ls-files", "-z"), (name .. "\0"))
  eq(git.raw(root, nil, "ls-files", "-z"), "")
  return nil
end
T["a temporary index preserves raw filenames and leaves the normal index alone"] = _6_
return T
