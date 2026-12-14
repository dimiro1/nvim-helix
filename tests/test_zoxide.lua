local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

local eq = MiniTest.expect.equality

T['zoxide is wired'] = function()
  local missing = child.lua_get([[(function()
    local zoxide, out = require('config.zoxide'), {}
    for _, name in ipairs({ 'pick', 'jump', 'setup', 'top', 'start_in_top' }) do
      if type(zoxide[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['a VimEnter hook in the config.zoxide group lands the start directory'] = function()
  eq(
    child.lua_get([[(function()
      for _, au in ipairs(vim.api.nvim_get_autocmds({
        group = 'config.zoxide',
        event = 'VimEnter',
      })) do
        return true
      end
      return false
    end)()]]),
    true
  )
end

T[':Z offers directories in zoxide order and changes to the chosen path'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local got = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    local parent = assert(vim.uv.fs_realpath(data))
    local first, second = parent .. '/frequent', parent .. '/path #2 | notes'
    for _, dir in ipairs({ second, first, first, first }) do
      vim.fn.mkdir(dir, 'p')
      vim.fn.system({ 'zoxide', 'add', dir })
      assert(vim.v.shell_error == 0)
    end
    local seen = {}
    vim.ui.select = function(items, opts, on_choice)
      seen.prompt = opts.prompt
      seen.ordered = vim.deep_equal(items, { first, second })
      seen.label = opts.format_item(items[2])
        == ('path #2 | notes  ' .. vim.fn.fnamemodify(parent, ':~'))
      vim.fn.writefile({ 'preview fixture' }, second .. '/note.txt')
      local preview = opts.preview_item(items[2])
      seen.preview = vim.api.nvim_buf_get_lines(preview.buf, 0, -1, false)
      on_choice(items[2])
      seen.preview_disposed = not vim.api.nvim_buf_is_valid(preview.buf)
    end
    vim.cmd.Z()
    seen.changed = vim.fn.getcwd() == second
    return seen
  end)()]])
  eq(got, {
    ordered = true,
    label = true,
    changed = true,
    preview = { 'note.txt' },
    preview_disposed = true,
    prompt = child.lua_get([[require('config.pickers').PROMPTS.zoxide]]),
  })
end

T['the fuzzy menu shows distinct directory names under a long common parent'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  child.o.columns = 80
  child.o.lines = 25
  child.lua([[
    local db = vim.fn.tempname()
    vim.fn.mkdir(db, 'p')
    vim.env._ZO_DATA_DIR = db
    local parent = db .. '/' .. ('workspace-parent-segment/'):rep(4)
    for _, name in ipairs({ 'alpha-important', 'beta-important' }) do
      local dir = parent .. name
      vim.fn.mkdir(dir, 'p')
      vim.fn.system({ 'zoxide', 'add', dir })
      assert(vim.v.shell_error == 0)
    end
  ]])
  child.type_keys('<Space>z')
  eq(child.lua_get([[vim.wait(5000, function()
    local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    return vim.bo.filetype == 'fzf'
      and screen:find('alpha-important', 1, true) ~= nil
      and screen:find('beta-important', 1, true) ~= nil
  end, 20)]]), true)
  child.type_keys('<C-c>')
end

T['Space z launches the picker and cancelling leaves the directory alone'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  child.lua([[
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    vim.fn.system({ 'zoxide', 'add', data })
    _G.original_cwd = vim.fn.getcwd()
    vim.ui.select = function(items, opts, on_choice)
      _G.zoxide_opened = #items == 1
      local preview = opts.preview_item(items[1])
      on_choice(nil)
      _G.preview_closed = not vim.api.nvim_buf_is_valid(preview.buf)
    end
  ]])
  child.type_keys('<Space>z')
  eq(child.lua_get([[{ zoxide_opened, vim.fn.getcwd() == original_cwd }]]), { true, true })
  eq(child.lua_get([[preview_closed]]), true)
end

T['pick reports an empty zoxide database without opening a menu'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local got = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    local seen = { opened = false }
    vim.ui.select = function()
      seen.opened = true
    end
    vim.notify = function(msg, level) seen.message, seen.warn = msg, level == vim.log.levels.WARN end
    require('config.zoxide').pick()
    return seen
  end)()]])
  eq(got, { opened = false, message = 'zoxide: no recent directories', warn = true })
end

T[':Z command is registered'] = function()
  eq(child.lua_get([[vim.api.nvim_get_commands({})['Z'] ~= nil]]), true)
  eq(child.lua_get([[vim.api.nvim_get_commands({}).Z.nargs]]), '*')
  eq(child.lua_get([[vim.api.nvim_get_commands({}).Z.desc]]), 'Jump to a recent directory (zoxide)')
end

T[':Z passes each search term to zoxide and preserves escaped spaces'] = function()
  local result = child.lua([[
    local original = vim.fn.getcwd()
    local args, notice
    local systemlist, executable = vim.fn.systemlist, vim.fn.executable
    vim.fn.executable = function() return 1 end
    vim.fn.systemlist = function(argv) args = argv; return {} end
    vim.notify = function(msg, level) notice = { msg, level } end
    vim.cmd('Z parent path\\ with\\ spaces')
    vim.fn.systemlist, vim.fn.executable = systemlist, executable
    return { args, notice, vim.fn.getcwd() == original }
  ]])
  eq(result, {
    { 'zoxide', 'query', 'parent', 'path with spaces' },
    { 'zoxide: no match for parent path with spaces', vim.log.levels.WARN },
    true,
  })
end

T['without zoxide both invocation forms report the missing tool and skip lookup'] = function()
  local result = child.lua([[
    local notices = {}
    local executable, systemlist = vim.fn.executable, vim.fn.systemlist
    vim.fn.executable = function() return 0 end
    vim.fn.systemlist = function() error('unexpected query') end
    vim.notify = function(msg, level) table.insert(notices, { msg, level }) end
    vim.cmd.Z()
    vim.cmd('Z project')
    assert(require('config.zoxide').top() == nil)
    vim.fn.executable, vim.fn.systemlist = executable, systemlist
    return notices
  ]])
  local unavailable = { 'zoxide not found on PATH', vim.log.levels.ERROR }
  eq(result, { unavailable, unavailable })
end

T[':Z jumps to the best frecent match'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local result = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data -- hermetic db for this test only
    local target = vim.fn.tempname() .. '/proj' .. vim.fn.rand()
    vim.fn.mkdir(target, 'p')
    vim.fn.system({ 'zoxide', 'add', target })
    vim.cmd.Z(vim.fs.basename(target))
    return {
      got = vim.uv.fs_realpath(vim.fn.getcwd()),
      want = vim.uv.fs_realpath(target),
    }
  end)()]])
  eq(result.got, result.want)
