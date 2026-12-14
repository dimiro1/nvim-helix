-- Exercise generated tasks with a scripted process boundary. No network or worktrees.
local calls, replies = {}, {}
local closed = false
local function system(argv, opts, done)
  if argv[1] == 'pending' then
    return { close = function(_, on_close)
      closed = true
      on_close()
    end }
  end
  if argv[1] == 'git' or argv[1] == 'gh' or argv[1] == 'rg' then
    assert(opts.cwd == '/workspace')
  end
  table.insert(calls, argv)
  local reply = assert(table.remove(replies, 1), 'Unexpected command: ' .. vim.inspect(argv))
  done({ code = reply[1], signal = 0, stdout = reply[2], stderr = reply[3] })
end

local editor = setmetatable({ system = system }, { __index = vim })
local env = setmetatable({ vim = editor }, { __index = _G })
package.loaded['config.async'] = setfenv(assert(loadfile('lua/config/async.lua')), env)()
-- A cancelled task must forward cancellation to the process handle.
local pending = vim.async.run(require('config.async').system, { 'pending' })
pending:close()
local completed, reason = pending:pwait(2000)
assert(closed and not completed and reason == 'closed')

package.loaded['config.git'] = dofile('lua/config/git.lua')
local github = dofile('lua/config/github.lua')
package.loaded['config.github'] = github
local workflows = dofile('lua/config/workflows.lua')
local git = dofile('lua/config/review/git.lua')

replies = { { 0, 'https://github.com/example/fork.git\n' }, { 0, 'repo metadata' } }
assert(git.resolve_origin('/workspace'):wait(2000) == 'repo metadata')
assert(vim.deep_equal(calls, {
  { 'git', 'remote', 'get-url', 'origin' },
  { 'gh', 'repo', 'view', 'https://github.com/example/fork.git', '--json', 'nameWithOwner,url' },
}))

-- A fork on a private host must keep its own identity for REST and GraphQL.
calls, replies = {}, {
  { 0, 'git@code.example.org:team/fork.git\n' },
  { 0, '{"url":"https://code.example.org/team/fork","nameWithOwner":"team/fork"}' },
  { 0, '{"number":17}' },
  { 0, '{"data":{"node":{"id":"a=b"}}}' },
}
local query = 'query($id: ID!) { node(id: $id) { id } }'
local function lookup()
  local repo = github.repository('/workspace')
  assert(vim.deep_equal(repo, { host = 'code.example.org', name = 'team/fork' }))
  assert(github.api(repo, 'pulls/17', '/workspace').number == 17)
  return github.graphql(repo, '/workspace', query, { id = 'a=b' }).node.id
end
assert(vim.async.run(lookup):wait(2000) == 'a=b')
assert(calls[2][4] == 'git@code.example.org:team/fork.git')
assert(calls[3][4] == 'code.example.org' and calls[3][9] == 'repos/team/fork/pulls/17')
assert(vim.deep_equal(calls[4], {
  'gh', 'api', '--hostname', 'code.example.org', 'graphql', '-f', 'query=' .. query, '-f', 'id=a=b',
}))

calls, replies = {}, { { 0, 'url' }, { 0, '{"nameWithOwner":"incomplete"}' } }
local valid, message = vim.async.run(function() return github.repository('/workspace') end):pwait(2000)
assert(not valid and message == 'invalid GitHub repository response' and #calls == 2)

local snapshot = { head_sha = 'head', base_sha = 'base' }
calls, replies = {}, { { 0, '' }, { 0, 'common\n' } }
local task = git.fetch_snapshot('/workspace', snapshot)
assert(not task:completed())
assert(task:wait(2000) == 'common')
assert(vim.deep_equal(calls, {
  { 'git', 'fetch', '--no-tags', '--no-write-fetch-head', 'origin', 'head', 'base' },
  { 'git', 'merge-base', 'base', 'head' },
}))

calls, replies = {}, { { 1, '', 'network unavailable\n' } }
local ok, err = git.fetch_snapshot('/workspace', snapshot):pwait(2000)
assert(not ok and err == 'git: network unavailable' and #calls == 1)

replies = { { 1, '' }, { 0, 'src/b\0a\nb/c\0src/a\0' } }
assert(#workflows.directory_entries('/workspace'):wait(2000) == 0)
assert(vim.deep_equal(workflows.directory_entries('/workspace'):wait(2000), { 'a\nb', 'src' }))

-- A socket can appear twice and a listener can exit during lookup.
calls, replies = {}, { { 0, '13\n13\n24\n' }, { 0, '/bin/server\n' }, { 1, '' } }
package.loaded['config.workflows'] = workflows
local selected, confirmed, killed, notices = 0, 0, 0, {}
local process_editor = setmetatable({
  ui = { select = function(_, _, choose)
    selected = selected + 1
    choose(nil)
  end },
  fn = { confirm = function() confirmed = confirmed + 1 end },
  uv = { kill = function() killed = killed + 1 end },
  notify = function(msg, level) table.insert(notices, { msg, level }) end,
}, { __index = editor })
local process_env = setmetatable({ vim = process_editor }, { __index = _G })
local processes = setfenv(assert(loadfile('lua/config/processes.lua')), process_env)()
local listeners = workflows.listeners(8080, processes.parse_pids):wait(2000)
assert(#calls == 3)
assert(vim.deep_equal(listeners, { { pid = 13, name = 'server' }, { pid = 24, name = '?' } }))

-- Cancel the picker and fail a lookup without ever reaching confirmation.
replies = { { 0, '13\n24\n' }, { 0, 'one' }, { 0, 'two' } }
processes.kill(8080):wait(2000)
assert(selected == 1 and #notices == 0)
replies = { { 2, '', 'lookup failed' } }
assert(not processes.kill(8080):pwait(2000))
assert(vim.deep_equal(notices, { { 'lsof: lookup failed', vim.log.levels.ERROR } }))
assert(confirmed == 0 and killed == 0)
print('Generated workflows verified')
