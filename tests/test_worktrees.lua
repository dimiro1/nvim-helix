-- Exercise Worktrunk commands and session changes across real checkouts.
local wt = require('config.worktrees')
local worktrunk = require('config.worktrunk')
local pickers = require('config.pickers')

local live, child = dofile('tests/helpers/editor.lua')

local T = MiniTest.new_set()

local eq = MiniTest.expect.equality

-- Shaped like `wt list --format=json` (schema 2), trimmed to what is read.
local WT_JSON = vim.json.encode({
  schema = 2,
  repo = { default_branch = 'main' },
  items = {
    {
      branch = 'main',
      head = { short_sha = 'abc123d' },
      worktree = { path = '/repos/app', main = true, detached = false,
        changes = { diff = { added = 0, deleted = 0 } } },
    },
    {
      branch = 'feature/login',
      head = { short_sha = 'def456a' },
      worktree = { path = '/repos/app.feat', detached = false,
        changes = { diff = { added = 12, deleted = 3 } } },
      default_branch = { ahead = 2, behind = 5 },
    },
    {
      branch = vim.NIL,
      head = { short_sha = '0123abc' },
      worktree = { path = '/repos/app.review', detached = true,
        changes = { diff = { added = 0, deleted = 0 } } },
      default_branch = { ahead = 0, behind = 0 },
    },
    -- a branch without a worktree (wt list --branches)
    { branch = 'stale', head = { short_sha = '9999999' } },
  },
})

T['Worktrunk results'] = MiniTest.new_set()

T['Worktrunk results']['reads worktrees with their status, skipping branch rows'] = function()
  eq(worktrunk.parse_list(WT_JSON), {
    { path = '/repos/app', branch = 'main', head = 'abc123d', main = true, added = 0, deleted = 0 },
    {
      path = '/repos/app.feat', branch = 'feature/login', head = 'def456a',
      added = 12, deleted = 3, ahead = 2, behind = 5, base = 'main',
    },
    {
      path = '/repos/app.review', head = '0123abc', detached = true,
      added = 0, deleted = 0, ahead = 0, behind = 0, base = 'main',
    },
  })
end

T['Worktrunk results']['rejects output it cannot read'] = function()
  eq(worktrunk.parse_list(''), nil)
  eq(worktrunk.parse_list('not json'), nil)
  eq(worktrunk.parse_list('{"schema": 2}'), nil)
  eq(worktrunk.parse_list('{"items": {}}'), nil)
  eq(worktrunk.parse_list('{"items": [null]}'), nil)
  eq(worktrunk.parse_list('{"items": [{"worktree": {"path": ""}}]}'), nil)
  eq(worktrunk.parse_list('{"items": []}'), {})
end

T['Worktrunk results']['a failed switch preserves its diagnostic even without a path'] = function()
  local result, err = worktrunk.switch_result(nil, 'launch failed')
  eq(result, nil)
  eq(err, 'launch failed')
  result, err = worktrunk.switch_result({ code = 2, stdout = 'bad json' })
  eq(result, nil)
  eq(err, 'Worktrunk failed: exit status 2')
  result, err = worktrunk.switch_result({ code = 0, stdout = '{"path":""}' })
  eq(result, nil)
  eq(vim.startswith(assert(err), 'invalid Worktrunk JSON'), true)
  result, err = worktrunk.switch_result({ code = 0, signal = 15, stdout = '{"path":"/partial"}' })
  eq(result, { path = '/partial' })
  eq(err, 'Worktrunk failed: signal 15')
end

T['Worktrunk results']['preserves both a created path and its failure'] = function()
  local result, err = worktrunk.switch_result({
    code = 1,
    stdout = '{"path": "/repos/app.feat", "created_branch": true}',
    stderr = 'setup failed',
  })
  eq(result, { path = '/repos/app.feat', created_branch = true })
  eq(err, 'Worktrunk failed: setup failed')
end

T['status'] = MiniTest.new_set()

T['status']['spells out uncommitted lines and commits against the default branch'] = function()
  eq(
    pickers.worktree_status({ added = 12, deleted = 3, ahead = 2, behind = 5, base = 'main' }),
    '+12 -3 uncommitted · 2 ahead, 5 behind main'
  )
end

T['status']['leaves out zero counts'] = function()
  eq(pickers.worktree_status({ added = 0, deleted = 4, ahead = 0, behind = 0, base = 'main' }), '-4 uncommitted')
  eq(pickers.worktree_status({ added = 7, deleted = 0 }), '+7 uncommitted')
  eq(pickers.worktree_status({ added = 0, deleted = 0, ahead = 3, behind = 0, base = 'main' }), '3 ahead of main')
  eq(pickers.worktree_status({ added = 0, deleted = 0, ahead = 0, behind = 1, base = 'main' }), '1 behind main')
end

T['status']['is empty for entries without counts and clean worktrees'] = function()
  eq(pickers.worktree_status({ path = '/r', branch = 'main' }), '')
  eq(pickers.worktree_status({ added = 0, deleted = 0, ahead = 0, behind = 0, base = 'main' }), '')
end

T['status']['names the default branch generically when wt did not'] = function()
  eq(pickers.worktree_status({ ahead = 1 }), '1 ahead of the default branch')
end

T['labels'] = MiniTest.new_set()

T['labels']['line up name and path columns, then marker and status'] = function()
  eq(
    pickers.worktree_labels({
      { path = '/repos/app', branch = 'main', added = 226, deleted = 10, ahead = 0, behind = 0 },
      { path = '/repos/app.feature', branch = 'feature/login', ahead = 2, behind = 5, base = 'main' },
      { path = '/r', head = 'abc123d', detached = true },
      { path = '/d', detached = true },
    }, '/repos/app'),
    {
      'main           /repos/app          (current)  +226 -10 uncommitted',
      'feature/login  /repos/app.feature  2 ahead, 5 behind main',
      'abc123d        /r',
      'detached       /d',
    }
  )
end

T['labels']['match entries without a root as plain columns'] = function()
  eq(
    pickers.worktree_labels({ { path = '/a', branch = 'main' }, { path = '/a.long', branch = 'f' } }),
    { 'main  /a', 'f     /a.long' }
  )
