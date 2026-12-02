local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.cmd('colorscheme redshift')
    end,
    post_once = child.stop,
  },
})

local function hex(color)
  return tonumber(color:sub(2), 16)
end

local function palette()
  return child.lua_get([[require('config.redshift').palette]])
end

local function hl(name)
  return child.lua_get(([[vim.api.nvim_get_hl(0, { name = '%s', link = false })]]):format(name))
end

-- WCAG 2 relative luminance and CIE76 color difference, computed here
-- independently of the theme.
local function linear(color)
  local out = {}
  for i = 1, 3 do
    local v = tonumber(color:sub(2 * i, 2 * i + 1), 16) / 255
    out[i] = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  return out
end

local function ratio(a, b)
  local function luminance(color)
    local c = linear(color)
    return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
  end
  local x, y = luminance(a), luminance(b)
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

local function delta_e(a, b)
  local function lab(color)
    local c = linear(color)
    local xyz = {
      (0.4124 * c[1] + 0.3576 * c[2] + 0.1805 * c[3]) / 0.95047,
      0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3],
      (0.0193 * c[1] + 0.1192 * c[2] + 0.9505 * c[3]) / 1.08883,
    }
    for i, t in ipairs(xyz) do
      xyz[i] = t > 0.008856 and t ^ (1 / 3) or 7.787 * t + 16 / 116
    end
    return { 116 * xyz[2] - 16, 500 * (xyz[1] - xyz[2]), 200 * (xyz[2] - xyz[3]) }
  end
  local x, y = lab(a), lab(b)
  return math.sqrt((x[1] - y[1]) ^ 2 + (x[2] - y[2]) ^ 2 + (x[3] - y[3]) ^ 2)
end

local surfaces = { 'canvas', 'cursorline', 'panel', 'selection', 'added', 'changed', 'removed',
  'added_text', 'changed_text', 'removed_text' }
local text = { 'strong', 'text', 'comment', 'keyword', 'data', 'error', 'warning', 'info' }
local ansi = { 'term_red', 'term_green', 'term_yellow', 'term_blue', 'term_magenta', 'term_cyan' }

