-- Compare Anysphere's palette with the colors Neovim actually displays.
local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.cmd('colorscheme anysphere')
    end,
    post_once = child.stop,
  },
})

T['editor surfaces match the Emacs palette in a real boot'] = function()
  local result = child.lua_get([[(function()
    local function hl(name)
      return vim.api.nvim_get_hl(0, { name = name, link = false })
    end
    return {
      rgb = vim.o.termguicolors,
      normal = hl('Normal'),
      comment = { fg = hl('Comment').fg, italic = hl('Comment').italic },
      selection = hl('Visual').bg,
      current_search = hl('CurSearch').bg,
      popup = hl('Pmenu').bg,
      line = hl('CursorLine').bg,
      bar = hl('StatusLine').bg,
      bar_inactive = hl('StatusLineNC').bg,
    }
  end)()]])
  eq(result, {
    rgb = true,
    normal = { fg = 0xd6d6dd, bg = 0x181818 },
    comment = { fg = 0x6d6d6d, italic = true },
    selection = 0x163761,
    current_search = 0x163764,
    popup = 0x1d1d1d,
    line = 0x181818,
    -- a faint band off the editor background marks stacked split edges
    bar = 0x1d1d1d,
    bar_inactive = 0x1d1d1d,
  })
end

T['real Lua captures distinguish declarations, calls, properties and literals'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {
      'local function greet(person)',
      '  return "hi " .. person.name .. 42',
      'end',
      'greet({ name = "Ada" })',
      'print("done")',
      '-- a comment',
    })
    vim.bo.filetype = 'lua'
    vim.treesitter.start()
    vim.treesitter.get_parser():parse()
  ]])
  local samples = {
    { 0, 0, 'keyword', 0x83d6c5 },
    { 0, 15, 'function', 0xefb080 },
    { 1, 10, 'string', 0xe394dc },
    { 1, 25, 'variable.member', 0xaa9bf5 },
    { 1, 33, 'number', 0xebc88d },
    { 3, 0, 'function.call', 0xebc88d },
    { 4, 0, 'function.builtin', 0x82d2ce },
    { 5, 3, 'comment', 0x6d6d6d },
  }
  for _, sample in ipairs(samples) do
    local captures = child.lua_get(([[vim.treesitter.get_captures(0, { %d, %d })]]):format(
      sample[1], sample[2]
    ))
    local found = false
    for _, capture in ipairs(captures) do
      if capture.capture == sample[3] then found = true end
    end
    eq(found, true, sample[3] .. ' capture missing')
    eq(child.lua_get(([[vim.api.nvim_get_hl(0, { name = '@%s.lua', link = false }).fg]]):format(
      sample[3]
    )), sample[4], sample[3])
  end
end

T['semantic function modifiers retain the declaration and call distinction'] = function()
  for _, kind in ipairs({ 'function', 'method' }) do
    local colors = child.lua_get(([[vim.tbl_map(function(name)
      return vim.api.nvim_get_hl(0, { name = name, link = false }).fg
    end, {
      '@lsp.type.%s',
      '@lsp.typemod.%s.declaration',
      '@lsp.typemod.%s.definition',
      '@lsp.typemod.%s.defaultLibrary',
    })]]):format(kind, kind, kind, kind))
    eq(colors, { 0xebc88d, 0xefb080, 0xefb080, 0x82d2ce })
  end
end

T['switching away and back restores integrations and terminal background'] = function()
  child.lua([[
    vim.cmd.colorscheme('oshen-day')
    vim.cmd.colorscheme('anysphere')
  ]])
  local result = child.lua_get([[(function()
    local function hl(name)
      return vim.api.nvim_get_hl(0, { name = name, link = false })
    end
    return {
      name = vim.g.colors_name,
      background = vim.o.background,
      terminal_background = require('config.termbg').background(),
      ansi_background = vim.g.terminal_color_0,
      picker = hl('FzfLuaFzfNormal').bg,
      directory = hl('Directory').fg,
      mode_badge = hl('StatuslineModeNormal').bg,
      add = hl('MiniDiffOverAdd').bg,
      delete = hl('MiniDiffOverDelete').bg,
      diagnostic = hl('DiagnosticVirtualTextError').fg,
      underline = hl('DiagnosticUnderlineError').sp,
    }
  end)()]])
  eq(result, {
    name = 'anysphere',
    background = 'dark',
    terminal_background = 0x181818,
    ansi_background = '#181818',
    picker = 0x1d1d1d,
    directory = 0x87c3ff,
    mode_badge = 0xefb080,
    add = 0x25302e,
    delete = 0x331f1f,
    diagnostic = 0xf14c4c,
    underline = 0xf14c4c,
  })
end

T['colorscheme loads on its own without plugin setup'] = function()
  child.restart({ '-u', 'NONE' })
  child.lua([[
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.o.background = 'light'
    vim.cmd.colorscheme('anysphere')
  ]])
  eq(child.lua_get([[vim.g.colors_name]]), 'anysphere')
  eq(child.lua_get([[vim.o.background]]), 'dark')
  eq(child.lua_get([[vim.api.nvim_get_hl(0, { name = 'Normal' }).bg]]), 0x181818)
end

T['the original import shares a theme whose builders leave the editor untouched'] = function()
  child.restart({ '-u', 'NONE' })
  child.lua([[
    vim.opt.runtimepath:prepend('.')
    local original = vim.g.colors_name
    local theme = require('config.themes.anysphere')
    assert(require('config.anysphere') == theme)
    assert(theme.name == 'anysphere' and theme.background == 'dark')
    local palette = vim.tbl_extend('force', theme.palette, { teal = '#123456' })
    local groups = theme.highlights(palette)
    assert(groups.Statement.fg == palette.teal and groups.Question.fg == palette.teal)
    groups.Question.fg = '#000000'
    assert(groups.MoreMsg.fg == palette.teal)
    assert(theme.highlights(theme.palette).Question.fg == '#83d6c5')
    assert(theme.terminal(palette)[11] == palette.teal)
    assert(vim.g.colors_name == original)
  ]])
end

T['the terminal palette preserves all sixteen ANSI slots in order'] = function()
  local slots = child.lua_get([[(function()
    local out = {}
    for i = 0, 15 do out[i + 1] = vim.g['terminal_color_' .. i] end
    return out
  end)()]])
  eq(slots, {
    '#181818', '#f14c4c', '#a8cc7c', '#ebc88d', '#87c3ff', '#e394dc', '#82d2ce', '#d6d6dd',
    '#6d6d6d', '#f14c4c', '#83d6c5', '#efb080', '#228df2', '#aaa0fa', '#83d6c5', '#d6d6dd',
  })
end

T['direct apply from a light theme skips reloading the previous scheme'] = function()
  child.lua([[
    vim.cmd.colorscheme('modus-operandi')
    local loads = {}
    vim.api.nvim_create_autocmd('ColorSchemePre', {
      callback = function(ev) table.insert(loads, ev.match) end,
    })
    require('config.anysphere').apply()
    assert(#loads == 0, vim.inspect(loads))
    assert(vim.o.background == 'dark' and vim.g.colors_name == 'anysphere')
  ]])
end

return T
