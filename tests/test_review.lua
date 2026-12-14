-- Exercise pull request and stack reviews with local Git and a simulated gh.
local review = require('config.review')
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()
local T = MiniTest.new_set()

T['setup registers eight native commands and one copy of each session hook'] = function()
  review.setup()
  review.setup()
  local commands = vim.api.nvim_get_commands({})
  for _, name in ipairs({
    'ReviewPR', 'ReviewStack', 'ReviewStackNext', 'ReviewStackPrev',
    'ReviewApprove', 'ReviewOpen', 'ReviewRefresh', 'ReviewDone',
  }) do
    local cmd = assert(commands[name], name)
    eq(cmd.nargs, (name == 'ReviewPR' or name == 'ReviewStack') and '+' or '0')
    eq(type(cmd.desc) == 'string' and cmd.desc:find('%S') ~= nil, true)
  end
  for _, event in ipairs({ 'DirChanged', 'VimLeavePre' }) do
    eq(#vim.api.nvim_get_autocmds({ group = 'review_sessions', event = event }), 1)
  end
end

local function entries()
  return {
    { position = 3, pullRequest = { number = 141, state = 'OPEN' } },
    { position = 1, pullRequest = { number = 125, state = 'OPEN' } },
    { position = 2, pullRequest = { number = 103, state = 'CLOSED' } },
  }
end

T['ordering'] = MiniTest.new_set()
T['ordering']['uses explicit positions rather than PR numbers or response order'] = function()
  eq(review.order_entries(entries(), 3), {
    { number = 125, state = 'OPEN' }, { number = 103, state = 'CLOSED' }, { number = 141, state = 'OPEN' },
  })
end
T['ordering']['rejects incomplete pages'] = function()
  eq(pcall(review.order_entries, entries(), 4), false)
end
T['ordering']['rejects duplicate positions'] = function()
  local nodes = entries()
  nodes[3].position = 1
  eq(pcall(review.order_entries, nodes, 3), false)
end
T['ordering']['rejects missing PRs'] = function()
  local nodes = entries()
  nodes[2].pullRequest = nil
  eq(pcall(review.order_entries, nodes, 3), false)
end
T['ordering']['rejects duplicate PR numbers'] = function()
  local nodes = entries()
  nodes[2].pullRequest.number = 141
  eq(pcall(review.order_entries, nodes, 3), false)
end
T['ordering']['rejects unknown states'] = function()
  local nodes = entries()
  nodes[1].pullRequest.state = 'unknown'
  eq(pcall(review.order_entries, nodes, 3), false)
end
T['ordering']['accepts an empty stack'] = function()
  eq(review.order_entries({}, 0), {})
end

T['adjacent PR'] = MiniTest.new_set()
T['adjacent PR']['steps over closed PRs in either direction'] = function()
  local ordered = review.order_entries(entries(), 3)
  eq({ review.adjacent_pr(ordered, 125, 1), review.adjacent_pr(ordered, 141, -1) }, { 141, 125 })
end
T['adjacent PR']['is nil past either end of the stack'] = function()
  local ordered = review.order_entries(entries(), 3)
  eq({ review.adjacent_pr(ordered, 141, 1) == nil, review.adjacent_pr(ordered, 125, -1) == nil }, { true, true })
end
T['adjacent PR']['rejects a PR outside the stack'] = function()
  local ok, err = pcall(review.adjacent_pr, review.order_entries(entries(), 3), 999, 1)
  eq({ ok, tostring(err):find('no longer belongs', 1, true) ~= nil }, { false, true })
end

T['starting PR'] = MiniTest.new_set()
T['starting PR']['starts at the first open PR'] = function()
  eq(review.starting_pr(review.order_entries(entries(), 3)), 125)
end
T['starting PR']['explicit PR overrides saved progress'] = function()
  eq(review.starting_pr(review.order_entries(entries(), 3), 125, 141), 125)
end
T['starting PR']['resumes by PR number'] = function()
  eq(review.starting_pr(review.order_entries(entries(), 3), nil, 141), 141)
end
T['starting PR']['advances past a closed saved PR'] = function()
  eq(review.starting_pr(review.order_entries(entries(), 3), nil, 103), 141)
end
T['starting PR']['rejects a PR outside the stack'] = function()
  eq(pcall(review.starting_pr, review.order_entries(entries(), 3), 999), false)
end
T['starting PR']['rejects an explicitly closed PR'] = function()
  eq(pcall(review.starting_pr, review.order_entries(entries(), 3), 103), false)
end
T['starting PR']['returns nothing after the final open PR closes'] = function()
  local nodes = entries()
  nodes[1].pullRequest.state = 'MERGED'
  eq(review.starting_pr(review.order_entries(nodes, 3), nil, 141), nil)
end

T['branch name'] = MiniTest.new_set()
T['branch name']['uses the plain name when it is free'] = function()
  eq(review.branch_name(125, { 'main', 'review-pr-12', 'review-pr-1250' }), 'review-pr-125')
end
T['branch name']['suffixes a name an existing branch already uses'] = function()
  eq(review.branch_name(125, { 'main', 'review-pr-125' }), 'review-pr-125-2')
end
T['branch name']['skips every taken suffix'] = function()
  eq(review.branch_name(125, { 'review-pr-125-2', 'review-pr-125', 'review-pr-125-3' }), 'review-pr-125-4')
end
T['branch name']['fills the first gap in the suffixes'] = function()
  eq(review.branch_name(125, { 'review-pr-125', 'review-pr-125-3' }), 'review-pr-125-2')
end

local function in_child(body)
  return child.lua_get('(function()\nlocal H = _G.review_helper\n' .. body .. '\nend)()')
end

T['workflow'] = MiniTest.new_set({ hooks = {
  pre_case = function()
    eq(vim.fn.executable('wt'), 1, 'Worktrunk is required for review integration tests')
    local help = vim.system({ 'wt', '--help' }, { text = true }):wait()
    eq((help.stdout or ''):find('worktrunk.dev', 1, true) ~= nil, true, 'wt must be Worktrunk')
    child.restart({ '-u', 'init.lua' })
    -- Parent-owned temp paths survive the child editor's normal exit.
    child.lua([[_G.review_helper = dofile('tests/helpers/review.lua'); _G.review_helper.setup(...)]],
      { vim.fn.tempname() })
  end,
  post_case = function()
    if child.is_running() then child.lua([[if _G.review_helper then _G.review_helper.cleanup() end]]) end
  end,
  post_once = child.stop,
} })

T['workflow']['single PR preserves the head files and resets HEAD and index to its merge base'] = function()
  local got = in_child([[
    H.command('ReviewPR 125')
    local current = H.current()
    local function git(...) return vim.system({'git', '-C', current.path, ...}, {text=true}):wait().stdout end
    return {
      head = vim.trim(git('rev-parse', 'HEAD')), want_base = H.main,
      source_head = current.head_sha, want_head = H.heads['125'],
      index = vim.trim(git('diff', '--cached', '--name-only')),
      text = vim.fn.readfile(current.path .. '/a.txt'),
      added = vim.fn.readfile(current.path .. '/added.txt'),
      status = git('status', '--porcelain'),
      original = H.git('status', '--porcelain'),
    }
  ]])
  eq(got.head, got.want_base)
  eq(got.source_head, got.want_head)
  eq(got.index, '')
  eq(got.text, { 'layer one', 'two', 'three' })
  eq(got.added, { 'new file' })
  eq(got.status:find('?? added.txt', 1, true) ~= nil, true)
  eq(got.original, '')
end

T['workflow']['fetches all stack pages and skips closed PRs while advancing'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local first = H.current().number
    H.command('ReviewStackNext')
    return { first, H.current().number, H.state().stacks['42'].current_pr,
      H.current().path == H.path(141) }
  ]]), { 125, 141, 141, true })
