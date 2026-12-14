-- Check Redshift highlights, readability and exported theme colors.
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

local function variants()
  return child.lua_get([[vim.tbl_map(function(v) return v.palette end, require('config.redshift').variants)]])
end

local function hl(name)
  return child.lua_get(([[vim.api.nvim_get_hl(0, { name = '%s', link = false })]]):format(name))
end

local contrast = dofile('tests/helpers/contrast.lua')
local linear, ratio = contrast.linear, contrast.ratio

-- CIE76 color difference.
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
local text = { 'strong', 'text', 'comment', 'keyword', 'data', 'error', 'warning', 'info', 'note' }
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

T['every text color passes WCAG AA on every surface of every variant'] = function()
  local low = {}
  for variant, p in pairs(variants()) do
    for _, fg in ipairs(text) do
      for _, bg in ipairs(surfaces) do
        local r = ratio(p[fg], p[bg])
        if r < 4.5 then table.insert(low, ('%s: %s on %s %.2f'):format(variant, fg, bg, r)) end
      end
    end
    eq(ratio(p.fill_ink, p.fill) >= 4.5, true, variant)
  end
  eq(low, {})
end

T['terminal hues pass AA on the canvas and stay apart from each other'] = function()
  local p, problems = palette(), {}
  for variant, v in pairs(variants()) do
    for i, a in ipairs(ansi) do
      if ratio(v[a], v.canvas) < 4.5 then table.insert(problems, variant .. ' ' .. a .. ' contrast') end
      for j = i + 1, #ansi do
        local d = delta_e(v[a], v[ansi[j]])
        if d < 25 then table.insert(problems, ('%s %s~%s %.0f'):format(variant, a, ansi[j], d)) end
      end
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

T['the original API shares the native palettes, builders and default variant'] = function()
  child.cmd('colorscheme redshift-midnight')
  local result = child.lua([[
    local r = require('config.redshift')
    local theme = require('config.themes.redshift')
    local same = r.highlights == require('config.redshift_highlights')
      and r.highlights == theme.highlights and r.terminal == theme.terminal
      and r.palette == theme.palettes.redshift and r.midnight == theme.palettes['redshift-midnight']
    for _, name in ipairs(theme.themes) do
      same = same and r.variants[name].palette == theme.palettes[name]
    end
    r.apply()
    return { same, theme.themes, vim.g.colors_name, vim.g.terminal_color_0 }
  ]])
  eq(result, { true, { 'redshift', 'redshift-midnight' }, 'redshift', palette().panel })
end

T['custom export names and palettes leave the active theme unchanged'] = function()
  local result = child.lua([[
    local r = require('config.redshift')
    local p = vim.tbl_extend('force', r.midnight, { canvas = '#112233' })
    local ghostty = r.ghostty(p, 'Preview')
    local zed = vim.json.decode(table.concat(r.zed(p, 'Preview'), '\n'))
    local sublime = vim.json.decode(table.concat(r.sublime(p), '\n'))
    return { ghostty[1]:match('^# ([^:]+):'), ghostty[2], zed.name, zed.themes[1].name,
      zed.themes[1].style['editor.background'], sublime.variables.canvas,
      vim.g.colors_name, vim.api.nvim_get_hl(0, { name = 'Normal' }).bg }
  ]])
  eq(result, { 'Preview', 'background = #112233', 'Preview', 'Preview', '#112233', '#112233',
    'redshift', 0x1e202e })
end

T['the Ghostty Midnight theme is named and drawn on the midnight canvas'] = function()
  local m = variants()['redshift-midnight']
  local lines = vim.fn.readfile('extras/ghostty/redshift-midnight')
  eq({ lines[1]:match('^# ([^:]+):'), lines[2], lines[3], lines[8] },
    { 'Redshift Midnight', 'background = ' .. m.canvas, 'foreground = ' .. m.text, 'palette = 0=' .. m.panel })