end

T['session_file'] = MiniTest.new_set()

T['session_file']['is stable and distinct per root'] = function()
  local a = wt.session_file('/repos/app')
  local b = wt.session_file('/repos/app-feat')
  eq(a ~= b, true)
  eq(a, wt.session_file('/repos/app'))
  eq(vim.fs.basename(a):find('/', 1, true), nil)
end

T['session_file']['relocation rewrites escaped paths and preserves a session moved to itself'] = function()
  local base = vim.fn.tempname()
  local old, new = base .. '/old directory', base .. '/new directory'
  local source, target = wt.session_file(old), wt.session_file(new)
  local function command(root) return 'cd ' .. vim.fn.fnameescape(root) end
  eq(vim.fn.writefile({ command(old) }, source), 0)
  eq(wt.move_session(old, old), true)
  eq(vim.fn.readfile(source), { command(old) })
  eq(wt.move_session(old, new), true)
  eq(vim.fn.filereadable(source), 0)
  eq(vim.fn.readfile(target), { command(new) })
  wt.delete_session(new)
  eq(vim.fn.filereadable(target), 0)
end

T['session_file']['relocation rewrites each occurrence only once when the old path is a prefix'] = function()
  local old = vim.fn.tempname() .. '/repo'
  local new = old .. '-renamed'
  local source, target = wt.session_file(old), wt.session_file(new)
  eq(vim.fn.writefile({ 'cd ' .. old, 'edit ' .. old .. '/file.txt' }, source), 0)
  eq(wt.move_session(old, new), true)
  local lines = vim.fn.readfile(target)
  wt.delete_session(new)
  eq(lines, { 'cd ' .. new, 'edit ' .. new .. '/file.txt' })
end

T['session_file']['a failed relocation keeps the source session available'] = function()
  local old, new = vim.fn.tempname(), vim.fn.tempname()
  local source, target = wt.session_file(old), wt.session_file(new)
  eq(vim.fn.writefile({ 'saved layout' }, source), 0)
  -- A directory at the destination prevents writefile from replacing it.
  eq(vim.fn.mkdir(target), 1)
  local moved, err = wt.move_session(old, new)
  local lines = vim.fn.readfile(source)
  wt.delete_session(old)
  vim.fn.delete(target, 'd')
  eq(moved, nil)
  eq(err, 'cannot relocate workspace session')
  eq(lines, { 'saved layout' })
end

T['in a live instance'] = live

T['in a live instance']['workspace_root finds the vcs root'] = function()
  local root = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/proj/.git', 'p')
    vim.fn.mkdir(tmp .. '/proj/sub', 'p')
    vim.cmd.edit(tmp .. '/proj/sub/file.txt')
    local got = require('config.worktrees').workspace_root()
    -- realpath both sides: macOS tempdirs live behind the /var symlink
    return {
      got = vim.uv.fs_realpath(got),
      want = vim.uv.fs_realpath(tmp .. '/proj'),
    }
  end)()]])
  eq(root.got, root.want)
end

T['in a live instance']['workspace_root falls back to cwd without vcs'] = function()
  local root = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/plain', 'p')
    vim.fn.chdir(tmp .. '/plain')
    vim.cmd.enew()
    return { got = require('config.worktrees').workspace_root(), want = vim.uv.cwd() }
  end)()]])
  eq(root.got, root.want)
end

T['in a live instance']['workspace_root follows the buffer, current_root the cwd'] = function()
  local got = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    for _, repo in ipairs({ 'a', 'b' }) do
      vim.fn.mkdir(tmp .. '/' .. repo .. '/.git', 'p')
    end
    -- realpath: macOS tempdirs live behind the /var symlink
    tmp = assert(vim.uv.fs_realpath(tmp))
    vim.fn.chdir(tmp .. '/a')
    vim.cmd.edit(tmp .. '/b/file.txt')
    local wt = require('config.worktrees')
    return {
      workspace = vim.uv.fs_realpath(wt.workspace_root()) == tmp .. '/b',
      current = vim.uv.fs_realpath(wt.current_root()) == tmp .. '/a',
    }
  end)()]])
  eq(got, { workspace = true, current = true })
end

T['in a live instance']['buffer_dir is the file directory, else cwd'] = function()
  local got = child.lua_get([[(function()
    local wt = require('config.worktrees')
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/sub', 'p')
    vim.cmd.edit(tmp .. '/sub/file.txt')
    -- realpath both sides: macOS tempdirs live behind the /var symlink
    local want = vim.uv.fs_realpath(tmp .. '/sub')
    local named = vim.uv.fs_realpath(wt.buffer_dir()) == want
    local by_handle = vim.uv.fs_realpath(wt.buffer_dir(vim.api.nvim_get_current_buf())) == want
    vim.cmd.enew()
    return { named = named, by_handle = by_handle, nameless = wt.buffer_dir() == vim.uv.cwd() }
  end)()]])
  eq(got, { named = true, by_handle = true, nameless = true })
end

T['in a live instance']['browsing another repository keeps workspace selection anchored to the window cwd'] = function()
  local got = child.lua([[
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/active/.git', 'p')
    vim.fn.mkdir(tmp .. '/browse/.git', 'p')
    vim.fn.mkdir(tmp .. '/browse/sub', 'p')
    tmp = assert(vim.uv.fs_realpath(tmp))
    vim.cmd.cd(vim.fn.fnameescape(tmp .. '/active'))
    vim.cmd.edit(vim.fn.fnameescape(tmp .. '/browse/sub'))
    local listed_cwd
    require('config.worktrunk').list = function(cwd)
      listed_cwd = cwd
      return {}
    end
    require('config.pickers').worktrees()
    local wt = require('config.worktrees')
    return {
      vim.bo.filetype,
      wt.buffer_dir() == tmp .. '/browse/sub',
      wt.workspace_root() == tmp .. '/browse',
      wt.current_root() == tmp .. '/active',
      listed_cwd == tmp .. '/active',
    }
  ]])
  eq(got, { 'directory', true, true, true, true })
