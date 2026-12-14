-- Check initialization order and startup from outside the config directory.
local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality
local T = MiniTest.new_set({ hooks = { post_case = child.stop } })

T['leaders and options precede plugins, then features load and set up one at a time'] = function()
  child.start({ '-u', 'NONE' })
  local result = child.lua([[
    local loaded, configured, leaders = {}, {}, {}
    table.insert(package.loaders, 1, function(name)
      if not name:match('^config%.') then return end
      return function()
        if name == 'config.options' then
          leaders = { vim.g.mapleader, vim.g.maplocalleader }
          return {}
        end
        assert(#leaders == 2, 'options must run before ' .. name)
        assert(#loaded == #configured, 'loaded ' .. name .. ' before previous setup')
        table.insert(loaded, name)
        return { setup = function() table.insert(configured, name) end }
      end
    end)
    dofile('init.lua')
    return { leaders = leaders, loaded = loaded, configured = configured }
  ]])
  eq(result.leaders, { ' ', ' ' })
  eq(result.loaded[1], 'config.plugins')
  eq(result.configured, result.loaded)
end

T['an absolute -u finds the checkout, plugins, parsers and after files from another directory'] = function()
  local cwd = vim.fn.tempname() .. ' other directory'
  vim.fn.mkdir(cwd, 'p')
  local init = vim.fn.fnamemodify('init.lua', ':p')
  child.start({ '--cmd', 'cd ' .. vim.fn.fnameescape(cwd), '-u', init })
  eq(child.lua_get([[vim.uv.cwd()]]), vim.uv.fs_realpath(cwd))
  eq(child.lua_get([[vim.g.colors_name]]), 'redshift-midnight')
  eq(child.lua_get([[vim.fn.exists(':TermBackgroundToggle')]]), 2)
  eq(child.lua_get([[vim.treesitter.language.add('go')]]), true)
  child.cmd('setfiletype go')
  eq(child.lua_get([[vim.fn.exists(':GoAlternate')]]), 2)
  eq(child.lua_get([[vim.fn.maparg(' t', 'n', false, true).buffer]]), 1)
end

return T
