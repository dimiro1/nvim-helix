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

T['leader is space'] = function()
  eq(child.lua_get([[vim.g.mapleader]]), ' ')
end

T['neovide pads the grid on every side'] = function()
  eq(
    child.lua_get([[{
      vim.g.neovide_padding_top,
      vim.g.neovide_padding_bottom,
      vim.g.neovide_padding_left,
      vim.g.neovide_padding_right,
    }]]),
    { 15, 15, 15, 15 }
  )
end

T['line numbers are relative with absolute cursor line'] = function()
  eq(child.lua_get([[vim.o.number]]), true)
  eq(child.lua_get([[vim.o.relativenumber]]), true)
end

T['soft wrap is on'] = function()
  eq(child.lua_get([[vim.o.wrap]]), true)
  eq(child.lua_get([[vim.o.linebreak]]), true)
  eq(child.lua_get([[vim.o.breakindent]]), true)
end

T['floats get single borders'] = function()
  eq(child.lua_get([[vim.o.winborder]]), 'single')
end

T['tabs are four columns wide'] = function()
  eq(child.lua_get([[vim.o.tabstop]]), 4)
  eq(child.lua_get([[vim.o.shiftwidth]]), 4)
  -- expandtab is left to ftplugins so Go keeps real tabs
  eq(child.lua_get([[vim.o.expandtab]]), false)
end

T['native as-you-type completion is on'] = function()
  eq(child.lua_get([[vim.o.autocomplete]]), true)
  eq(child.lua_get([[vim.o.complete]]), 'o^10,.^5,w^5,b^5')
end

T['completion uses a fuzzy menu without preselection'] = function()
  local completeopt = child.lua_get([[vim.o.completeopt]])
  for _, flag in ipairs({ 'menuone', 'noselect', 'fuzzy', 'popup' }) do
    eq(completeopt:find(flag, 1, true) ~= nil, true)
  end
end

T['cmdline completes as you type (cmdline autocompletion)'] = function()
  eq(child.lua_get([[vim.o.wildmode]]), 'noselect:lastused,full')
  eq(child.lua_get([[vim.o.wildoptions]]):find('fuzzy', 1, true) ~= nil, true)
  local autocmds = child.lua_get(
    [[#vim.api.nvim_get_autocmds({ group = 'config.cmdlinecomplete', event = 'CmdlineChanged' })]]
  )
  eq(autocmds > 0, true)
end

T['typing a command pops the completion menu unselected'] = function()
  child.type_keys(':', 'ech')
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  -- noselect: the typed text is untouched until the user picks a match
  eq(child.lua_get([[vim.fn.getcmdline()]]), 'ech')
  child.type_keys('<Esc>')
end

T['reloading options preserves one completion hook per prompt and unique flags'] = function()
  child.lua([[
    dofile('lua/config/options.lua')
    local hooks = vim.api.nvim_get_autocmds({ group = 'config.cmdlinecomplete', event = 'CmdlineChanged' })
    local prompts = {}
    for _, hook in ipairs(hooks) do prompts[hook.pattern] = true end
    assert(#hooks == 3 and prompts[':'] and prompts['/'] and prompts['\\?'])
    for _, flag in ipairs({ 'c', 'S' }) do
      local _, count = vim.o.shortmess:gsub(flag, '')
      assert(count == 1)
    end
  ]])
end

T['typing a search pattern pops buffer-word completion'] = function()
  child.lua([[vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'alpha', 'alpine' })]])
  child.type_keys('/', 'alp')
  eq(child.lua_get([[vim.fn.wildmenumode()]]), 1)
  child.type_keys('<Esc>')
end

T['experimental ui2 message layer activates with a UI'] = function()
  -- ui2's enable() no-ops headless (as test children boot), so attach a
  -- UI over RPC and rerun the config's enable step; activation is
  -- observable through the autocmds the upstream module installs.
  eq(child.lua_get([[#vim.api.nvim_get_autocmds({ group = 'nvim.ui2' })]]), 0)
  child.api.nvim_ui_attach(80, 24, {})
  child.lua([[require('config.options').enable_ui2()]])
  eq(child.lua_get([[#vim.api.nvim_get_autocmds({ group = 'nvim.ui2' }) > 0]]), true)
end

T['search is smart-case'] = function()
  eq(child.lua_get([[vim.o.ignorecase]]), true)
  eq(child.lua_get([[vim.o.smartcase]]), true)
end

T['splits open right and below'] = function()
  eq(child.lua_get([[vim.o.splitright]]), true)
  eq(child.lua_get([[vim.o.splitbelow]]), true)
end

T['the built-in mode message is off (the statusline badge replaces it)'] = function()
  eq(child.lua_get([[vim.o.showmode]]), false)
end

T['the tab bar never shows, even with several buffers and tab pages'] = function()
  eq(child.lua_get([[vim.o.showtabline]]), 0)
  child.cmd('edit a.txt | edit b.txt | tabnew')
  eq(child.lua_get([[vim.o.showtabline]]), 0)
  eq(child.lua_get([[#vim.api.nvim_list_tabpages()]]), 2)
end

T['the built-in search count is off (the statusline renders it)'] = function()
  eq(child.lua_get([[vim.o.shortmess]]):find('S', 1, true) ~= nil, true)
end

T['diagnostics: eol text off the cursor line, expanded on it'] = function()
  eq(child.lua_get([[vim.diagnostic.config().severity_sort]]), true)
  eq(child.lua_get([[vim.diagnostic.config().signs]]), true)
  eq(child.lua_get([[vim.diagnostic.config().virtual_text.current_line]]), false)
  eq(child.lua_get([[vim.diagnostic.config().virtual_lines.current_line]]), true)
end

T['gutter is always visible'] = function()
  eq(child.lua_get([[vim.o.signcolumn]]), 'yes')
end

T['cursorhold is snappy for document highlight'] = function()
  eq(child.lua_get([[vim.o.updatetime]]), 250)
end

return T