T['is a dark colorscheme that paints its canvas and a flat gutter'] = function()
  local p = palette()
  local normal = hl('Normal')
  eq({ child.lua_get('vim.g.colors_name'), child.o.background, child.o.termguicolors },
    { 'redshift', 'dark', true })
  eq({ normal.fg, normal.bg }, { hex(p.text), hex(p.canvas) })
  eq({ hl('SignColumn').bg, hl('LineNr').bg, hl('CursorLineNr').bg }, { nil, nil, nil })
  eq(#child.api.nvim_get_runtime_file('colors/redshift.lua', false), 1)
end

T['keeps the source palette where it is used directly'] = function()
  local p = palette()
  -- space indigo, lavender grey, platinum, classic crimson
  eq({ p.panel, p.comment, p.strong, p.fill }, { '#2b2d42', '#8d99ae', '#edf2f4', '#d80032' })
end

T['every text color passes WCAG AA on every surface'] = function()
  local p, low = palette(), {}
  for _, fg in ipairs(text) do
    for _, bg in ipairs(surfaces) do
      local r = ratio(p[fg], p[bg])
      if r < 4.5 then table.insert(low, ('%s on %s %.2f'):format(fg, bg, r)) end
    end
  end
  eq(low, {})
  eq(ratio(p.fill_ink, p.fill) >= 4.5, true)
end

T['terminal hues pass AA on the canvas and stay apart from each other'] = function()
  local p, problems = palette(), {}
  for i, a in ipairs(ansi) do
    if ratio(p[a], p.canvas) < 4.5 then table.insert(problems, a .. ' contrast') end
    for j = i + 1, #ansi do
      local d = delta_e(p[a], p[ansi[j]])
      if d < 25 then table.insert(problems, ('%s~%s %.0f'):format(a, ansi[j], d)) end
    end
  end
  eq(problems, {})
  local colors = child.lua_get([[(function()
    local out = {}
    for i = 0, 15 do out[#out + 1] = vim.g['terminal_color_' .. i] end
    return out
  end)()]])
  local hues = { p.term_red, p.term_green, p.term_yellow, p.term_blue, p.term_magenta, p.term_cyan }
  eq(colors, vim.list_extend(vim.list_extend(vim.list_extend({ p.panel }, hues), { p.text, p.comment }),
    vim.list_extend(vim.deepcopy(hues), { p.strong })))
  -- dim text (bright black) and both whites are read as text
  for _, i in ipairs({ 8, 7, 15 }) do
    eq(ratio(colors[i + 1], p.canvas) >= 4.5, true, 'ANSI ' .. i)
  end
end

T['the committed Ghostty theme matches the palette'] = function()
  eq(child.lua_get([[table.concat(require('config.redshift').ghostty(require('config.redshift').palette), '\n')]]),
    table.concat(vim.fn.readfile('extras/ghostty/redshift'), '\n'))
end

T['changed-word tints are never brighter than the panel'] = function()
  local p = palette()
  for _, tint in ipairs({ 'added_text', 'changed_text', 'removed_text' }) do
    eq(ratio(p[tint], p.canvas) <= ratio(p.panel, p.canvas), true, tint)
    eq(p[tint] ~= p[tint:gsub('_text$', '')], true, tint)
  end
end

T['the builder reads only palette entries the palette defines'] = function()
  eq(child.lua_get([[(function()
    local redshift = require('config.redshift')
    local problems = {}
    local strict = setmetatable({}, {
      __index = function(_, key)
        local value = redshift.palette[key]
        if value == nil then
          table.insert(problems, 'missing ' .. key)
        elseif not value:match('^#%x%x%x%x%x%x$') then
          table.insert(problems, 'bad ' .. key .. ' ' .. value)
        end
        return value
      end,
    })
    redshift.highlights(strict)
    redshift.terminal(strict)
    return problems
  end)()]]), {})
end

T['roles land on the matching groups'] = function()
  local p = palette()
  local function fg(name) return hl(name).fg end
  eq({
    comment = fg('Comment'), keyword = fg('Keyword'), operator = fg('Operator'), tag = fg('@tag'),
    string = fg('String'), number = fg('Number'), boolean = fg('Boolean'), escape = fg('@string.escape'),
    definition = fg('Function'), call = fg('@function.call'), type = fg('Type'),
    variable = fg('@variable'), punctuation = fg('@punctuation.bracket'), list = fg('@markup.list'),
  }, {
    comment = hex(p.comment), keyword = hex(p.keyword), operator = hex(p.keyword), tag = hex(p.keyword),
    string = hex(p.data), number = hex(p.data), boolean = hex(p.data), escape = hex(p.keyword),
    definition = hex(p.strong), call = hex(p.text), type = hex(p.strong),
    variable = hex(p.text), punctuation = hex(p.dim), list = hex(p.keyword),
  })
  eq({
    float = { hl('NormalFloat').fg, hl('NormalFloat').bg },
    bar = { hl('StatusLine').fg, hl('StatusLine').bg },
    visual = hl('Visual').bg,
    search = { hl('Search').fg, hl('Search').bg },
    current = { hl('CurSearch').fg, hl('CurSearch').bg },
    cursor = { hl('Cursor').fg, hl('Cursor').bg },
    cursorline = hl('CursorLine').bg,
    number = hl('LineNr').fg,
    current_number = hl('CursorLineNr').fg,
    menu_selected = { hl('PmenuSel').fg, hl('PmenuSel').bg },
    menu_match = hl('PmenuMatch').fg,
    label = { hl('FlashLabel').fg, hl('FlashLabel').bg },
    guide = hl('MiniIndentscopeSymbol').fg,
    hint = { hl('LspInlayHint').fg, hl('LspInlayHint').underdotted },
  }, {
    float = { hex(p.text), hex(p.panel) },
    bar = { hex(p.text), hex(p.panel) },
    visual = hex(p.selection),
    search = { hex(p.strong), hex(p.selection) },
    current = { hex(p.fill_ink), hex(p.fill) },
    cursor = { hex(p.fill_ink), hex(p.fill) },
    cursorline = hex(p.cursorline),
    number = hex(p.faint),
    current_number = hex(p.strong),
    menu_selected = { hex(p.strong), hex(p.selection) },
    menu_match = hex(p.keyword),
    label = { hex(p.fill_ink), hex(p.fill) },
    guide = hex(p.guide),
    hint = { hex(p.faint), true },
  })
end

T['diagnostics and diffs use red, amber, and teal'] = function()
  local p = palette()
  local error, under = hl('DiagnosticError'), hl('DiagnosticUnderlineWarn')
  eq({ error.fg, error.bold }, { hex(p.error), true })
  eq({ under.fg, under.bold }, { hex(p.warning), true })
  eq(hl('DiagnosticHint').fg, hex(p.info))
  eq({
    hl('MiniDiffSignAdd').fg, hl('MiniDiffSignChange').fg, hl('MiniDiffSignDelete').fg,
  }, { hex(p.data), hex(p.warning), hex(p.error) })
  eq({ hl('DiffAdd').bg, hl('DiffChange').bg, hl('DiffText').bg, hl('DiffTextAdd').bg, hl('DiffDelete').bg },
    { hex(p.added), hex(p.changed), hex(p.changed_text), hex(p.added_text), hex(p.removed) })
  eq({ hl('diffRemoved').fg, hl('diffRemoved').bg }, { hex(p.error), hex(p.removed) })
end

T['real Lua captures separate definitions, calls, keywords, and data'] = function()
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {
      'local function greet(person)',
      '  return "hi\\n" .. person.name .. 42',
      'end',
      'greet({ name = "Ada" })',
      'print("done")',
      '-- a comment',
    })
    vim.bo.filetype = 'lua'
    vim.treesitter.start()
    vim.treesitter.get_parser():parse()
  ]])
  local p = palette()
  local samples = {
    { 0, 0, 'keyword', p.keyword },
    { 0, 15, 'function', p.strong },
    { 0, 21, 'variable.parameter', p.text },
    { 1, 10, 'string', p.data },
    { 1, 13, 'string.escape', p.keyword },
    { 1, 27, 'variable.member', p.text },
    { 1, 35, 'number', p.data },
    { 3, 0, 'function.call', p.text },
    { 3, 6, 'constructor', p.dim },
    { 4, 0, 'function.builtin', p.text },
    { 5, 3, 'comment', p.comment },
  }
  for _, sample in ipairs(samples) do
    local captures = child.lua_get(([[vim.treesitter.get_captures_at_pos(0, %d, %d)]]):format(
      sample[1], sample[2]
    ))
    local found = false
    for _, capture in ipairs(captures) do
      if capture.capture == sample[3] then found = true end
    end
    eq(found, true, sample[3] .. ' capture missing')
    eq(child.lua_get(([[vim.api.nvim_get_hl(0, { name = '@%s.lua', link = false }).fg]]):format(
      sample[3]
    )), hex(sample[4]), sample[3])
  end