end

-- A repo with a second worktree and a fake `wt` first on PATH. The fake
-- prints `output` and exits with `code`; nil output means no fake at all.
local function setup_repo_with_fake_wt(output, code)
  child.lua(
    [[
    local output, code = ...
    local base = vim.fn.tempname()
    local repo = base .. '/main'
    vim.fn.mkdir(repo, 'p')
    local function git(...)
      local cmd = { 'git', '-C', repo, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      vim.list_extend(cmd, { ... })
      vim.fn.system(cmd)
    end
    git('init', '-q', '-b', 'main')
    -- Worktrunk commits a backup of a dirty worktree before `wt remove --force`
    -- deletes it; CI runners have no global identity to fall back on.
    git('config', 'user.name', 'Worktree tests')
    git('config', 'user.email', 'worktrees@example.invalid')
    git('config', 'commit.gpgsign', 'false')
    git('config', 'core.hooksPath', '/dev/null')
    git('commit', '-q', '--allow-empty', '-m', 'init')
    git('worktree', 'add', '-q', '-b', 'feat', base .. '/feat')
    _G.repo = repo
    if output then
      local bin = base .. '/bin'
      vim.fn.mkdir(bin, 'p')
      vim.fn.writefile({ output }, bin .. '/out.json')
      vim.fn.writefile({ '#!/bin/sh', 'cat "' .. bin .. '/out.json"', 'exit ' .. code }, bin .. '/wt')
      vim.fn.setfperm(bin .. '/wt', 'rwxr-xr-x')
      vim.env.PATH = bin .. ':' .. vim.env.PATH
    end
  ]],
    { output or false, code or 0 }
  )
end

local function listed()
  return child.lua_get([[vim.tbl_map(function(e)
    return { branch = e.branch, ahead = e.ahead or false }
  end, require('config.worktrunk').list(_G.repo))]])
end

T['in a live instance']['list uses Worktrunk when wt is installed'] = function()
  setup_repo_with_fake_wt(WT_JSON, 0)
  eq(child.lua_get([[require('config.worktrunk').available()]]), true)
  eq(listed(), {
    { branch = 'main', ahead = false },
    { branch = 'feature/login', ahead = 2 },
    { ahead = 0 },
  })
end

T['in a live instance']['async creation returns the checkout alongside a failed hook'] = function()
  setup_repo_with_fake_wt('{"path":"/partial","branch":"topic","created_branch":true}', 7)
  eq(child.lua([[
    local wt = require('config.worktrunk')
    local result, err = vim.async.run(wt.create, _G.repo, { branch = 'topic' }):wait(5000)
    return { result, err }
  ]]), { { path = '/partial', branch = 'topic', created_branch = true }, 'Worktrunk failed: exit status 7' })
end

T['in a live instance']['completion bounds both waits and falls back to paths for ambiguous branches'] = function()
  eq(child.lua([[
    local wt = require('config.worktrunk')
    local root = vim.fn.tempname()
    local paths = { 'bare', 'one', 'two', 'pruned', 'main' }
    for i, path in ipairs(paths) do
      paths[i] = root .. '/' .. path
      vim.fn.mkdir(paths[i], 'p')
    end
    local records = {}
    for i, field in ipairs({ 'bare', 'branch refs/heads/topic', 'branch refs/heads/topic',
                             'prunable missing', 'branch refs/heads/main' }) do
      records[i] = 'worktree ' .. paths[i] .. '\0' .. field .. '\0\0'
    end
    local calls, timed_out = {}, false
    local system = vim.system
    vim.system = function(argv, opts)
      return { wait = function(_, timeout)
        table.insert(calls, { argv[1], timeout, opts.cwd == root, opts.env and opts.env.COMPLETE })
        if timed_out then return { code = 124, stdout = 'ignored' } end
        local text = argv[1] == 'git' and table.concat(records) or 'base\tDescription\n'
        return { code = 0, stdout = text }
      end }
    end
    local targets = wt.complete(root, { 'switch', '--no-hooks', '' })
    local values = wt.complete(root, { 'switch', '--base', '' })
    timed_out = true
    local git_timeout = wt.complete(root, { 'switch', '' })
    local wt_timeout = wt.complete(root, { 'switch', '--branches', '' })
    vim.system = system
    return { vim.deep_equal(targets, { paths[2], paths[3], 'main' }), values, git_timeout, wt_timeout, calls }
  ]]), { true, { 'base' }, {}, {}, {
    { 'git', 150, true }, { 'wt', 150, true, 'fish' },
    { 'git', 150, true }, { 'wt', 150, true, 'fish' },
  } })
end

T['in a live instance']['list reports a Worktrunk failure'] = function()
  setup_repo_with_fake_wt('boom', 1)
  eq(child.lua_get([[(function()
    local entries, err = require('config.worktrunk').list(_G.repo)
    return { entries == nil, err:find('Worktrunk failed', 1, true) ~= nil }
  end)()]]), { true, true })
end

T['in a live instance']['list reports unreadable Worktrunk output'] = function()
  setup_repo_with_fake_wt('not json', 0)
  eq(child.lua_get([[(function()
    local entries, err = require('config.worktrunk').list(_G.repo)
    return { entries == nil, err:find('invalid Worktrunk JSON', 1, true) ~= nil }
  end)()]]), { true, true })
end

T['in a live instance']['missing Worktrunk is an explicit dependency error'] = function()
  setup_repo_with_fake_wt(nil)
  child.lua([[require('config.worktrunk').available = function() return false end]])
  eq(child.lua_get([[(function()
    local entries, err = require('config.worktrunk').list(_G.repo)
    return { entries == nil, err:find('Worktrunk (wt) is required', 1, true) ~= nil }
  end)()]]), { true, true })
end

T['in a live instance']['picker surfaces the missing dependency'] = function()
  eq(child.lua_get([[(function()
    local notice
    vim.notify = function(message, level) notice = { message, level } end
    require('config.worktrunk').available = function() return false end
    require('config.pickers').worktrees()
    return { notice[1]:find('Worktrunk (wt) is required', 1, true) ~= nil, notice[2] }
  end)()]]), { true, vim.log.levels.ERROR })
end

T['in a live instance']['real Worktrunk reports uncommitted lines and branch divergence'] = function()
  eq(vim.fn.executable('wt'), 1, 'Worktrunk is required')
  -- Identify the dependency before running the test: other worktree tools
  -- also install a wt command. Once identified, errors must fail the test.
  local help = vim.system({ 'wt', '--help' }, { text = true }):wait()
  local help_text = (help.stdout or '') .. (help.stderr or '')
  eq(help_text:find('worktrunk.dev', 1, true) ~= nil, true, 'wt must be Worktrunk')
  eq(help.code, 0, help.stderr)

  setup_repo_with_fake_wt(nil)
  local got = child.lua([[
    local feat = vim.fs.dirname(_G.repo) .. '/feat'
    local path = feat .. '/tracked.txt'
    local function git(...)
      local cmd = { 'git', '-C', feat, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      vim.list_extend(cmd, { ... })
      local result = vim.system(cmd, { text = true }):wait()
      assert(result.code == 0, result.stderr)
    end
    vim.fn.writefile({ 'first', 'second', 'third' }, path)
    git('add', 'tracked.txt')
    git('commit', '-q', '-m', 'feature commit')
    vim.fn.writefile({ 'FIRST', 'second', 'third', 'fourth' }, path)

    local out = {}
    for _, entry in ipairs(require('config.worktrunk').list(_G.repo)) do
      out[entry.branch] = {
        added = entry.added, deleted = entry.deleted,
        ahead = entry.ahead, behind = entry.behind, base = entry.base,
      }
    end
    return out
  ]])
  eq(got, {
    main = { added = 0, deleted = 0 },
    feat = { added = 2, deleted = 1, ahead = 1, behind = 0, base = 'main' },
  })
end

T['in a live instance'][':Worktrees command is registered'] = function()
  eq(child.lua_get([[vim.api.nvim_get_commands({})['Worktrees'] ~= nil]]), true)
end

local function setup_wt_command()
  setup_repo_with_fake_wt(nil)
  child.lua([[
    local base = vim.fs.dirname(_G.repo)
    vim.env.WORKTRUNK_CONFIG_PATH = base .. '/worktrunk.toml'
    vim.env.WORKTRUNK_SYSTEM_CONFIG_PATH = base .. '/no-system.toml'
    vim.env.WORKTRUNK_WORKTREE_PATH = nil
    vim.fn.writefile({ 'worktree-path = "../extra trees/{{ branch | sanitize }}"' },
      vim.env.WORKTRUNK_CONFIG_PATH)
    vim.cmd.cd(_G.repo)
    _G.repo = vim.uv.cwd()
    require('config.worktrees').on_first_visit = function() _G.first_visit = vim.uv.cwd() end
  ]])
end

T['in a live instance']['Worktrunk setup preserves command attributes and bare picker shortcuts'] = function()
  eq(child.lua([[
    local calls = 0
    require('config.worktrunk').list = function() return { { branch = 'main', path = vim.uv.cwd() } } end
    vim.ui.select = function(items, opts, choose)
      assert(opts.kind == 'worktree' and #items == 1)
      calls = calls + 1
      choose(nil)
    end
    local commands = require('config.worktrunk_command')
    commands.setup()
    commands.setup()
    local registered = vim.api.nvim_get_commands({})
    for name, nargs in pairs({ Worktrees = '0', Wt = '*', WtCreate = '+', WtRemove = '*' }) do
      local cmd = assert(registered[name])
      assert(cmd.nargs == nargs and cmd.bang == (name == 'WtRemove'), name)
      assert(cmd.desc and cmd.desc ~= '', name)
    end
    vim.cmd.Worktrees()
    vim.cmd.Wt()
    vim.cmd('Wt switch')
    return calls
  ]]), 3)
end

T['in a live instance']['a failed launch releases the switch and cleans up its output file'] = function()
  setup_repo_with_fake_wt('', 0)
  eq(child.lua([[
    vim.cmd.cd(_G.repo)
    local jobstart, notify = vim.fn.jobstart, vim.notify
    local notices, files = {}, {}
    vim.notify = function(msg) table.insert(notices, msg) end
    vim.fn.jobstart = function(argv)
      assert(argv[1] == 'sh' and argv[4] == 'wt' and vim.fn.filereadable(argv[5]) == 0)
      table.insert(files, argv[5])
      vim.fn.writefile({ 'partial output' }, argv[5])
      return -1
    end
    local win = vim.api.nvim_get_current_win()
    vim.cmd('Wt switch feat')
    vim.cmd('WtCreate topic')
    vim.fn.jobstart, vim.notify = jobstart, notify
    assert(#files == 2 and files[1] ~= files[2])
    return { vim.api.nvim_get_current_win() == win, vim.fn.filereadable(files[1]),
      vim.fn.filereadable(files[2]), notices }
  ]]), { true, 0, 0, { 'Worktrunk: cannot start wt', 'Worktrunk: cannot start wt' } })
end

T['in a live instance']['Worktrunk commands complete subcommands, flags, branches, and bases'] = function()
  setup_wt_command()
  eq(child.lua([[
    local function has(line, candidate)
      return vim.tbl_contains(vim.fn.getcompletion(line, 'cmdline'), candidate)
    end
    return {
      has('Wt sw', 'switch'),
      has('Wt switch --cr', '--create'),
      has('Wt switch f', 'feat'),
      has('Wt switch -c new --base ', 'feat'),
      has('Wt switch -c new --base=ma', '--base=main'),
      has('Wt switch -c f', 'feat'),
      has('WtCreate new --ba', '--base'),
      has('WtCreate new --base ', 'feat'),
      has('WtCreate new --base=ma', '--base=main'),
      has('WtCreate f', 'feat'),
      has('WtRemove f', 'feat'),
      has('WtRemove! --force-d', '--force-delete'),
    }
  ]]), { true, true, true, true, true, false, true, true, true, false, true, true })
end

T['in a live instance'][':Wt switch completes existing checkouts and accepts an escaped detached path'] = function()
  setup_wt_command()
  eq(child.lua([[
    local function git(root, ...)
      local cmd = { 'git', '-C', root, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      local result = vim.system(vim.list_extend(cmd, { ... }), { text = true }):wait()
      assert(result.code == 0, result.stderr)
    end
    local base = vim.fs.dirname(_G.repo)
    local detached = base .. '/detached worktree'
    local escaped = vim.fn.fnameescape(detached)
    git(_G.repo, 'branch', 'feat-unchecked')
    git(_G.repo, 'worktree', 'add', '-q', '--detach', detached)
    local other = base .. '/other repo'
    vim.fn.mkdir(other, 'p')
    git(other, 'init', '-q', '-b', 'other')
    git(other, 'commit', '-q', '--allow-empty', '-m', 'init')
    local function complete(line)
      return vim.fn.getcompletion(line, 'cmdline')
    end
    local targets = complete('Wt switch ')
    table.sort(targets)
    local expected = { 'main', 'feat', escaped }
    table.sort(expected)
    local selected = complete('Wt switch ' .. vim.fn.fnameescape(base .. '/detached wor'))
    assert(selected[1] == escaped, vim.inspect(selected))
    local explicit = complete('Wt -C ' .. vim.fn.fnameescape(other) .. ' switch ')
    local flags = complete('Wt switch --no-hooks ')
    table.sort(flags)
    local fuzzy = complete('Wt switch eat')
    local branches = complete('Wt switch --branches feat-un')
    local bases = complete('WtCreate new --base feat-un')
    vim.cmd('Wt switch ' .. selected[1])
    assert(vim.wait(5000, function() return _G.first_visit ~= nil end))
    return {
      vim.deep_equal(targets, expected),
      explicit,
      vim.deep_equal(flags, expected),
      vim.tbl_contains(fuzzy, 'feat'),
      vim.tbl_contains(branches, 'feat-unchecked'),
      vim.tbl_contains(bases, 'feat-unchecked'),
      vim.uv.cwd() == detached,
    }
  ]]), { true, { 'other' }, true, true, true, true, true })
end

T['in a live instance'][':Wt creates and enters a worktree at the configured path after hook approval'] = function()
  setup_wt_command()
  eq(child.lua([[
    local function git(root, ...)
      local cmd = { 'git', '-C', root, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      local result = vim.system(vim.list_extend(cmd, { ... }), { text = true }):wait()
      assert(result.code == 0, result.stderr)
      return vim.trim(result.stdout)
    end
    local worktrees = require('config.worktrees')
    local base = vim.fs.dirname(_G.repo)
    git(base .. '/feat', 'commit', '-q', '--allow-empty', '-m', 'a different base')
    local head = git(base .. '/feat', 'rev-parse', 'HEAD')
    vim.fn.mkdir(_G.repo .. '/.config', 'p')
    vim.fn.writefile({ '[pre-start]', 'test = "echo approved > marker"' }, _G.repo .. '/.config/wt.toml')
    vim.cmd('Wt switch -c topic --base feat')
    local term = vim.api.nvim_get_current_buf()
    assert(vim.wait(5000, function()
      return table.concat(vim.api.nvim_buf_get_lines(term, 0, -1, false), '\n'):find('Allow and remember')
    end))
    vim.api.nvim_chan_send(vim.bo[term].channel, 'y\r')
    assert(vim.wait(5000, function() return _G.first_visit ~= nil end))
    local target = base .. '/extra trees/topic'
    return {
      vim.uv.cwd() == target,
      _G.first_visit == target,
      vim.fn.filereadable(worktrees.session_file(_G.repo)),
      git(target, 'rev-parse', 'HEAD') == head,
      vim.fn.readfile(target .. '/marker')[1],
    }
  ]]), { true, true, 1, true, 'approved' })
end

T['in a live instance'][':WtCreate enters the new workspace and the picker can restore the previous one'] = function()
  setup_wt_command()
  eq(child.lua([[
    local source = _G.repo .. '/keep.txt'
    vim.fn.writefile({ 'restore me' }, source)
    vim.cmd.edit(source)
    vim.cmd('WtCreate topic --base feat')
    assert(vim.wait(5000, function() return _G.first_visit ~= nil end))
    local target = vim.fs.dirname(_G.repo) .. '/extra trees/topic'
    local entered = vim.uv.cwd() == target and _G.first_visit == target

    vim.ui.select = function(items, opts, on_choice)
      for _, item in ipairs(items) do
        if vim.startswith(opts.format_item(item), 'main ') then
          on_choice(item)
          return
        end
      end
      error('main workspace missing from the picker')
    end
    vim.cmd('Worktrees')
    return { entered, vim.uv.cwd() == _G.repo, vim.api.nvim_buf_get_name(0) == source }
  ]]), { true, true, true })
end

T['in a live instance'][':Wt reports a partially created worktree and stays in the workspace'] = function()
  setup_wt_command()
  eq(child.lua([[
    local notice
    vim.notify = function(message) notice = message end
    vim.cmd('Wt switch --no-hooks -c incomplete --execute false')
    assert(vim.wait(5000, function() return notice ~= nil end))
    local target = vim.fs.dirname(_G.repo) .. '/extra trees/incomplete'
    return { vim.uv.cwd() == _G.repo, vim.fn.isdirectory(target), notice:find(target, 1, true) ~= nil }
  ]]), { true, 1, true })
end

T['in a live instance'][':Wt closes a cancelled Worktrunk picker'] = function()
  setup_repo_with_fake_wt('', 0)
  eq(child.lua([[
    vim.cmd.cd(_G.repo)
    local root = vim.uv.cwd()
    local notice
    vim.notify = function(message) notice = message end
    vim.cmd('Wt switch --branches')
    local term = vim.api.nvim_get_current_buf()
    assert(vim.wait(5000, function() return not vim.api.nvim_buf_is_valid(term) end))
    return { vim.uv.cwd() == root, notice == nil }
  ]]), { true, true })
end

T['in a live instance'][':Wt leaves unsaved changes in place before creating a worktree'] = function()
  setup_wt_command()
  eq(child.lua([[
    local notice
    vim.notify = function(message) notice = message end
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved' })
    vim.cmd('Wt switch -c blocked')
    return {
      vim.api.nvim_get_current_line(),
      vim.uv.cwd() == _G.repo,
      vim.fn.isdirectory(vim.fs.dirname(_G.repo) .. '/extra trees/blocked'),
      notice:find('unsaved buffers', 1, true) ~= nil,
    }
  ]]), { 'unsaved', true, 0, true })
end

-- Enter the `feat` worktree after saving a session for it and for main,
-- each with a file open, so removal has state to discard and restore.
local function setup_inside_feature()
  setup_wt_command()
  child.lua([[
    local worktrees = require('config.worktrees')
    _G.feat = worktrees.canonical(vim.fs.dirname(_G.repo) .. '/feat')
    _G.git = function(root, ...)
      local cmd = { 'git', '-C', root, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      local result = vim.system(vim.list_extend(cmd, { ... }), { text = true }):wait()
      assert(result.code == 0, result.stderr)
      return vim.trim(result.stdout)
    end
    _G.registered = function(path)
      for _, entry in ipairs(require('config.worktrunk').checkouts(_G.repo)) do
        if worktrees.canonical(entry.path) == path then return true end
      end
      return false
    end
    vim.fn.writefile({ 'main' }, _G.repo .. '/keep.txt')
    vim.cmd.edit(_G.repo .. '/keep.txt')
    assert(worktrees.switch(_G.feat))
    vim.fn.writefile({ 'feat' }, _G.feat .. '/feat.txt')
    _G.git(_G.feat, 'add', 'feat.txt')
    _G.git(_G.feat, 'commit', '-q', '-m', 'feature file')
    vim.cmd.edit(_G.feat .. '/feat.txt')
    assert(worktrees.switch(_G.repo))
    assert(worktrees.switch(_G.feat))
    assert(vim.fn.filereadable(worktrees.session_file(_G.feat)) == 1)
  ]])
end

T['in a live instance'][':WtRemove leaves the removed workspace for main and keeps Worktrunk output'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    local notice
    vim.notify = function(message) notice = message end
    vim.cmd('WtRemove')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    local output = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    local main_buf = vim.api.nvim_win_get_buf(vim.fn.win_getid(1))
    local floating = vim.api.nvim_win_get_config(0).relative ~= ''
    vim.api.nvim_feedkeys('q', 'x', false)
    return {
      _G.registered(_G.feat),
      vim.fn.filereadable(worktrees.session_file(_G.feat)),
      vim.api.nvim_buf_get_name(main_buf) == _G.repo .. '/keep.txt',
      floating,
      output:find('feat', 1, true) ~= nil,
      vim.api.nvim_win_get_config(0).relative == '',
      notice:find('entered ' .. _G.repo, 1, true) ~= nil,
      -- the cd directive file stands in for shell integration
      output:find('cannot change directory', 1, true) == nil,
      output:find('Switched to worktree for main', 1, true) ~= nil,
    }
  ]]), { false, 0, true, true, true, true, true, true, true })
end

-- --foreground deletes the directory before wt exits; by default the deletion
-- runs in the background and can win the race against the exit callback.
T['in a live instance'][':WtRemove leaves cleanly when the worktree directory is already gone'] = function()
  setup_inside_feature()
  eq(child.lua([[
    vim.v.errmsg = ''
    vim.cmd('WtRemove --foreground')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    return { vim.fn.isdirectory(_G.feat), vim.v.errmsg }
  ]]), { 0, '' })
end

T['in a live instance'][':WtRemove keeps a dirty worktree and :WtRemove! discards it'] = function()
  setup_inside_feature()
  eq(child.lua([[
    vim.fn.writefile({ 'draft' }, _G.feat .. '/untracked.txt')
    vim.cmd('WtRemove')
    local term = vim.api.nvim_get_current_buf()
    vim.fn.jobwait({ vim.bo[term].channel }, 10000)
    vim.wait(100)
    local kept = { vim.uv.cwd() == _G.feat, _G.registered(_G.feat), vim.fn.filereadable(_G.feat .. '/untracked.txt') }
    vim.cmd.close()
    vim.cmd('WtRemove!')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    return { kept, _G.registered(_G.feat) }
  ]]), { { true, true, 1 }, false })
end

T['in a live instance']['removing commands wait for unsaved buffers'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local notices = {}
    vim.notify = function(message) notices[#notices + 1] = message end
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved' })
    local windows = #vim.api.nvim_list_wins()
    vim.cmd('WtRemove!')
    vim.cmd('Wt merge')
    vim.cmd('Wt step prune')
    return {
      #notices,
      vim.tbl_count(vim.tbl_filter(function(m) return m:find('unsaved buffers', 1, true) ~= nil end, notices)),
      #vim.api.nvim_list_wins() == windows,
      vim.uv.cwd() == _G.feat,
      _G.registered(_G.feat),
      vim.api.nvim_get_current_line(),
    }
  ]]), { 3, 3, true, true, true, 'unsaved' })
end

T['in a live instance'][':Wt remove of another worktree drops its session and stays put'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    assert(worktrees.switch(_G.repo))
    local session = worktrees.session_file(_G.feat)
    assert(vim.fn.filereadable(session) == 1)
    vim.cmd('Wt remove feat')
    assert(vim.wait(10000, function() return vim.fn.filereadable(session) == 0 end))
    return {
      vim.uv.cwd() == _G.repo,
      _G.registered(_G.feat),
      vim.fn.filereadable(worktrees.session_file(_G.repo)),
    }
  ]]), { true, false, 1 })