end

T['every committed export matches the palette'] = function()
  local exports = child.lua_get([[(function()
    local redshift = require('config.redshift')
    local out = {}
    for path, render in pairs(redshift.extras) do
      out[path] = table.concat(render(), '\n')
    end
    return out
  end)()]])
  local paths = vim.tbl_keys(exports)
  table.sort(paths)
  eq(paths, {
    'extras/ghostty/redshift',
    'extras/ghostty/redshift-midnight',
    'extras/sublime/Redshift.sublime-color-scheme',
    'extras/zed/redshift-midnight.json',
    'extras/zed/redshift.json',
  })
  for path, rendered in pairs(exports) do
    eq(rendered, table.concat(vim.fn.readfile(path), '\n'), path)
  end
end

T['make install-extras copies every export where its program looks'] = function()
  local root = vim.fn.tempname()
  local dirs = {
    GHOSTTY_THEMES = root .. '/ghostty/themes',
    ZED_THEMES = root .. '/zed/themes',
    SUBLIME_USER = root .. '/Sublime Text/Packages/User',
  }
  local cmd = { 'make', '-s', 'install-extras' }
  for name, dir in pairs(dirs) do
    cmd[#cmd + 1] = name .. '=' .. dir
  end
  local result = vim.system(cmd, { text = true }):wait()
  eq({ result.code, result.stderr }, { 0, '' })
  for source, target in pairs({
    ['extras/ghostty/redshift'] = dirs.GHOSTTY_THEMES .. '/redshift',
    ['extras/zed/redshift.json'] = dirs.ZED_THEMES .. '/redshift.json',
    ['extras/ghostty/redshift-midnight'] = dirs.GHOSTTY_THEMES .. '/redshift-midnight',
    ['extras/zed/redshift-midnight.json'] = dirs.ZED_THEMES .. '/redshift-midnight.json',
    ['extras/sublime/Redshift.sublime-color-scheme'] = dirs.SUBLIME_USER .. '/Redshift.sublime-color-scheme',
  }) do
    eq(vim.fn.readfile(target), vim.fn.readfile(source), target)
  end
  vim.fn.delete(root, 'rf')
end

local function zed_theme(file)
  local family = vim.json.decode(table.concat(vim.fn.readfile(file or 'extras/zed/redshift.json'), '\n'))
  return family, family.themes[1].style
end

local function sublime_scheme()
  return vim.json.decode(table.concat(vim.fn.readfile('extras/sublime/Redshift.sublime-color-scheme'), '\n'))
end

T['the Zed theme is one dark Redshift theme on the canvas'] = function()
  local p = palette()
  local family, style = zed_theme()
  eq({ family.name, #family.themes, family.themes[1].name, family.themes[1].appearance },
    { 'Redshift', 1, 'Redshift', 'dark' })
  eq({
    editor = { style['editor.background'], style['editor.foreground'] },
    gutter = style['editor.gutter.background'],
    active_line = style['editor.active_line.background'],
    numbers = { style['editor.line_number'], style['editor.active_line_number'] },
    bars = { style['status_bar.background'], style['title_bar.background'], style['tab_bar.background'] },
    tabs = { style['tab.active_background'], style['tab.inactive_background'] },
    popups = style['elevated_surface.background'],
    player = style.players[1],
    matches = { style['search.match_background'], style['search.active_match_background'] },
    references = style['editor.document_highlight.read_background'],
    guides = { style['editor.indent_guide'], style['editor.indent_guide_active'] },
    text = { style.text, style['text.muted'], style['text.accent'] },
    diagnostics = { style.error, style.warning, style.info, style.hint },
    gutter_diff = { style['version_control.added'], style['version_control.modified'],
      style['version_control.deleted'] },
    insert_badge = { style['vim.insert.background'], style['vim.insert.foreground'] },
    normal_badge = { style['vim.helix_normal.background'], style['vim.helix_normal.foreground'] },
  }, {
    editor = { p.canvas, p.text },
    gutter = p.canvas,
    active_line = p.cursorline,
    numbers = { p.faint, p.strong },
    bars = { p.panel, p.panel, p.panel },
    tabs = { p.canvas, p.panel },
    popups = p.panel,
    player = { cursor = p.fill, background = p.fill, selection = p.selection },
    matches = { p.selection, p.changed_text },
    references = p.panel,
    guides = { p.guide, p.faint },
    text = { p.text, p.comment, p.keyword },
    diagnostics = { p.error, p.warning, p.info, p.info },
    gutter_diff = { p.data, p.warning, p.error },
    insert_badge = { p.keyword, p.canvas },
    normal_badge = { p.strong, p.canvas },
  })
end

T['the Zed Midnight theme is the same theme on the midnight surfaces'] = function()
  local m = variants()['redshift-midnight']
  local family, style = zed_theme('extras/zed/redshift-midnight.json')
  eq({ family.name, #family.themes, family.themes[1].name, family.themes[1].appearance },
    { 'Redshift Midnight', 1, 'Redshift Midnight', 'dark' })
  eq({ style['editor.background'], style['editor.active_line.background'], style['status_bar.background'],
    style['terminal.background'], style['search.active_match_background'], style.players[1].cursor,
    style['editor.foreground'], style.syntax.keyword.color },
    { m.canvas, m.cursorline, m.panel, m.canvas, m.changed_text, m.fill, m.text, m.keyword })
  local _, base = zed_theme()
  eq(vim.tbl_keys(style), vim.tbl_keys(base))
end

T['the Zed terminal uses the shared 16-color mapping'] = function()
  local _, style = zed_theme()
  local colors = {}
  for _, prefix in ipairs({ '', 'bright_' }) do
    for _, name in ipairs({ 'black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white' }) do
      colors[#colors + 1] = style['terminal.ansi.' .. prefix .. name]
    end
  end
  eq(colors, child.lua_get([[require('config.redshift').terminal(require('config.redshift').palette)]]))
  local p = palette()
  eq({ style['terminal.background'], style['terminal.foreground'], style['terminal.bright_foreground'] },
    { p.canvas, p.text, p.strong })
end

T['Zed syntax separates definitions, calls, keywords, and data'] = function()
  local p = palette()
  local _, style = zed_theme()
  local function color(key) return style.syntax[key].color end
  eq({
    keyword = color('keyword'), operator = color('operator'), tag = color('tag'),
    string = color('string'), number = color('number'), escape = color('string.escape'),
    definition = color('function.definition'), method_definition = color('function.method.definition'),
    call = color('function'), method_call = color('function.method'), type = color('type'),
    variable = color('variable'), punctuation = color('punctuation.bracket'),
    list = color('punctuation.list_marker'), comment = color('comment'), hint = color('hint'),
  }, {
    keyword = p.keyword, operator = p.keyword, tag = p.keyword,
    string = p.data, number = p.data, escape = p.keyword,
    definition = p.strong, method_definition = p.strong,
    call = p.text, method_call = p.text, type = p.strong,
    variable = p.text, punctuation = p.dim,
    list = p.keyword, comment = p.comment, hint = p.faint,
  })
  eq({ style.syntax.title.font_weight, style.syntax['emphasis.strong'].font_weight, style.syntax.emphasis.font_style },
    { 700, 700, 'italic' })
end

T['the Sublime scheme carries the palette as variables'] = function()
  local p = palette()
  local scheme = sublime_scheme()
  eq({ scheme.name, scheme.variables }, { 'Redshift', p })
  eq({
    background = scheme.globals.background,
    foreground = scheme.globals.foreground,
    caret = scheme.globals.caret,
    line_highlight = scheme.globals.line_highlight,
    selection = scheme.globals.selection,
    gutter = { scheme.globals.gutter_foreground, scheme.globals.gutter_foreground_highlight },
    find = { scheme.globals.find_highlight, scheme.globals.find_highlight_foreground },
    diff = { scheme.globals.line_diff_added, scheme.globals.line_diff_modified, scheme.globals.line_diff_deleted },
    guides = { scheme.globals.guide, scheme.globals.active_guide },
  }, {
    background = 'var(canvas)',
    foreground = 'var(text)',
    caret = 'var(fill)',
    line_highlight = 'var(cursorline)',
    selection = 'var(selection)',
    gutter = { 'var(faint)', 'var(strong)' },
    find = { 'var(fill)', 'var(fill_ink)' },
    diff = { 'var(data)', 'var(warning)', 'var(error)' },
    guides = { 'var(guide)', 'var(faint)' },
  })
end

T['Sublime scopes land on the matching roles'] = function()
  local scheme = sublime_scheme()
  local by_scope = {}
  for _, rule in ipairs(scheme.rules) do
    for scope in vim.gsplit(rule.scope, ',%s*') do
      eq(by_scope[scope], nil, 'duplicate scope ' .. scope)
      by_scope[scope] = rule
    end
  end
  local function fg(scope) return by_scope[scope].foreground end
  eq({
    comment = fg('comment'), string = fg('string'), escape = fg('constant.character.escape'),
    number = fg('constant'), keyword = fg('keyword'), operator = fg('keyword.operator'),
    builtin_type = fg('storage.type'), type = fg('entity.name.type'), definition = fg('entity.name.function'),
    call = fg('variable.function'), variable = fg('variable'), punctuation = fg('punctuation'),
    quote_marks = fg('punctuation.definition.string'), tag = fg('entity.name.tag'),
    inserted = fg('markup.inserted'), deleted = fg('markup.deleted'), invalid = fg('invalid'),
    lsp_error = fg('region.redish'), lsp_warning = fg('region.yellowish'),
  }, {
    comment = 'var(comment)', string = 'var(data)', escape = 'var(keyword)',
    number = 'var(data)', keyword = 'var(keyword)', operator = 'var(keyword)',
    builtin_type = 'var(strong)', type = 'var(strong)', definition = 'var(strong)',
    call = 'var(text)', variable = 'var(text)', punctuation = 'var(dim)',
    quote_marks = 'var(data)', tag = 'var(keyword)',
    inserted = 'var(data)', deleted = 'var(error)', invalid = 'var(error)',
    lsp_error = 'var(term_red)', lsp_warning = 'var(term_yellow)',
  })
  eq({ by_scope['diff.inserted'].background, by_scope['diff.inserted.char'].background,
    by_scope['diff.deleted'].background, by_scope['diff.deleted.char'].background },
    { 'var(added)', 'var(added_text)', 'var(removed)', 'var(removed_text)' })
  eq({ by_scope['markup.heading'].font_style, by_scope['markup.bold'].font_style },
    { 'bold', 'bold' })
end

T['exports draw only palette colors'] = function()
  local stray = {}
  local function walk(p, value, path)
    if type(value) == 'table' then
      for k, v in pairs(value) do walk(p, v, path .. '.' .. k) end
    elseif type(value) == 'string' then
      local role = value:match('^var%((.+)%)$')
      local known = value == '#00000000' or vim.tbl_contains(vim.tbl_values(p), value)
      if (value:match('^#') and not known) or (role and not p[role]) then
        table.insert(stray, path .. ' ' .. value)
      end
    end
  end
  local all = variants()
  local _, style = zed_theme()
  walk(all.redshift, style, 'zed')
  local _, midnight = zed_theme('extras/zed/redshift-midnight.json')
  walk(all['redshift-midnight'], midnight, 'zed-midnight')
  local scheme = sublime_scheme()
  walk(all.redshift, scheme.globals, 'sublime.globals')
  walk(all.redshift, scheme.rules, 'sublime.rules')
  eq(stray, {})
end

T['changed-word tints are never brighter than the panel'] = function()
  for variant, p in pairs(variants()) do
    for _, tint in ipairs({ 'added_text', 'changed_text', 'removed_text' }) do
      eq(ratio(p[tint], p.canvas) <= ratio(p.panel, p.canvas), true, variant .. ' ' .. tint)
      eq(p[tint] ~= p[tint:gsub('_text$', '')], true, variant .. ' ' .. tint)
    end
  end
end

T['midnight changes only the surfaces, each one darker'] = function()
  local all = variants()
  local p, m = all.redshift, all['redshift-midnight']
  local changed, lighter = {}, {}
  for role, color in pairs(p) do
    if m[role] ~= color then
      changed[#changed + 1] = role
      if ratio(m[role], '#000000') >= ratio(color, '#000000') then lighter[#lighter + 1] = role end
    end
  end
  table.sort(changed)
  local want = vim.list_extend(vim.deepcopy(surfaces), { 'guide' })
  table.sort(want)
  eq({ changed, lighter, vim.tbl_count(m) }, { want, {}, vim.tbl_count(p) })
end

T['midnight is its own colorscheme on the midnight canvas'] = function()
  local m = variants()['redshift-midnight']
  child.cmd('colorscheme redshift-midnight')
  eq(child.lua_get([[{ vim.g.colors_name, vim.o.background,
    vim.api.nvim_get_hl(0, { name = 'Normal' }).bg, vim.api.nvim_get_hl(0, { name = 'StatusLine' }).bg,
    vim.api.nvim_get_hl(0, { name = 'Keyword', link = false }).fg, vim.g.terminal_color_0,
    require('config.termbg').background() }]]),
    { 'redshift-midnight', 'dark', hex(m.canvas), hex(m.panel), hex(m.keyword), m.panel, hex(m.canvas) })
  eq(#child.api.nvim_get_runtime_file('colors/redshift-midnight.lua', false), 1)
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
    redshift.ghostty(strict)
    redshift.zed(strict)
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

T['annotations have their own color, never the comment color'] = function()
  local p = palette()
  eq({
    note = hl('AnnotateNote').fg,
    overview = { hl('AnnotateOverview').fg, hl('AnnotateOverview').bold },
    stale = hl('AnnotateStale').fg,
  }, {
    note = hex(p.note),
    overview = { hex(p.note), true },
    stale = hex(p.faint),
  })
  eq(p.note ~= p.comment, true)
end

T['integrations repaint from the palette'] = function()
  local p = palette()
  eq({
    terminal_background = child.lua_get([[require('config.termbg').background()]]),
    picker = hl('FzfLuaFzfNormal').bg,
    directory = hl('Directory').fg,
    normal_badge = hl('StatuslineModeNormal').bg,
    insert_badge = hl('StatuslineModeInsert').bg,
  }, {
    terminal_background = hex(p.canvas),
    picker = hex(p.panel),
    directory = hex(p.strong),
    normal_badge = hex(p.strong),
    insert_badge = hex(p.keyword),
  })
end

T['switching away and back keeps the requested scheme'] = function()
  for _, step in ipairs({
    { 'modus-operandi', 'light', 0xffffff },
    { 'redshift', 'dark', 0x1e202e },
    { 'modus-vivendi', 'dark', 0x000000 },
    { 'redshift-midnight', 'dark', 0x13141f },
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
  child.cmd('colorscheme redshift-midnight')
  eq(child.lua_get([[{ vim.g.colors_name, vim.api.nvim_get_hl(0, { name = 'Normal' }).bg }]]),
    { 'redshift-midnight', 0x13141f })
  eq(child.lua_get([[package.loaded['config.redshift'] == nil
    and package.loaded['config.themes.redshift.zed'] == nil
    and package.loaded['config.themes.redshift.sublime'] == nil]]), true)
end

return T