end

local function check_fixture_stack(order)
  local script = vim.fn.fnamemodify('scripts/test_review_live.lua', ':p')
  local result = in_child(([[
    local check = assert(loadfile(%q))
    local exit, message, cloned
    local workspaces, review = require('config.worktrees'), require('config.review')
    local function picker() error('unexpected interactive picker') end
    workspaces.on_first_visit, review.on_first_visit = picker, picker
    vim.cmd.cd(H.base)
    -- Hand the script our existing throwaway clone and intercept only the editor exit.
    local editor = setmetatable({
      env = { NVIM_REVIEW_TEST_REPO = 'review-tests/demo', NVIM_REVIEW_TEST_STACK = '42',
        NVIM_REVIEW_TEST_PRS = %q },
      fn = setmetatable({ tempname = function() return H.repo end }, { __index = vim.fn }),
      system = function(argv)
        assert(vim.deep_equal(argv, { 'gh', 'repo', 'clone', 'review-tests/demo', H.repo,
          '--', '--quiet', '--single-branch' }))
        cloned = true
        return { wait = function() return { code = 0 } end }
      end,
      cmd = setmetatable({ cd = vim.cmd.cd }, { __call = function(_, cmd)
        if cmd == 'qall!' or cmd == 'cquit 1' then exit = cmd else vim.cmd(cmd) end
      end }),
    }, { __index = vim, __newindex = vim })
    local stderr = { write = function(_, text) message = text end }
    setfenv(check, setmetatable({ vim = editor, io = { stderr = stderr } }, { __index = _G }))()
    local cleanup = { cloned, vim.fn.isdirectory(H.repo), vim.fn.isdirectory(H.state_dir),
      #vim.fn.glob(H.repo .. '.review-pr-*', false, true), vim.notify == H.capture_notice,
      workspaces.on_first_visit == picker and review.on_first_visit == picker }
    return { exit = exit, message = message, cleanup = cleanup }
  ]]):format(script, order))
  eq(result.cleanup, { true, 0, 0, 0, true, true }, result.message)
  return result
end

T['workflow']['the optional stack check verifies and cleans a fixture clone offline'] = function()
  local result = check_fixture_stack('125,141,112')
  eq(result.exit, 'qall!', result.message)
end

T['workflow']['the optional stack check reports an order mismatch and still cleans up'] = function()
  local result = check_fixture_stack('125,112,141')
  eq(result.exit, 'cquit 1')
  eq(result.message:find('unexpected stack order at position 2', 1, true) ~= nil, true, result.message)
end

