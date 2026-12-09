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
        _G.C = require('config.annotate_cache')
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

T['PROMPT_VERSION is 2'] = function()
  eq(child.lua_get('C.PROMPT_VERSION'), 2)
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
  local key = child.lua_get([[C.key('sonnet', 'a')]])
  eq(key:match('^%x+$') ~= nil and #key == 64, true)
end

T['key differs by model and by content'] = function()
  local k = child.lua_get([[{ C.key('sonnet', 'a'), C.key('haiku', 'a'), C.key('sonnet', 'b') }]])
  eq(k[1] ~= k[2], true)
  eq(k[1] ~= k[3], true)
end

T['key matches the documented hash of version, model and content'] = function()
  eq(
    child.lua_get([[C.key('m', 'c') == vim.fn.sha256(C.PROMPT_VERSION .. '\0m\0c')]]),
    true
  )
end

T['write then read round-trips an entry'] = function()
  child.lua(('_G.entry = %s; C.write(C.key("m", "x"), _G.entry)'):format(ENTRY))
  eq(child.lua_get([[vim.deep_equal(C.read(C.key('m', 'x')), _G.entry)]]), true)
end

T['read of an unwritten key is nil'] = function()
  eq(child.lua_get([[C.read(C.key('m', 'never')) == nil]]), true)
end

T['read of corrupt JSON is nil'] = function()
  child.lua([[
    local key = C.key('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ '{' }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['read of a wrong version is nil'] = function()
  child.lua([[
    local key = C.key('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ vim.json.encode({ version = 2 }) }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['read of an entry whose notes are not a list is nil'] = function()
  child.lua([[
    local key = C.key('m', 'x')
    vim.fn.mkdir(C.dir(), 'p')
    vim.fn.writefile({ vim.json.encode({ version = 1, file_done = true, notes = 'x' }) }, C.dir() .. '/' .. key .. '.json')
    _G.got = C.read(key)
  ]])
  eq(child.lua_get('_G.got == nil'), true)
end

T['delete removes the entry and is idempotent'] = function()
  child.lua(('C.write(C.key("m", "x"), %s)'):format(ENTRY))
  child.lua([[C.delete(C.key('m', 'x'))]])
  eq(child.lua_get([[C.read(C.key('m', 'x')) == nil]]), true)
  eq(child.lua_get([[pcall(C.delete, C.key('m', 'x'))]]), true)
end

T['write leaves no tmp file behind'] = function()
  child.lua(('C.write(C.key("m", "x"), %s)'):format(ENTRY))
  eq(child.lua_get([[vim.fn.glob(C.dir() .. '/*.tmp') ]]), '')
  eq(child.lua_get([[#vim.fn.glob(C.dir() .. '/*.json', false, true)]]), 1)
end

return T
