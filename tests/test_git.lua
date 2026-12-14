local git = require('config.git')
local eq = MiniTest.expect.equality
local T = MiniTest.new_set()

local function repository()
  local root = vim.fn.tempname() .. '/project with spaces'
  vim.fn.mkdir(root, 'p')
  assert(git.sync(root, 'init', '-q', '-b', 'main'))
  return root
end

T['sync and async queries read the same origin from the requested repository'] = function()
  local root = repository()
  local url = 'https://github.com/example/fork.git'
  assert(git.sync(root, 'remote', 'add', 'origin', url))
  eq(git.origin(root), url)
  eq(vim.async.run(function() return git.origin(root, git.run) end):wait(5000), url)
  local output, err = git.head(root)
  eq(output, nil)
  eq(type(err), 'string')
  eq(git.branch(root), 'main')
end

T['relative gitdir pointers resolve against the worktree and tolerate a missing HEAD'] = function()
  local base = vim.fn.tempname()
  local root = base .. '/checkout'
  vim.fn.mkdir(root, 'p')
  vim.fn.mkdir(base .. '/metadata', 'p')
  vim.fn.writefile({ 'gitdir: ../metadata' }, root .. '/.git')
  eq(git.branch(root), nil)
  vim.fn.writefile({ 'ref: refs/heads/topic/one' }, base .. '/metadata/HEAD')
  eq(require('config.statusline').detect_branch(root), 'topic/one')
  vim.fn.writefile({ '1234567890abcdef' }, base .. '/metadata/HEAD')
  eq(git.branch(root), '1234567')
end

T['a clean permalink path containing glob characters does not match dirty neighbors'] = function()
  local root = repository()
  vim.fn.writefile({ 'original' }, root .. '/[a].txt')
  assert(git.sync(root, 'add', '--', '[a].txt'))
  assert(git.sync(root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
    '-c', 'core.hooksPath=/dev/null', 'commit', '--no-gpg-sign', '-qm', 'init'))
  vim.fn.writefile({ 'untracked' }, root .. '/a.txt')
  eq(require('config.permalink').dirty(root, '[a].txt'), false)
  eq(git.dirty(root, 'a.txt'), true)
  vim.fn.writefile({ 'modified' }, root .. '/[a].txt')
  eq(git.dirty(root, '[a].txt'), true)
end

T['the explorer honors ignores for filenames containing newlines and tabs'] = function()
  local root = repository()
  vim.fn.writefile({ '*.tmp' }, root .. '/.gitignore')
  for _, name in ipairs({ 'a\nb.tmp', 'a\tb.tmp', 'keep.txt' }) do
    vim.fn.writefile({}, root .. '/' .. name)
  end
  eq(require('config.explorer').dir_entries(root), { '../', '.gitignore', 'keep.txt' })
end

T['a temporary index preserves raw filenames and leaves the normal index alone'] = function()
  local root = repository()
  local env = { GIT_INDEX_FILE = vim.fn.tempname() }
  local name = ' a\nb '
  vim.fn.writefile({}, root .. '/' .. name)
  assert(git.raw(root, env, 'add', '--', name))
  eq(git.raw(root, env, 'ls-files', '-z'), name .. '\0')
  eq(git.raw(root, nil, 'ls-files', '-z'), '')
end

return T