T['workflow']['ReviewOpen opens the current PR using saved metadata without a GitHub request'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local opened
    vim.ui.open = function(url) opened = url; return {} end
    -- An API call here would fail; the browser URL comes from saved identity.
    vim.fn.writefile({'api'}, H.fixtures .. '/fail')
    H.command('ReviewOpen')
    return opened
  ]]), 'https://github.com/review-tests/demo/pull/125')
end

T['workflow']['ReviewOpen follows the current PR while advancing a stack'] = function()
  eq(in_child([[
    local opened = {}
    vim.ui.open = function(url) opened[#opened + 1] = url; return {} end
    H.command('ReviewStack 42')
    H.command('ReviewOpen')
    H.command('ReviewStackNext')
    H.command('ReviewOpen')
    return opened
  ]]), { 'https://github.com/review-tests/demo/pull/125', 'https://github.com/review-tests/demo/pull/141' })
end

T['workflow']['ReviewOpen outside a review reports an error without launching the browser'] = function()
  eq(in_child([[
    local opened = false
    vim.ui.open = function() opened = true; return {} end
    local ok, err = pcall(H.command, 'ReviewOpen')
    return { ok, err:find('not a PR review', 1, true) ~= nil, opened }
  ]]), { false, true, false })
end

T['workflow']['ReviewOpen reports browser-launch failures'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    vim.ui.open = function() return nil, 'no browser available' end
    local ok, err = pcall(H.command, 'ReviewOpen')
    return { ok, err:find('no browser available', 1, true) ~= nil }
  ]]), { false, true })
end

T['workflow']['ReviewApprove approves the current stack PR at its saved head without comments'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    H.command('ReviewStackNext')
    local current = H.current()
    vim.cmd.edit(current.path .. '/a.txt')
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { 'local edit' })
    H.command('ReviewApprove')
    local requests = vim.fn.readfile(H.fixtures .. '/requests.jsonl')
    local request = vim.json.decode(requests[#requests])
    return { request[8], request[14] == 'commit_id=' .. current.head_sha,
      H.current().number, H.state().stacks['42'].current_pr, vim.bo.modified, vim.fn.getline(1),
      H.notifications[#H.notifications].message }
  ]]), { 'repos/review-tests/demo/pulls/141/reviews', true, 141, 141, true, 'local edit', 'Approved PR #141' })
end

T['workflow']['ReviewApprove requires a review workspace before contacting GitHub'] = function()
  eq(in_child([[
    local ok, err = pcall(H.command, 'ReviewApprove')
    return { ok, err:find('not a PR review', 1, true) ~= nil,
      vim.fn.filereadable(H.fixtures .. '/requests.jsonl') }
  ]]), { false, true, 0 })
end

T['workflow']['ReviewApprove requires a refresh when the PR head has advanced'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current().head_sha
    local log = H.fixtures .. '/requests.jsonl'
    local before = #vim.fn.readfile(log)
    local head = H.advance_pr(125, function(path)
      vim.fn.writefile({ 'updated PR' }, path .. '/a.txt')
    end)
    local ok, err = pcall(H.command, 'ReviewApprove')
    local requests = vim.fn.readfile(log)
    local preflight = vim.json.decode(requests[#requests])
    local kept_old = H.current().head_sha == old
    H.command('ReviewRefresh')
    H.command('ReviewApprove')
    return { ok, err:find(':ReviewRefresh', 1, true) ~= nil, #requests - before, preflight[8],
      kept_old, H.current().head_sha == head, H.notifications[#H.notifications].message }
  ]]), { false, true, 1, 'repos/review-tests/demo/pulls/125', true, true, 'Approved PR #125' })
end

T['workflow']['ReviewApprove requires a refresh after retargeting a PR with the same head'] = function()
  eq(in_child([[
    H.command('ReviewPR 141')
    local pr = H.read_json('pr-141.json')
    assert(pr.base.sha ~= H.main)
    pr.base.sha = H.main
    H.json('pr-141.json', pr)
    local log = H.fixtures .. '/requests.jsonl'
    local before = #vim.fn.readfile(log)
    local ok, err = pcall(H.command, 'ReviewApprove')
    local requests = vim.fn.readfile(log)
    local last = vim.json.decode(requests[#requests])
    H.command('ReviewRefresh')
    H.command('ReviewApprove')
    return { ok, tostring(err):find(':ReviewRefresh', 1, true) ~= nil, #requests - before, last[8],
      H.current().merge_base == H.main, H.notifications[#H.notifications].message }
  ]]), { false, true, 1, 'repos/review-tests/demo/pulls/141', true, 'Approved PR #141' })
end

T['workflow']['ReviewApprove pins the reviewed commit when a push follows the snapshot check'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local reviewed = H.current().head_sha
    local updated = H.read_json('pr-125.json')
    updated.head.sha = H.heads['141']
    H.json('pr-125.next.json', updated)
    H.command('ReviewApprove')
    local requests = vim.fn.readfile(H.fixtures .. '/requests.jsonl')
    local approval = vim.json.decode(requests[#requests])
    return { H.read_json('pr-125.json').head.sha == updated.head.sha, updated.head.sha ~= reviewed,
      approval[8], approval[14] == 'commit_id=' .. reviewed, H.notifications[#H.notifications].message }
  ]]), { true, true, 'repos/review-tests/demo/pulls/125/reviews', true, 'Approved PR #125' })
end

T['workflow']['ReviewApprove reports a rejected approval'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    vim.fn.writefile({'event=APPROVE'}, H.fixtures .. '/fail')
    local ok, err = pcall(H.command, 'ReviewApprove')
    return { ok, err:find('injected GitHub failure', 1, true) ~= nil,
      #H.notifications, H.current().number }
  ]]), { false, true, 1, 125 })
end

T['workflow']['ReviewRefresh updates files and the merge base in the current stack workspace'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local old = H.current()
    vim.cmd.edit(old.path .. '/a.txt')
    local buf = vim.api.nvim_get_current_buf()
    local head = H.advance_pr(125, function(path)
      vim.fn.writefile({'new version', 'two', 'three'}, path .. '/a.txt')
      vim.fn.delete(path .. '/added.txt')
      vim.fn.writefile({'newly added'}, path .. '/new.txt')
    end)
    -- Move the PR's target to its previous head to exercise a new merge base.
    local pr = H.read_json('pr-125.json')
    pr.base.sha = old.head_sha
    H.json('pr-125.json', pr)
    vim.fn.writefile({'unrelated file'}, old.path .. '/local.txt')
    H.command('ReviewRefresh')
    local current = H.current()
    local disk_base = vim.fn.system({'git', '-C', current.path, 'rev-parse', 'HEAD'}):gsub('%s+$', '')
    local staged = vim.fn.system({'git', '-C', current.path, 'diff', '--cached', '--name-only'})
    local reloaded = vim.wait(1000, function()
      return vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == 'new version'
    end)
    return { current.path == old.path, current.head_sha == head, current.merge_base == old.head_sha,
      disk_base == old.head_sha, staged, vim.fn.filereadable(old.path .. '/added.txt'),
      vim.fn.readfile(old.path .. '/new.txt'), current.context.stack,
      H.state().stacks['42'].current_pr, vim.api.nvim_get_current_buf() == buf, reloaded,
      H.git('rev-parse', 'HEAD') == H.main, vim.fn.readfile(old.path .. '/local.txt') }
  ]]), { true, true, true, true, '', 0, { 'newly added' }, 42, 125, true, true, true, { 'unrelated file' } })
end

T['workflow']['ReviewRefresh reports when the saved head and base are current'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    H.command('ReviewRefresh')
    return { H.current().head_sha == old.head_sha, H.notifications[1].message }
  ]]), { true, 'PR #125 is already up to date' })