end

T['in a live instance'][':Wt merge enters main once the merged worktree is deregistered'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    _G.git(_G.feat, 'commit', '-q', '--allow-empty', '-m', 'feature work')
    local head = _G.git(_G.feat, 'rev-parse', 'HEAD')
    vim.cmd('Wt merge --yes --no-hooks --no-commit --no-rebase')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    return {
      _G.git(_G.repo, 'rev-parse', 'main') == head,
      _G.registered(_G.feat),
      vim.fn.filereadable(worktrees.session_file(_G.feat)),
    }
  ]]), { true, false, 0 })
end

T['in a live instance'][':Wt merge into another branch enters the worktree Worktrunk directs to'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    local dev = vim.fs.dirname(_G.repo) .. '/dev'
    _G.git(_G.repo, 'worktree', 'add', '-q', '-b', 'dev', dev)
    dev = worktrees.canonical(dev)
    _G.git(_G.feat, 'commit', '-q', '--allow-empty', '-m', 'feature work')
    local head = _G.git(_G.feat, 'rev-parse', 'HEAD')
    vim.cmd('Wt merge dev --yes --no-hooks --no-commit --no-rebase')
    -- cwd is nil while it is the merged directory Worktrunk deletes in the background
    local entered = vim.wait(10000, function()
      local cwd = vim.uv.cwd()
      return cwd ~= nil and worktrees.canonical(cwd) == dev
    end)
    return {
      entered,
      _G.git(dev, 'rev-parse', 'HEAD') == head,
      _G.registered(_G.feat),
    }
  ]]), { true, true, false })
