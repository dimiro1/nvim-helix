local async = require('config.async')
local T = MiniTest.new_set()
local eq = MiniTest.expect.equality

T['system yields and resumes on the main loop with both output streams'] = function()
  local task = vim.async.run(function()
    local out = assert(async.system({ 'sh', '-c', 'printf result; printf warning >&2; exit 7' }))
    return { out.code, out.stdout, out.stderr, vim.in_fast_event() }
  end)
  eq(task:completed(), false)
  eq(task:wait(5000), { 7, 'result', 'warning', false })
end

T['launch failures are distinct from nonzero exit codes'] = function()
  local out, err = vim.async.run(async.system, { vim.fn.tempname() }):wait(5000)
  eq(out, nil)
  eq(type(err), 'string')
  local function check_missing_root()
    return require('config.worktrunk').check(vim.fn.tempname())
  end
  local available, wt_err = vim.async.run(check_missing_root):wait(5000)
  eq(available, nil)
  eq(vim.startswith(wt_err, 'cannot start Worktrunk:'), true)
end

T['checked commands report stderr or fall back to exit status'] = function()
  local function failure(script)
    local ok, err = vim.async.run(async.checked, { 'sh', '-c', script }):pwait(5000)
    eq(ok, false)
    return err
  end
  eq(failure('echo unavailable >&2; exit 1'), 'sh: unavailable')
  eq(failure('exit 2'), 'sh: exit status 2')
end

T['an accepted empty result still exposes the exit code and both streams'] = function()
  local function lookup()
    local result = async.checked({ 'sh', '-c', 'printf note >&2; exit 1' }, {}, 1)
    return { result.code, result.stdout, result.stderr }
  end
  eq(vim.async.run(lookup):wait(5000), { 1, '', 'note' })
end

T['command trims text in the requested directory without changing the editor cwd'] = function()
  local cwd = vim.uv.cwd()
  local dir = vim.fn.tempname() .. ' with spaces'
  vim.fn.mkdir(dir, 'p')
  local function pwd() return async.command({ 'pwd', '-P' }, dir) end
  local path = vim.async.run(pwd):wait(5000)
  eq(path, vim.uv.fs_realpath(dir))
  eq(vim.uv.cwd(), cwd)
end

T['closing the task interrupts its pending process'] = function()
  local task = vim.async.run(async.system, { 'sleep', '10' })
  task:close()
  local ok, err = task:pwait(5000)
  eq(ok, false)
  eq(err, 'closed')
end

return T