end

T['workflow']['ReviewRefresh preserves local edits to files added by the PR'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    H.advance_pr(125, function(path)
      vim.fn.writefile({'upstream change'}, path .. '/added.txt')
    end)
    vim.fn.writefile({'local experiment'}, old.path .. '/added.txt')
    local ok, err = pcall(H.command, 'ReviewRefresh')
    return { ok, err:find('added.txt', 1, true) ~= nil,
      H.current().head_sha == old.head_sha, vim.fn.readfile(old.path .. '/added.txt') }
  ]]), { false, true, true, { 'local experiment' } })
end

T['workflow']['ReviewRefresh preserves a staged version even when the files match the PR'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    H.advance_pr(125, function(path)
      vim.fn.writefile({'upstream change'}, path .. '/a.txt')
    end)
    vim.fn.system({'git', '-C', old.path, 'add', '--', 'a.txt'})
    assert(vim.v.shell_error == 0)
    local ok, err = pcall(H.command, 'ReviewRefresh')
    local staged = vim.fn.system({'git', '-C', old.path, 'diff', '--cached', '--name-only'})
    return { ok, err:find('staged changes', 1, true) ~= nil,
      H.current().head_sha == old.head_sha, staged }
  ]]), { false, true, true, 'a.txt\n' })
end

T['workflow']['ReviewRefresh refuses to overwrite an ignored file'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    H.advance_pr(125, function(path)
      vim.fn.writefile({'upstream version'}, path .. '/scratch.txt')
    end)
    vim.fn.mkdir(H.repo .. '/.git/info', 'p')
    vim.fn.writefile({'scratch.txt'}, H.repo .. '/.git/info/exclude', 'a')
    vim.fn.writefile({'local scratch'}, old.path .. '/scratch.txt')
    local ok, err = pcall(H.command, 'ReviewRefresh')
    return { ok, err:find('scratch.txt', 1, true) ~= nil,
      H.current().head_sha == old.head_sha, vim.fn.readfile(old.path .. '/scratch.txt') }
  ]]), { false, true, true, { 'local scratch' } })
end

T['workflow']['ReviewRefresh keeps the snapshot if fetching fails'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    local pr = H.read_json('pr-125.json')
    pr.head.sha = string.rep('f', 40)
    H.json('pr-125.json', pr)
    local ok = pcall(H.command, 'ReviewRefresh')
    return { ok, H.current().head_sha == old.head_sha, vim.fn.readfile(old.path .. '/a.txt') }
  ]]), { false, true, { 'layer one', 'two', 'three' } })
end