end

T['in a live instance'][':Wt step prune leaves a merged current worktree for main'] = function()
  setup_inside_feature()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    _G.git(_G.repo, 'merge', '-q', '--ff-only', 'feat')
    vim.cmd('Wt step prune --yes --min-age 0s')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    return { _G.registered(_G.feat), vim.fn.filereadable(worktrees.session_file(_G.feat)) }
  ]]), { false, 0 })
end

T['in a live instance']['leaving a removed worktree unloads its open directory buffer'] = function()
  setup_inside_feature()
  eq(child.lua([[
    vim.cmd.edit(vim.fn.fnameescape(_G.feat))
    assert(vim.bo.filetype == 'directory')
    local directory = vim.api.nvim_get_current_buf()
    vim.cmd('WtRemove')
    assert(vim.wait(10000, function() return vim.uv.cwd() == _G.repo end))
    return { vim.api.nvim_buf_is_loaded(directory), _G.registered(_G.feat) }
  ]]), { false, false })
end

T['in a live instance']['Space W shows the shared prompt and marks the active checkout'] = function()
  child.lua([[
    local base = vim.fn.tempname()
    local repo = base .. '/main'
    vim.fn.mkdir(repo, 'p')
    local function git(...)
      local cmd = { 'git', '-C', repo, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      vim.list_extend(cmd, { ... })
      vim.fn.system(cmd)
    end
    git('init', '-q', '-b', 'main')
    vim.fn.writefile({ 'alpha' }, repo .. '/a.txt')
    git('add', '.')
    git('commit', '-q', '-m', 'init')
    vim.cmd.cd(repo)

    vim.ui.select = function(items, opts, on_choice)
      _G.worktree_menu = { prompt = opts.prompt, label = opts.format_item(items[1]) }
      on_choice(nil)
    end
  ]])
  local cwd = child.fn.getcwd()
  child.type_keys('<Space>W')
  local menu = child.lua_get('_G.worktree_menu')
  eq(menu.prompt, child.lua_get([[require('config.pickers').PROMPTS.worktrees]]))
  eq(vim.endswith(menu.label, '(current)'), true)
  eq(child.fn.getcwd(), cwd)
end

T['in a live instance']['startup opens the file picker only on a first workspace visit'] = function()
  local dirs = child.lua([[
    local workspaces = require('config.worktrees')
    local from, to = vim.fn.tempname(), vim.fn.tempname()
    vim.fn.mkdir(from, 'p')
    vim.fn.mkdir(to, 'p')
    vim.cmd.cd(from)
    local calls = {}
    require('fzf-lua').files = function(opts) table.insert(calls, opts.cwd) end
    assert(workspaces.switch(to))
    assert(workspaces.switch(from))
    return { calls, workspaces.canonical(to) }
  ]])
  eq(dirs[1], { dirs[2] })
end

T['in a live instance']['switching round-trips workspaces'] = function()
  local result = child.lua_get([[(function()
    local worktrees = require('config.worktrees')
    worktrees.on_first_visit = function() end

    local base = vim.fn.tempname()
    local repo = base .. '/main'
    vim.fn.mkdir(repo, 'p')
    local function git(...)
      local cmd = { 'git', '-C', repo, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      vim.list_extend(cmd, { ... })
      vim.fn.system(cmd)
    end
    git('init', '-q', '-b', 'main')
    vim.fn.writefile({ 'alpha' }, repo .. '/a.txt')
    git('add', '.')
    git('commit', '-q', '-m', 'init')
    git('worktree', 'add', '-q', base .. '/feat', '-b', 'feat')

    vim.cmd.cd(repo)
    vim.cmd.edit(repo .. '/a.txt')

    local ok1 = worktrees.switch(base .. '/feat')
    local cwd_is_feat = vim.uv.fs_realpath(vim.uv.cwd())
      == vim.uv.fs_realpath(base .. '/feat')
    local first_visit_buffer = vim.api.nvim_buf_get_name(0)

    vim.cmd.edit(base .. '/feat/b.txt')
    vim.cmd('silent write')

    local ok2 = worktrees.switch(repo)
    local back_in_main = vim.fs.basename(vim.api.nvim_buf_get_name(0))

    local ok3 = worktrees.switch(base .. '/feat')
    local back_in_feat = vim.fs.basename(vim.api.nvim_buf_get_name(0))

    return {
      ok1 = ok1, ok2 = ok2, ok3 = ok3,
      cwd_is_feat = cwd_is_feat,
      first_visit_buffer = first_visit_buffer,
      back_in_main = back_in_main,
      back_in_feat = back_in_feat,
    }
  end)()]])
  eq(result.ok1, true)
  eq(result.cwd_is_feat, true)
  eq(result.first_visit_buffer, '')
  eq(result.ok2, true)
  eq(result.back_in_main, 'a.txt')
  eq(result.ok3, true)
  eq(result.back_in_feat, 'b.txt')
end

T['in a live instance']['an unavailable destination leaves buffers, sessions and hooks untouched'] = function()
  setup_wt_command()
  eq(child.lua([[
    local workspaces = require('config.worktrees')
    local missing = _G.repo .. '/missing'
    vim.cmd.edit(_G.repo .. '/a.txt')
    vim.cmd.vsplit()
    local buf, windows = vim.api.nvim_get_current_buf(), vim.api.nvim_list_wins()
    local seen, errors = {}, {}
    vim.api.nvim_create_autocmd('User', {
      pattern = { 'WorkspaceLeave', 'WorkspaceSave', 'WorkspaceEnter' },
      callback = function(ev) table.insert(seen, ev.match) end,
    })
    local notify = vim.notify
    vim.notify = function(msg, level)
      if level == vim.log.levels.ERROR and msg:find(missing, 1, true) then table.insert(errors, msg) end
    end
    local switched = workspaces.switch(missing)
    local saved = workspaces.session_file(_G.repo)
    local written = vim.fn.filereadable(saved)
    vim.fn.writefile({ 'keep this session' }, saved)
    local evacuated = workspaces.evacuate(_G.repo, missing)
    vim.notify = notify
    local contents = vim.fn.readfile(saved)
    workspaces.delete_session(_G.repo)
    return { switched, evacuated, written, contents, seen, #errors, vim.uv.cwd() == _G.repo,
      vim.api.nvim_get_current_buf() == buf, vim.deep_equal(windows, vim.api.nvim_list_wins()) }
  ]]), { false, false, 0, { 'keep this session' }, {}, 2, true, true, true })
end

T['in a live instance']['the current workspace is a no-op even with an unsaved buffer'] = function()
  setup_wt_command()
  eq(child.lua([[
    local workspaces = require('config.worktrees')
    local seen = {}
    vim.api.nvim_create_autocmd('User', {
      pattern = { 'WorkspaceLeave', 'WorkspaceSave', 'WorkspaceEnter' },
      callback = function(ev) table.insert(seen, ev.match) end,
    })
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved' })
    local ok = workspaces.switch(_G.repo .. '/.')
    return { ok, seen, vim.bo.modified, vim.api.nvim_get_current_line(), _G.first_visit == nil }
  ]]), { true, {}, true, 'unsaved', true })
end

T['in a live instance']['switching announces leave, save, and enter in order'] = function()
  setup_wt_command()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    local feat = worktrees.canonical(vim.fs.dirname(_G.repo) .. '/feat')
    local seen = {}
    vim.api.nvim_create_autocmd('User', {
      pattern = { 'WorkspaceSave', 'WorkspaceLeave', 'WorkspaceEnter' },
      callback = function(args)
        seen[#seen + 1] = { args.match, args.data.root or args.data.from, args.data.to, vim.uv.cwd() }
      end,
    })
    assert(worktrees.switch(feat))
    return {
      seen[1][1] == 'WorkspaceLeave' and seen[1][2] == _G.repo and seen[1][3] == feat and seen[1][4] == _G.repo,
      seen[2][1] == 'WorkspaceSave' and seen[2][2] == _G.repo,
      seen[3][1] == 'WorkspaceEnter' and seen[3][2] == _G.repo and seen[3][3] == feat and seen[3][4] == feat,
      #seen,
    }
  ]]), { true, true, true, 3 })
