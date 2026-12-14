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

T['config.commands is wired'] = function()
  local missing = child.lua_get([[(function()
    local names = { 'extract_help', 'help_text', 'docs', 'normalize', 'list', 'pick' }
    local commands, out = require('config.commands'), {}
    for _, name in ipairs(names) do
      if type(commands[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['the command palette reads its prompt from the shared standard'] = function()
  eq(
    child.lua_get([[(function()
      local last
      vim.ui.select = function(_, o) last = o end
      require('config.commands').pick()
      return last and last.prompt
    end)()]]),
    child.lua_get([[require('config.pickers').PROMPTS.command_palette]])
  )
end

T['the command palette previews help and prefills the chosen command'] = function()
  eq(child.lua([[
    local commands = require('config.commands')
    local chosen, preview, displayed, text
    commands.list = function()
      return { { name = 'TestZulu', definition = 'Zulu body' }, { name = 'TestAlpha', definition = 'Alpha body' } }
    end
    commands.prefill = function(name) chosen = name end
    vim.ui.select = function(items, opts, on_choice)
      displayed = opts.format_item(items[1])
      preview = opts.preview_item(items[1]).buf
      text = vim.api.nvim_buf_get_lines(preview, 0, -1, false)
      assert(opts.preview_item(items[2]).buf == preview)
      assert(vim.bo[preview].filetype == 'help')
      assert(vim.api.nvim_buf_get_lines(preview, 0, 1, false)[1] == 'Zulu body')
      on_choice(items[2])
    end
    commands.pick()
    return { displayed, text, chosen, vim.api.nvim_buf_is_valid(preview) }
  ]]), { 'TestAlpha', { 'Alpha body' }, 'TestZulu', false })
end

T['cancelling the command palette cleans up its preview and preserves the cmdline'] = function()
  eq(child.lua([[
    local commands = require('config.commands')
    local preview
    commands.prefill = function() error('command prefilled on cancel') end
    vim.ui.select = function(items, opts, on_choice)
      preview = opts.preview_item(items[1]).buf
      on_choice(nil)
    end
    commands.pick()
    return vim.api.nvim_buf_is_valid(preview)
  ]]), false)
end

T['the registered picker displays a command preview and accepts the choice'] = function()
  child.o.columns = 120
  child.o.lines = 35
  child.lua([[
    local commands = require('config.commands')
    commands.list = function() return { { name = 'TestPalettePreview', definition = 'Preview integration fixture' } } end
    commands.prefill = function(name) _G.choice = name end
    commands.pick()
  ]])
  eq(child.lua_get([[vim.wait(5000, function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == 'help' and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == 'Preview integration fixture' then
        return true
      end
    end
  end, 20)]]), true)
  child.type_keys('<CR>')
  eq(child.lua_get([[vim.wait(5000, function() return _G.choice == 'TestPalettePreview' end, 20)]]), true)
end

T['extract_help takes the prose after an anchor-only line'] = function()
  local got = child.lua_get([[require('config.commands').extract_help({
    '                    *:restart*',
    ':restart [+cmd] [command]',
    'Restarts Nvim. See also |ZR|.',
    '',
    '',
    'A later paragraph that should not appear.',
  }, ':restart')]])
  eq(got, { ':restart [+cmd] [command]', 'Restarts Nvim. See also |ZR|.' })
end

T['extract_help skips stacked tag/error lines before the prose'] = function()
  local got = child.lua_get([[require('config.commands').extract_help({
    '                    *:w* *:write*',
    '                    *E502* *E503*',
    ':w[rite] [++opt]  Write the whole buffer.',
    '',
  }, ':write')]])
  eq(got, { ':w[rite] [++opt]  Write the whole buffer.' })
end

T['extract_help keeps content sharing the anchor line, strips the tags'] = function()
  local got = child.lua_get([[require('config.commands').extract_help({
    ':[N]sp[lit] [++opt]\t\t\t*:sp* *:split*',
    'Split current window in two.',
    '',
  }, ':split')]])
  eq(got, { ':[N]sp[lit] [++opt]', 'Split current window in two.' })
end

T['extract_help returns nil when the tag is absent'] = function()
  eq(child.lua_get([[require('config.commands').extract_help({ 'nothing here' }, ':nope') == nil]]), true)
end

T['extract_help stops at a section rule'] = function()
  local got = child.lua_get([[require('config.commands').extract_help({
    '                    *:restart*',
    ':restart',
    'Restarts Nvim.',
    '',
    '------------------------------------------------------------------------------',
    'A new section heading',
  }, ':restart')]])
  eq(got, { ':restart', 'Restarts Nvim.' })
end

T['extract_help preserves a paragraph break and caps long entries at 25 lines'] = function()
  child.lua([[
    local lines = { '*:Demo*', 'First paragraph', '' }
    for n = 1, 50 do lines[#lines + 1] = 'Line ' .. n end
    local result = require('config.commands').extract_help(lines, ':Demo')
    assert(#result == 25 and result[2] == '' and result[25] == 'Line 23')
  ]])
end

T['docs resolves a real built-in command via :help'] = function()
  local found = child.lua_get([[(function()
    local lines = require('config.commands').docs('split', nil)
    return #lines > 0 and table.concat(lines, '\n'):lower():find('split') ~= nil
  end)()]])
  eq(found, true)
end

T['both guides open in help and their links reach the documented sections'] = function()
  child.lua([[
    for _, guide in ipairs({ 'config-guide', 'config-fennel' }) do
      vim.cmd.help(guide)
      assert(vim.bo.filetype == 'help' and vim.fn.expand('%:t') == guide .. '.txt')
      local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
      for link in text:gmatch('|([^|%s]+)|') do
        vim.cmd.help(link)
        assert(vim.api.nvim_get_current_line():find('*' .. link .. '*', 1, true), link)
      end
    end
  ]])
end

T['the palette previews only the selected review entry'] = function()
  child.lua([[
    local docs = require('config.commands').docs
    local done = table.concat(docs('ReviewDone'), '\n')
    assert(done:find('will be lost', 1, true) and done:find('Space W', 1, true))
    assert(not done:find('ReviewStack', 1, true))
    assert(table.concat(docs('ReviewApprove'), '\n'):find('sends an approval', 1, true))
  ]])
end

T['docs falls back to the definition, then to empty'] = function()
  local got = child.lua_get([[(function()
    local c = require('config.commands')
    return {
      def = c.docs('NoHelpTagCmdXyz', 'my definition'),
      blank = c.docs('NoHelpTagCmdXyz', nil),
    }
  end)()]])
  eq(got.def, { 'my definition' })
  eq(got.blank, {})
end

T['prefill puts the command on the cmdline without running it'] = function()
  child.lua([[require('config.commands').prefill('echo')]])
  eq(child.fn.mode(), 'c')
  eq(child.fn.getcmdline(), 'echo')
end

T['normalize keeps a defined command over a bare built-in of the same name'] = function()
  local got = child.lua_get([[(function()
    local recs = require('config.commands').normalize(
      { { Z = { definition = 'jump to dir' } } },
      { 'Z', 'edit' }
    )
    local out = {}
    for _, r in ipairs(recs) do out[#out + 1] = { r.cmd_name, r.definition or false } end
    return out
  end)()]])
  eq(got, { { 'Z', 'jump to dir' }, { 'edit', false } })
end

T['the command palette previews the Fennel command docstring'] = function()
  eq(child.lua([[
    local commands = require('config.commands')
    for _, item in ipairs(commands.list()) do
      if item.name == 'KillPort' then return commands.docs(item.name, item.definition) end
    end
  ]]), { 'Kill the process listening on a TCP port' })
end

T['list picks up registered user commands'] = function()
  local found = child.lua_get([[(function()
    vim.api.nvim_create_user_command('CommandsProbe', function() end, {})
    for _, r in ipairs(require('config.commands').list()) do
      if r.cmd_name == 'CommandsProbe' then return true end
    end
    return false
  end)()]])
  eq(found, true)
end

return T