T['workflow']['ReviewRefresh restores prior files if updating the real index fails'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local old = H.current()
    H.advance_pr(125, function(path)
      vim.fn.writefile({'upstream version'}, path .. '/a.txt')
    end)
    local index = vim.trim(vim.fn.system({'git', '-C', old.path, 'rev-parse',
      '--path-format=absolute', '--git-path', 'index'}))
    assert(vim.v.shell_error == 0)
    vim.fn.writefile({}, index .. '.lock')
    local ok, err = pcall(H.command, 'ReviewRefresh')
    vim.fn.delete(index .. '.lock')
    return { ok, err:find('index.lock', 1, true) ~= nil,
      H.current().head_sha == old.head_sha, vim.fn.readfile(old.path .. '/a.txt') }
  ]]), { false, true, true, { 'layer one', 'two', 'three' } })
end

T['workflow']['starting at a middle PR shows only that layer including deletions'] = function()
  local got = in_child([[
    H.command('ReviewStack 42 141')
    local current = H.current()
    local out = vim.system({'git', '-C', current.path, 'diff', '--name-status'}, {text=true}):wait()
    return { number = current.number, base = current.merge_base, want_base = H.heads['103'],
      changes = out.stdout, deleted = vim.fn.filereadable(current.path .. '/deleted.txt'),
      earlier_layer = vim.fn.readfile(current.path .. '/added.txt') }
  ]])
  eq(got.number, 141)
  eq(got.base, got.want_base)
  eq(got.changes, 'M\ta.txt\nD\tdeleted.txt\n')
  eq(got.deleted, 0)
  eq(got.earlier_layer, { 'new file' })
end

T['workflow']['invalid starting PR does not create a worktree or switch'] = function()
  eq(in_child([[
    local ok, err = pcall(H.command, 'ReviewStack 42 999')
    return { ok, err:find('does not belong', 1, true) ~= nil,
      require('config.worktrees').canonical(vim.uv.cwd()) == H.repo,
      #vim.fn.glob(H.repo .. '.review-pr-*', false, true) }
  ]]), { false, true, true, 0 })
end

T['workflow']['closed starting PR is rejected'] = function()
  eq(in_child([[
    local ok, err = pcall(H.command, 'ReviewStack 42 103')
    return { ok, err:find('not open', 1, true) ~= nil, H.current() == nil }
  ]]), { false, true, true })
end

T['workflow']['completion restores the original layout and removes only the current review'] = function()
  eq(in_child([[
    vim.cmd('vsplit ' .. vim.fn.fnameescape(H.repo .. '/deleted.txt'))
    H.command('ReviewStack 42')
    local path = H.current().path
    H.command('ReviewStackNext')
    local removed = H.current().path
    H.command('ReviewDone')
    return { require('config.worktrees').canonical(vim.uv.cwd()) == H.repo,
      #vim.api.nvim_tabpage_list_wins(0), vim.fs.basename(vim.api.nvim_buf_get_name(0)),
      vim.fn.filereadable(path .. '/added.txt'), H.state().stacks['42'].current_pr,
      vim.fn.isdirectory(removed), H.state().reviews['141'] == nil,
      vim.fn.filereadable(require('config.worktrees').session_file(removed)),
      H.git('branch', '--list', 'review-pr-141') }
  ]]), { true, 2, 'deleted.txt', 1, 141, 0, true, 0, '' })
end

T['workflow']['revisiting a review restores its layout and preserves personal edits'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local path = H.current().path
    vim.cmd.edit(path .. '/added.txt')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'personal experiment' })
    vim.cmd.write()
    vim.cmd('vsplit ' .. vim.fn.fnameescape(path .. '/a.txt'))
    assert(require('config.worktrees').switch(H.repo))
    H.command('ReviewPR 125')
    return { vim.fn.readfile(path .. '/added.txt'), #vim.api.nvim_tabpage_list_wins(0),
      vim.fs.basename(vim.api.nvim_buf_get_name(0)) }
  ]]), { { 'personal experiment' }, 2, 'a.txt' })
end

T['workflow']['unsaved buffers block navigation without advancing saved progress'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    vim.cmd.edit(H.current().path .. '/a.txt')
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { 'unsaved' })
    local ok, err = pcall(H.command, 'ReviewStackNext')
    return { ok, err:find('unsaved buffers', 1, true) ~= nil,
      H.current().number, H.state().stacks['42'].current_pr, vim.bo.modified }
  ]]), { false, true, 125, 125, true })
end

T['workflow']['API failure keeps the current workspace and resume point'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    vim.fn.writefile({'stacks/42'}, H.fixtures .. '/fail')
    local ok, err = pcall(H.command, 'ReviewStackNext')
    return { ok, err:find('injected GitHub failure', 1, true) ~= nil,
      H.current().number, H.state().stacks['42'].current_pr }
  ]]), { false, true, 125, 125 })
end

T['workflow']['fetch failure does not switch or advance'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local pr = H.read_json('pr-141.json')
    pr.head.sha = string.rep('f', 40)
    H.json('pr-141.json', pr)
    local ok = pcall(H.command, 'ReviewStackNext')
    return { ok, H.current().number, H.state().stacks['42'].current_pr,
      vim.fn.isdirectory(H.path(141)) }
  ]]), { false, 125, 125, 0 })
end

T['workflow']['GraphQL errors are not treated as an empty stack'] = function()
  eq(in_child([[
    H.json('page1.json', {errors={{message='unavailable'}}})
    local ok, err = pcall(H.command, 'ReviewStack 42')
    return { ok, err:find('GraphQL returned errors', 1, true) ~= nil, H.current() == nil }
  ]]), { false, true, true })