end

T['in a live instance']['leaving a removed worktree announces it without saving it'] = function()
  setup_wt_command()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    local feat = worktrees.canonical(vim.fs.dirname(_G.repo) .. '/feat')
    assert(worktrees.switch(feat))
    local seen = {}
    vim.api.nvim_create_autocmd('User', {
      pattern = { 'WorkspaceSave', 'WorkspaceLeave', 'WorkspaceEnter' },
      callback = function(args) seen[#seen + 1] = { args.match, args.data.from, args.data.to } end,
    })
    assert(worktrees.evacuate(feat, _G.repo))
    return vim.tbl_map(function(event) return table.concat(event, ' ') end, seen)
  ]]), {
    'WorkspaceLeave ' .. child.lua_get('require("config.worktrees").canonical(vim.fs.dirname(_G.repo) .. "/feat")') .. ' ' .. child.lua_get('_G.repo'),
    'WorkspaceEnter ' .. child.lua_get('require("config.worktrees").canonical(vim.fs.dirname(_G.repo) .. "/feat")') .. ' ' .. child.lua_get('_G.repo'),
  })
end

T['in a live instance']['a switch can run its own first-visit action'] = function()
  setup_wt_command()
  eq(child.lua([[
    local feat = require('config.worktrees').canonical(vim.fs.dirname(_G.repo) .. '/feat')
    local ran
    assert(require('config.worktrees').switch(feat, function() ran = vim.uv.cwd() end))
    return { ran == feat, _G.first_visit == nil }
  ]]), { true, true })