end

T['semantic tokens keep definitions distinct from calls'] = function()
  local p = palette()
  eq(child.lua_get([[vim.tbl_map(function(name)
    return vim.api.nvim_get_hl(0, { name = name, link = false }).fg
  end, {
    '@lsp.type.function',
    '@lsp.type.method',
    '@lsp.typemod.function.declaration',
    '@lsp.typemod.method.definition',
    '@lsp.type.enumMember',
  })]]), { hex(p.text), hex(p.text), hex(p.strong), hex(p.strong), hex(p.data) })
end

T['statusline accents pass WCAG AA on the bar'] = function()
  local low = {}
  for _, group in ipairs({ 'StatuslineDiffAdd', 'StatuslineDiffChange', 'StatuslineDiffDelete',
    'StatuslineError', 'StatuslineWarn', 'StatuslineModified' }) do
    local h = hl(group)
    local r = ratio(('#%06x'):format(h.fg), ('#%06x'):format(h.bg))
    if r < 4.5 then table.insert(low, ('%s %.2f'):format(group, r)) end
  end
  eq(low, {})
end

T['integrations repaint from the palette'] = function()
  local p = palette()
  eq({
    terminal_background = child.lua_get([[require('config.termbg').background()]]),
    picker = hl('FzfLuaFzfNormal').bg,
    tree = hl('NvimTreeNormal').bg,
    normal_badge = hl('StatuslineModeNormal').bg,
    insert_badge = hl('StatuslineModeInsert').bg,
  }, {
    terminal_background = hex(p.canvas),
    picker = hex(p.panel),
    tree = hex(p.canvas),
    normal_badge = hex(p.strong),
    insert_badge = hex(p.keyword),
  })
end

T['switching away and back keeps the requested scheme'] = function()
  for _, step in ipairs({
    { 'modus-operandi', 'light', 0xffffff },
    { 'redshift', 'dark', 0x1e202e },
    { 'modus-vivendi', 'dark', 0x000000 },
    { 'redshift', 'dark', 0x1e202e },
  }) do
    child.cmd('colorscheme ' .. step[1])
    eq(child.lua_get([[{
      vim.g.colors_name,
      vim.o.background,
      vim.api.nvim_get_hl(0, { name = 'Normal' }).bg,
    }]]), step, step[1])
  end
end

T['loads on its own without plugin setup'] = function()
  child.restart({ '-u', 'NONE' })
  child.lua([[
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.o.background = 'light'
    vim.cmd.colorscheme('redshift')
  ]])
  eq(child.lua_get([[{ vim.g.colors_name, vim.o.background }]]), { 'redshift', 'dark' })
  eq(child.lua_get([[vim.api.nvim_get_hl(0, { name = 'Normal' }).bg]]), 0x1e202e)
end

return T