end

T['workflow']['repeated pagination cursors fail without switching'] = function()
  eq(in_child([[
    local page = H.read_json('page2.json')
    page.data.node.entries.pageInfo = {hasNextPage=true, endCursor='second-page'}
    H.json('page2.json', page)
    local ok, err = pcall(H.command, 'ReviewStack 42')
    return { ok, err:find('invalid stack cursor', 1, true) ~= nil, H.current() == nil }
  ]]), { false, true, true })
end

T['workflow']['end of stack keeps the current review and reports completion'] = function()
  eq(in_child([[
    H.command('ReviewStack 42 112')
    H.command('ReviewStackNext')
    return { H.current().number, H.state().stacks['42'].current_pr,
      H.notifications[#H.notifications].message }
  ]]), { 112, 112, 'end of review stack' })
end

T['workflow']['previous returns to the earlier review with its layout and resume point'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local first = H.current().path
    vim.cmd.edit(first .. '/added.txt')
    H.command('ReviewStackNext')
    local second = H.current().path
    H.command('ReviewStackPrev')
    return { H.current().number, H.state().stacks['42'].current_pr,
      require('config.worktrees').canonical(vim.uv.cwd()) == first,
      vim.fs.basename(vim.api.nvim_buf_get_name(0)), vim.fn.isdirectory(second),
      H.current().context.return_root == H.repo }
  ]]), { 125, 125, true, 'added.txt', 1, true })
end

T['workflow']['start of stack keeps the current review and reports it'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    H.command('ReviewStackPrev')
    return { H.current().number, H.state().stacks['42'].current_pr,
      H.notifications[#H.notifications].message }
  ]]), { 125, 125, 'start of review stack' })
end

T['workflow']['switching through Worktrees also updates the stack resume point'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local first = H.current().path
    H.command('ReviewStackNext')
    assert(require('config.worktrees').switch(first))
    vim.wait(30, function() return false end, 10)
    return H.state().stacks['42'].current_pr
  ]]), 125)
end

T['workflow']['numeric command arguments are validated before work begins'] = function()
  eq(in_child([[
    local result = {}
    for _, cmd in ipairs({'ReviewPR -1', 'ReviewStack 0', 'ReviewStack 42 xyz', 'ReviewPR 1 2', 'ReviewStack 1 2 3'}) do
      local ok = pcall(H.command, cmd)
      result[#result + 1] = ok
    end
    return result
  ]]), { false, false, false, false, false })
end

T['workflow']['editing during asynchronous discovery cancels the switch'] = function()
  eq(in_child([[
    vim.cmd('ReviewStack 42')
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { 'edited while fetching' })
    vim.wait(20000, function() return not require('config.review').busy end, 10)
    return { H.current() == nil, vim.bo.modified,
      require('config.worktrees').canonical(vim.uv.cwd()) == H.repo,
      H.notifications[#H.notifications].message:find('unsaved buffers', 1, true) ~= nil }
  ]]), { true, true, true, true })
end

T['workflow']['changing workspace during discovery does not pull the user back'] = function()
  eq(in_child([[
    vim.fn.mkdir(H.base .. '/elsewhere', 'p')
    vim.cmd('ReviewStack 42')
    vim.cmd.cd(H.base .. '/elsewhere')
    vim.wait(20000, function() return not require('config.review').busy end, 10)
    return { vim.fs.basename(vim.uv.cwd()),
      H.notifications[#H.notifications].message:find('workspace changed', 1, true) ~= nil }
  ]]), { 'elsewhere', true })
end

T['workflow']['overlapping commands do not start a second review'] = function()
  eq(in_child([[
    vim.cmd('ReviewStack 42')
    vim.cmd('ReviewPR 141')
    vim.wait(20000, function() return not require('config.review').busy end, 10)
    return { H.current().number, H.notifications[1].message }
  ]]), { 125, 'a review command is already running' })
end

T['workflow']['an occupied review path is preserved and rejected'] = function()
  eq(in_child([[
    local path = H.path(125)
    vim.fn.mkdir(path, 'p')
    vim.fn.writefile({'keep me'}, path .. '/sentinel')
    local ok, err = pcall(H.command, 'ReviewPR 125')
    return { ok, type(err) == 'string',
      vim.fn.readfile(path .. '/sentinel'), H.current() == nil }
  ]]), { false, true, { 'keep me' }, true })
end

T['workflow']['incomplete reviews are preserved rather than reset'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local path = H.current().path
    assert(require('config.worktrees').switch(H.repo))
    local data = H.state()
    data.reviews['125'].ready = false
    vim.fn.writefile({vim.json.encode(data)}, H.state_dir .. '/state.json')
    vim.fn.writefile({'keep this experiment'}, path .. '/added.txt')
    local ok, err = pcall(H.command, 'ReviewPR 125')
    return { ok, err:find('preparation is incomplete', 1, true) ~= nil,
      vim.fn.readfile(path .. '/added.txt'), H.current() == nil }
  ]]), { false, true, { 'keep this experiment' }, true })
end

T['workflow']['malformed JSON does not create review state'] = function()
  eq(in_child([[
    vim.fn.writefile({'not json'}, H.fixtures .. '/stack.json')
    local ok, err = pcall(H.command, 'ReviewStack 42')
    return { ok, err:find('invalid JSON response', 1, true) ~= nil,
      vim.fn.filereadable(H.state_dir .. '/state.json') }
  ]]), { false, true, 0 })
end

T['workflow']['stack size changes between pages are rejected'] = function()
  eq(in_child([[
    local page = H.read_json('page2.json')
    page.data.node.size = 5
    H.json('page2.json', page)
    local ok, err = pcall(H.command, 'ReviewStack 42')
    return { ok, err:find('stack changed while fetching', 1, true) ~= nil, H.current() == nil }
  ]]), { false, true, true })
end

T['workflow']['a PR removed from the stack cannot advance using stale membership'] = function()
  eq(in_child([[
    H.command('ReviewStack 42')
    local page = H.read_json('page1.json')
    page.data.node.entries.nodes[2].pullRequest.number = 999
    H.json('page1.json', page)
    local ok, err = pcall(H.command, 'ReviewStackNext')
    return { ok, err:find('no longer belongs', 1, true) ~= nil,
      H.current().number, H.state().stacks['42'].current_pr }
  ]]), { false, true, 125, 125 })
end

T['workflow']['the existing diff gutter sees a PR change against the reset index'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    vim.cmd.edit(H.current().path .. '/a.txt')
    local diff = require('mini.diff')
    local ready = vim.wait(10000, function()
      local data = diff.get_buf_data(0)
      return data and data.hunks and #data.hunks > 0
    end, 20)
    local data = diff.get_buf_data(0)
    return { ready, data and data.hunks[1].buf_start, data and data.hunks[1].type }
  ]]), { true, 1, 'change' })