end

T['in a live instance']['switch is blocked while buffers are modified'] = function()
  local result = child.lua_get([[(function()
    local worktrees = require('config.worktrees')
    worktrees.on_first_visit = function() end

    local base = vim.fn.tempname()
    local repo = base .. '/main'
    vim.fn.mkdir(repo, 'p')
    local function git(...)
      local cmd = { 'git', '-C', repo, '-c', 'user.email=t@t', '-c', 'user.name=t' }
      vim.list_extend(cmd, { ... })
      vim.fn.system(cmd)
    end
    git('init', '-q', '-b', 'main')
    vim.fn.writefile({ 'alpha' }, repo .. '/a.txt')
    git('add', '.')
    git('commit', '-q', '-m', 'init')
    git('worktree', 'add', '-q', base .. '/feat', '-b', 'feat')

    vim.cmd.cd(repo)
    vim.cmd.edit(repo .. '/a.txt')
    vim.api.nvim_buf_set_lines(0, -1, -1, false, { 'dirty' })

    local ok = worktrees.switch(base .. '/feat')
    return {
      ok = ok,
      cwd_unchanged = vim.uv.fs_realpath(vim.uv.cwd()) == vim.uv.fs_realpath(repo),
      still_modified = vim.bo.modified,
    }
  end)()]])
  eq(result.ok, false)
  eq(result.cwd_unchanged, true)
  eq(result.still_modified, true)
end

return T