end

T['every :cd feeds the zoxide db (shell-hook parity)'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local found = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    local target = vim.fn.tempname() .. '/visited' .. vim.fn.rand()
    vim.fn.mkdir(target, 'p')
    vim.cmd.cd(target)
    local want = vim.uv.fs_realpath(target)
    for _, line in ipairs(vim.fn.systemlist({ 'zoxide', 'query', '--list' })) do
      if vim.uv.fs_realpath(line) == want then
        return true
      end
    end
    return false
  end)()]])
  eq(found, true)
end

T['top returns the highest-scored directory'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local result = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data -- hermetic db for this test only
    local target = vim.fn.tempname() .. '/top' .. vim.fn.rand()
    vim.fn.mkdir(target, 'p')
    -- Repeated adds raise the frecency score, so this lone entry tops it.
    vim.fn.system({ 'zoxide', 'add', target })
    vim.fn.system({ 'zoxide', 'add', target })
    return {
      got = vim.uv.fs_realpath(require('config.zoxide').top()),
      want = vim.uv.fs_realpath(target),
    }
  end)()]])
  eq(result.got, result.want)
end

T['top is nil on an empty database'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  eq(
    child.lua_get([[(function()
      local data = vim.fn.tempname()
      vim.fn.mkdir(data, 'p')
      vim.env._ZO_DATA_DIR = data -- empty db, nothing added
      return require('config.zoxide').top()
    end)()]]),
    vim.NIL
  )
end

T['start_in_top lands in the top directory under Neovide with no args'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local result = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    local target = vim.fn.tempname() .. '/proj' .. vim.fn.rand()
    vim.fn.mkdir(target, 'p')
    vim.fn.system({ 'zoxide', 'add', target })
    vim.g.neovide = true -- the booted child is headless; fake the GUI flag
    local applied = require('config.zoxide').start_in_top()
    return {
      applied = applied,
      argc = vim.fn.argc(), -- guard: this child really did start bare
      got = vim.uv.fs_realpath(vim.fn.getcwd()),
      want = vim.uv.fs_realpath(target),
    }
  end)()]])
  eq(result.argc, 0)
  eq(result.applied, true)
  eq(result.got, result.want)
end

T['start_in_top leaves the cwd alone outside Neovide'] = function()
  if child.lua_get([[vim.fn.executable('zoxide')]]) ~= 1 then
    MiniTest.skip('zoxide not on PATH')
  end
  local result = child.lua_get([[(function()
    local data = vim.fn.tempname()
    vim.fn.mkdir(data, 'p')
    vim.env._ZO_DATA_DIR = data
    local target = vim.fn.tempname() .. '/proj' .. vim.fn.rand()
    vim.fn.mkdir(target, 'p')
    vim.fn.system({ 'zoxide', 'add', target })
    local before = vim.fn.getcwd()
    vim.g.neovide = nil -- a terminal Neovim: leave its cwd untouched
    return {
      applied = require('config.zoxide').start_in_top(),
      moved = vim.fn.getcwd() ~= before,
    }
  end)()]])
  eq(result, { applied = false, moved = false })
end

T['start_in_top leaves the cwd alone when a file argument was given'] = function()
  child.restart({ '-u', 'init.lua', 'README.md' }) -- argc() == 1
  local result = child.lua_get([[(function()
    vim.g.neovide = true
    local before = vim.fn.getcwd()
    return {
      argc = vim.fn.argc(),
      applied = require('config.zoxide').start_in_top(),
      moved = vim.fn.getcwd() ~= before,
    }
  end)()]])
  eq(result, { argc = 1, applied = false, moved = false })
end

return T
