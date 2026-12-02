-- Runs inside a child with the real config. Only gh is replaced; Git,
-- sessions, the public commands, and persistent state are the production code.
local H = {}

function H.capture_notice(message, level)
  H.notifications[#H.notifications + 1] = { message = message, level = level }
end

function H.first_visit() end

function H.configure_worktrunk()
  H.old_wt_env = {}
  for _, name in ipairs({ 'WORKTRUNK_CONFIG_PATH', 'WORKTRUNK_SYSTEM_CONFIG_PATH', 'WORKTRUNK_WORKTREE_PATH' }) do
    H.old_wt_env[name] = vim.env[name] or false
  end
  vim.env.WORKTRUNK_CONFIG_PATH = H.base .. '/worktrunk.toml'
  vim.env.WORKTRUNK_SYSTEM_CONFIG_PATH = H.base .. '/no-system.toml'
  vim.env.WORKTRUNK_WORKTREE_PATH = nil
end

function H.path(number)
  return H.repo .. '.review-pr-' .. number
end

function H.setup(base)
  H.base = base or vim.fn.tempname()
  H.repo = H.base .. '/builder'
  H.remote = H.base .. '/remote.git'
  H.fixtures = H.base .. '/fixtures'
  H.bin = H.base .. '/bin'
  for _, dir in ipairs({ H.repo, H.fixtures, H.bin }) do vim.fn.mkdir(dir, 'p') end
  H.old_path = vim.env.PATH
  H.configure_worktrunk()
  local function run(argv)
    local out = vim.system(argv, { text = true }):wait()
    assert(out.code == 0, out.stderr)
    return vim.trim(out.stdout or '')
  end
  function H.git(...)
    return run({ 'git', '-C', H.repo, ... })
  end
  function H.json(name, value)
    vim.fn.writefile({ vim.json.encode(value) }, H.fixtures .. '/' .. name)
  end
  function H.read_json(name)
    return vim.json.decode(table.concat(vim.fn.readfile(H.fixtures .. '/' .. name), '\n'))
  end
  run({ 'git', 'init', '-q', '--bare', H.remote })
  H.git('init', '-q', '-b', 'main', '--template=')
  H.git('config', 'user.name', 'Review tests')
  H.git('config', 'user.email', 'review@example.invalid')
  H.git('config', 'commit.gpgsign', 'false')
  H.git('config', 'core.hooksPath', '/dev/null')
  vim.fn.writefile({ 'one', 'two', 'three' }, H.repo .. '/a.txt')
  vim.fn.writefile({ 'delete later' }, H.repo .. '/deleted.txt')
  H.git('add', '.')
  H.git('commit', '-qm', 'base')
  H.main = H.git('rev-parse', 'HEAD')
  local parent = H.main
  H.heads = {}
  for _, number in ipairs({ 125, 103, 141, 112 }) do
    H.git('checkout', '-qb', 'layer-' .. number)
    if number == 125 then
      vim.fn.writefile({ 'layer one', 'two', 'three' }, H.repo .. '/a.txt')
      vim.fn.writefile({ 'new file' }, H.repo .. '/added.txt')
    elseif number == 103 then
      vim.fn.writefile({ 'closed layer' }, H.repo .. '/closed.txt')
    elseif number == 141 then
      vim.fn.writefile({ 'layer one', 'two', 'layer three' }, H.repo .. '/a.txt')
      vim.fn.delete(H.repo .. '/deleted.txt')
    else
      vim.fn.writefile({ 'last layer' }, H.repo .. '/last.txt')
    end
    H.git('add', '-A')
    H.git('commit', '-qm', 'layer ' .. number)
    local head = H.git('rev-parse', 'HEAD')
    H.heads[tostring(number)] = head
    H.json('pr-' .. number .. '.json', { number = number, state = 'open',
      head = { sha = head }, base = { sha = parent } })
    parent = head
  end
  H.git('remote', 'add', 'origin', H.remote)
  H.git('push', '-q', '--all', 'origin')
  local builder = H.repo
  function H.advance_pr(number, edit)
    local branch = 'layer-' .. number
    local function git(...)
      return run({ 'git', '-C', builder, ... })
    end
    git('checkout', '-q', branch)
    edit(builder)
    git('add', '-A')
    git('commit', '-qm', 'update PR ' .. number)
    git('push', '-q', 'origin', branch)
    local fixture = 'pr-' .. number .. '.json'
    local pr = H.read_json(fixture)
    pr.head.sha = git('rev-parse', 'HEAD')
    H.json(fixture, pr)
    return pr.head.sha
  end
  H.repo = H.base .. '/source'
  run({ 'git', '-c', 'core.hooksPath=/dev/null', 'clone', '-q', '--template=',
    '--no-local', '--single-branch', '--branch', 'main', H.remote, H.repo })
  -- Worktrunk commits a backup of the dirty review worktree before removing it;
  -- CI runners have no global identity to fall back on.
  H.git('config', 'user.name', 'Review tests')
  H.git('config', 'user.email', 'review@example.invalid')
  H.git('config', 'commit.gpgsign', 'false')
  -- The review source starts with only main. PR commits must really be fetched.
  assert(vim.system({ 'git', '-C', H.repo, 'cat-file', '-e', H.heads['125'] }):wait().code ~= 0)
  for _, name in ipairs({ 'stack.json', 'page1.json', 'page2.json' }) do
    vim.fn.writefile(vim.fn.readfile('tests/fixtures/review/' .. name), H.fixtures .. '/' .. name)
  end
  vim.fn.writefile({ H.remote }, H.fixtures .. '/remote')
  vim.fn.writefile(vim.fn.readfile('tests/helpers/fake-gh.py'), H.bin .. '/gh')
  vim.uv.fs_chmod(H.bin .. '/gh', 493)
  vim.env.PATH = H.bin .. ':' .. H.old_path
  vim.env.NVIM_REVIEW_FIXTURES = H.fixtures
  H.notifications = {}
  H.old_notify = vim.notify
  vim.notify = H.capture_notice
  require('config.worktrees').on_first_visit = H.first_visit
  H.review_first_visit = H.review_first_visit or require('config.review').on_first_visit
  require('config.review').on_first_visit = H.first_visit
  vim.cmd.cd(H.repo)
  H.repo = require('config.worktrees').canonical(H.repo)
  vim.cmd.edit(H.repo .. '/a.txt')
  local common = H.git('rev-parse', '--path-format=absolute', '--git-common-dir')
  H.state_dir = vim.fn.stdpath('state') .. '/reviews/'
    .. vim.fn.sha256(require('config.worktrees').canonical(common))
end

function H.state()
  return vim.json.decode(table.concat(vim.fn.readfile(H.state_dir .. '/state.json'), '\n'))
end

function H.current()
  return require('config.review').current()
end

function H.command(cmd)
  H.notifications = {}
  vim.cmd(cmd)
  assert(vim.wait(20000, function() return not require('config.review').busy end, 10), 'review timed out')
  -- Let the scheduled DirChanged persistence callback run as well.
  vim.wait(20, function() return false end, 10)
  for _, notice in ipairs(H.notifications) do
    if notice.level == vim.log.levels.ERROR then error(notice.message) end
  end
end

function H.cleanup()
  if require('config.review').busy then
    vim.wait(20000, function() return not require('config.review').busy end, 10)
  end
  vim.env.PATH = H.old_path
  vim.cmd('silent! %bdelete!')
  vim.cmd.cd(vim.fn.stdpath('config'))
  if H.old_notify then vim.notify = H.old_notify end
  vim.env.NVIM_REVIEW_FIXTURES = nil
  for name, value in pairs(H.old_wt_env or {}) do vim.env[name] = value or nil end
  if H.state_dir then
    local data = vim.fn.filereadable(H.state_dir .. '/state.json') == 1 and H.state()
    for _, review in pairs(data and data.reviews or {}) do
      vim.fn.delete(require('config.worktrees').session_file(review.path))
    end
    vim.fn.delete(H.state_dir, 'rf')
  end
  if H.repo then vim.fn.delete(require('config.worktrees').session_file(H.repo)) end
  if H.base then vim.fn.delete(H.base, 'rf') end
end

return H
