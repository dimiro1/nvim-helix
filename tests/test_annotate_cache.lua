-- Check that cached notes survive restarts and expire when inputs change.
local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.lua([[
        _G.cache_root = vim.fn.tempname()
        vim.fn.stdpath = (function(orig)
          return function(what)
            if what == 'cache' then
              return _G.cache_root
            end
            return orig(what)
          end
        end)(vim.fn.stdpath)
        _G.C = require('config.annotate.cache')
        assert(C == require('config.annotate_cache'))
        local b = vim.api.nvim_create_buf(false, true)
        vim.api.nvim_buf_set_name(b, cache_root .. '/source.lua')
        _G.key_for = function(model, content, backend)
          vim.api.nvim_buf_set_lines(b, 0, -1, false, { content })
          return C.key(b, backend or 'claude', model)
        end
      ]])
    end,
    post_once = child.stop,
  },
})

local ENTRY = [[{
  version = 1,
  file_done = true,
  notes = {
    { line = 3, symbol = 'foo', summary = 'does foo', detail = 'long foo', scope = 'file', end_line = 9 },
    { line = 12, symbol = 'bar', summary = 'does bar', detail = 'long bar', scope = 'deep', stale = true },
  },
}]]

T['PROMPT_VERSION is 3'] = function()
  eq(child.lua_get('C.PROMPT_VERSION'), 3)
end

T['dir lives under the cache directory'] = function()
  eq(child.lua_get('C.dir()'), child.lua_get('_G.cache_root') .. '/annotate')
end

T['content joins buffer lines with newlines'] = function()
  child.lua([[
    local b = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(b, 0, -1, false, { 'a', 'b', 'c' })
    _G.buf = b
  ]])
  eq(child.lua_get('C.content(_G.buf)'), 'a\nb\nc')
end

T['key is 64 hex characters'] = function()
  local key = child.lua_get([[key_for('sonnet', 'a')]])
  eq(key:match('^%x+$') ~= nil and #key == 64, true)
end

T['key differs by backend, model and content'] = function()
  local k = child.lua_get([[{ key_for('sonnet', 'a'), key_for('haiku', 'a'), key_for('sonnet', 'b'), key_for('sonnet', 'a', 'codex') }]])
  eq(#vim.fn.uniq(vim.fn.sort(k)), 4)
end

T['key differs for the same canonical source in two worktrees'] = function()
  local k = child.lua_get([[(function()
    local base = vim.fn.tempname()
    vim.fn.mkdir(base .. '/left/.git', 'p')
    vim.fn.mkdir(base .. '/right/.git', 'p')
    vim.fn.writefile({ 'return 1' }, base .. '/source.lua')
    local out = {}
    for _, worktree in ipairs({ 'left', 'right' }) do
      local name = base .. '/' .. worktree .. '/source.lua'
      assert(vim.uv.fs_symlink(base .. '/source.lua', name))
      local b = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_name(b, name)
      vim.api.nvim_buf_set_lines(b, 0, -1, false, { 'return 1' })
      assert(vim.uv.fs_realpath(name) == vim.uv.fs_realpath(base .. '/source.lua'))
      out[worktree] = C.key(b, 'claude', 'sonnet')
      vim.api.nvim_buf_delete(b, { force = true })
    end
    return out
  end)()]])
  eq(k.left ~= k.right, true)
end

T['key uses canonical paths even before a new file exists'] = function()
  eq(child.lua_get([[(function()
    local parent = vim.uv.fs_realpath(vim.fs.dirname(cache_root))
    local root = vim.fs.joinpath(parent, vim.fs.basename(cache_root))
    local file = root .. '/source.lua'
    local expected = vim.fn.sha256(table.concat({ C.PROMPT_VERSION, 'claude', 'm', root, file, 'c' }, '\0'))
    local before = key_for('m', 'c')
    vim.fn.mkdir(root, 'p')
    vim.fn.writefile({ 'c' }, file)
    return { before == expected, key_for('m', 'c') == before }
  end)()]]), { true, true })
end

T['write then read round-trips an entry'] = function()
  child.lua(('_G.entry = %s; C.write(key_for("m", "x"), _G.entry)'):format(ENTRY))
  eq(child.lua_get([[vim.deep_equal(C.read(key_for('m', 'x')), _G.entry)]]), true)
end

T['read of an unwritten key is nil'] = function()
  eq(child.lua_get([[C.read(key_for('m', 'never')) == nil]]), true)
end

T['reads an existing version 1 entry without rewriting it'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    local path = C.dir() .. '/' .. key .. '.json'
    vim.fn.mkdir(C.dir(), 'p')
    local data = '{"version":1,"file_done":false,"notes":[{"line":3,"symbol":"x","summary":"a","detail":"b"}]}'
    vim.fn.writefile({ data }, path)
    local entry = C.read(key)
    assert(entry.file_done == false and entry.notes[1].symbol == 'x')
    assert(vim.fn.readfile(path)[1] == data)
  ]])
end

T['read of corrupt JSON is nil'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ '{' }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['read of a wrong version is nil'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ vim.json.encode({ version = 2 }) }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['read of an entry whose notes are not a list is nil'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ vim.json.encode({ version = 1, file_done = true, notes = 'x' }) }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['delete removes the entry and is idempotent'] = function()
  child.lua(('C.write(key_for("m", "x"), %s)'):format(ENTRY))
  child.lua([[C.delete(key_for('m', 'x'))]])
  eq(child.lua_get([[C.read(key_for('m', 'x')) == nil]]), true)
  eq(child.lua_get([[pcall(C.delete, key_for('m', 'x'))]]), true)
end

T['notes must be an array, even when empty'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    local path = C.dir() .. '/' .. key .. '.json'
    for _, notes in ipairs({ '{}', '{"line":1}', 'null' }) do
      vim.fn.writefile({ '{"version":1,"file_done":true,"notes":' .. notes .. '}' }, path)
      assert(C.read(key) == nil)
    end
    vim.fn.writefile({ '{"version":1,"file_done":true,"notes":[]}' }, path)
    assert(#C.read(key).notes == 0)
  ]])
end

T['failed replacement leaves the previous entry intact and cleans up the temporary file'] = function()
  child.lua([[
    local key = key_for('m', 'x')
    local original = { version = 1, file_done = true, notes = {} }
    assert(C.write(key, original))
    local rename = vim.uv.fs_rename
    vim.uv.fs_rename = function() return nil, 'simulated failure' end
    local saved = C.write(key, { version = 1, file_done = false, notes = {} })
    vim.uv.fs_rename = rename
    assert(saved == false and vim.deep_equal(C.read(key), original))
    assert(#vim.fn.readdir(C.dir()) == 1)
  ]])
end

T['an unavailable cache directory returns failure without raising'] = function()
  child.lua([[
    vim.fn.writefile({ 'not a directory' }, cache_root)
    assert(C.write(key_for('m', 'x'), { version = 1, file_done = true, notes = {} }) == false)
  ]])
end

T['write leaves no tmp file behind'] = function()
  child.lua(('C.write(key_for("m", "x"), %s)'):format(ENTRY))
  eq(child.lua_get([[#vim.fn.glob(C.dir() .. '/*', false, true)]]), 1)
  eq(child.lua_get([[#vim.fn.glob(C.dir() .. '/*.json', false, true)]]), 1)
end

return T