end

T['workflow']['first entry opens the real changed-file picker at the review root including new files'] = function()
  eq(in_child([[
    require('config.review').on_first_visit = H.review_first_visit
    H.command('ReviewPR 125')
    local picker = vim.bo.filetype == 'fzf'
    local includes_added = vim.wait(10000, function()
      return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n'):find('added.txt', 1, true) ~= nil
    end, 20)
    local number = H.current().number
    if vim.bo.buftype == 'terminal' then vim.api.nvim_chan_send(vim.bo.channel, '\003') end
    vim.wait(1000, function() return vim.bo.filetype ~= 'fzf' end, 10)
    return { picker, includes_added, number }
  ]]), { true, true, 125 })
end

T['workflow']['Worktrunk creates the review beside the main worktree with its own branch'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local current = H.current()
    return { current.path == H.path(125), current.branch,
      vim.fn.isdirectory(H.state_dir .. '/worktrees') }
  ]]), { true, 'review-pr-125', 0 })
end

T['workflow']['an existing branch with the review name gets a suffixed review branch and survives completion'] = function()
  eq(in_child([[
    H.git('branch', 'review-pr-125', 'HEAD')
    local before = H.git('rev-parse', 'review-pr-125')
    H.command('ReviewPR 125')
    local current = H.current()
    local got = { current.branch, current.path == require('config.worktrees').canonical(H.repo .. '.review-pr-125-2'),
      vim.fn.isdirectory(H.path(125)) }
    H.command('ReviewDone')
    vim.list_extend(got, { H.git('rev-parse', 'review-pr-125') == before,
      H.git('branch', '--list', 'review-pr-125-2'), H.state().reviews['125'] == nil })
    return got
  ]]), { 'review-pr-125-2', true, 0, true, '', true })
end

T['workflow']['a checked-out local branch tracking the PR head branch is left untouched'] = function()
  eq(in_child([[
    H.git('remote', 'set-branches', '--add', 'origin', 'layer-125')
    H.git('fetch', '-q', 'origin')
    H.git('switch', '-q', '--track', '-c', 'layer-125', 'origin/layer-125')
    vim.fn.writefile({ 'local work' }, H.repo .. '/local.txt')
    H.git('add', 'local.txt')
    H.git('-c', 'core.hooksPath=/dev/null', 'commit', '-qm', 'local work')
    local before = { H.git('rev-parse', 'layer-125'), H.git('rev-parse', 'origin/layer-125') }
    H.command('ReviewPR 125')
    local current = H.current()
    local got = { current.branch, current.head_sha == H.heads['125'],
      vim.fn.readfile(current.path .. '/a.txt')[1], vim.fn.filereadable(current.path .. '/local.txt') }
    H.command('ReviewDone')
    vim.list_extend(got, { H.git('rev-parse', 'layer-125') == before[1],
      H.git('rev-parse', 'origin/layer-125') == before[2], before[1] ~= before[2],
      H.git('branch', '--show-current'), H.git('branch', '--list', 'review-pr-125') })
    return got
  ]]), { 'review-pr-125', true, 'layer one', 0, true, true, true, 'layer-125', '' })
end

T['workflow']['Worktrunk custom paths are honored including spaces'] = function()
  eq(in_child([[
    local template = H.base .. '/custom trees/{{ repo }}/{{ branch | sanitize }}'
    vim.fn.writefile({'worktree-path = ' .. vim.json.encode(template)}, H.base .. '/worktrunk.toml')
    H.command('ReviewPR 125')
    local path = H.current().path
    local expected = require('config.worktrees').canonical(H.base .. '/custom trees/source/review-pr-125')
    H.command('ReviewDone')
    return { path == expected, vim.fn.isdirectory(path), H.state().reviews['125'] == nil }
  ]]), { true, 0, true })
end

T['workflow']['Worktrunk is required before review preparation starts'] = function()
  eq(in_child([[
    -- Git still needs to identify the repository before deciding if a new checkout is needed.
    assert(vim.uv.fs_symlink(vim.fn.exepath('git'), H.bin .. '/git'))
    vim.env.PATH = H.bin
    local ok, err = pcall(H.command, 'ReviewPR 125')
    return { ok, err:find('Worktrunk (wt) is required', 1, true) ~= nil,
      vim.fn.isdirectory(H.path(125)) }
  ]]), { false, true, 0 })
end

T['workflow']['completion refuses to remove a worktree switched to an unrelated branch'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local path = H.current().path
    local out = vim.system({'git', '-C', path, '-c', 'core.hooksPath=/dev/null',
      'switch', '--create', 'unrelated-branch'}, {text=true}):wait()
    assert(out.code == 0, out.stderr)
    local ok, err = pcall(H.command, 'ReviewDone')
    return { ok, err:find('different branch', 1, true) ~= nil,
      vim.fn.isdirectory(path), H.state().reviews['125'] ~= nil }
  ]]), { false, true, 1, true })
end

T['workflow']['legacy state-directory reviews relocate with their files and saved layout'] = function()
  eq(in_child([[
    H.command('ReviewPR 125')
    local path = H.current().path
    vim.cmd.edit(path .. '/added.txt')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {'saved experiment'})
    vim.cmd.write()
    vim.cmd('vsplit ' .. vim.fn.fnameescape(path .. '/a.txt'))
    assert(require('config.worktrees').switch(H.repo))
    local old = H.state_dir .. '/worktrees/pr-125'
    vim.fn.mkdir(vim.fs.dirname(old), 'p')
    H.git('worktree', 'move', path, old)
    local detached = vim.system({'git', '-C', old, '-c', 'core.hooksPath=/dev/null',
      'switch', '--detach'}, {text=true}):wait()
    assert(detached.code == 0, detached.stderr)
    H.git('branch', '-D', 'review-pr-125')
    local wt = require('config.worktrees')
    local session = table.concat(vim.fn.readfile(wt.session_file(path)), '\n')
    session = session:gsub(path:gsub('(%W)', '%%%1'), function() return old end)
    vim.fn.writefile(vim.split(session, '\n', {plain=true}), wt.session_file(old))
    vim.fn.delete(wt.session_file(path))
    local data = H.state()
    data.reviews['125'].path, data.reviews['125'].branch = old, nil
    vim.fn.writefile({vim.json.encode(data)}, H.state_dir .. '/state.json')
    H.command('ReviewPR 125')
    return { H.current().path == path, vim.fn.isdirectory(old),
      vim.fn.readfile(path .. '/added.txt'), #vim.api.nvim_tabpage_list_wins(0),
      vim.fs.basename(vim.api.nvim_buf_get_name(0)) }
  ]]), { true, 0, {'saved experiment'}, 2, 'a.txt' })
end

T['workflow']['a normal editor exit saves the active session and a fresh editor resumes it'] = function()
  -- Keep only filesystem locations across processes. No module globals or
  -- Neovim buffers survive the normal :qall and fresh child startup.
  local saved = in_child([[
    H.command('ReviewStack 42 141')
    local path = H.current().path
    vim.cmd.edit(path .. '/a.txt')
    vim.cmd('vsplit ' .. vim.fn.fnameescape(path .. '/added.txt'))
    vim.api.nvim_win_set_cursor(0, {1, 3})
    return { base=H.base, repo=H.repo, remote=H.remote, fixtures=H.fixtures, bin=H.bin,
      state_dir=H.state_dir, old_path=H.old_path, path=path }
  ]])
  child.lua([[vim.defer_fn(function() vim.cmd('qall') end, 20)]])
  eq(vim.fn.jobwait({ child.job.id }, 5000), { 0 })
  child.stop()
  child.restart({ '-u', 'init.lua' })
  child.lua([[
    _G.review_helper = dofile('tests/helpers/review.lua')
    local H, saved = _G.review_helper, ...
    for key, value in pairs(saved) do H[key] = value end
    H.notifications = {}
    H.old_notify = vim.notify
    vim.notify = H.capture_notice
    vim.env.PATH = H.bin .. ':' .. H.old_path
    vim.env.NVIM_REVIEW_FIXTURES = H.fixtures
    H.configure_worktrunk()
    require('config.worktrees').on_first_visit = function() end
    require('config.review').on_first_visit = function() end
    vim.cmd.cd(H.repo)
    vim.cmd('ReviewStack 42')
    assert(vim.wait(20000, function() return not require('config.review').busy end, 10))
  ]], { saved })
  eq(in_child([[
    return { H.current().number, #vim.api.nvim_tabpage_list_wins(0),
      vim.fs.basename(vim.api.nvim_buf_get_name(0)), vim.api.nvim_win_get_cursor(0),
      H.current().context.return_root == H.repo }
  ]]), { 141, 2, 'added.txt', { 1, 3 }, true })
end

return T
