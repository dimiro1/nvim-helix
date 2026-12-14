-- Redshift: red light on a space-indigo night. Built from five colors —
-- space indigo, lavender grey, platinum, punch red, and classic crimson —
-- with teal, red's opposite, for literal data and amber for warnings.
local M = {}

-- Every text color clears WCAG AA (4.5:1) on every surface below; punch red
-- is lifted to coral to get there, and crimson only ever fills behind
-- platinum. Line numbers, punctuation, and guides stay deliberately faint.
M.palette = {
  -- surfaces
  canvas = '#1e202e', -- space indigo, 30% deeper
  cursorline = '#252738',
  panel = '#2b2d42', -- space indigo: statusline, popups, pickers
  selection = '#3f1a2f', -- crimson tint
  added = '#262f3b',
  changed = '#2e2a31',
  removed = '#392030',
  -- changed words inside a diff line: more saturated, never brighter than
  -- the panel, so text keeps its contrast on them
  added_text = '#1f3133',
  changed_text = '#3a2b1d',
  removed_text = '#47242c',
  -- text
  strong = '#edf2f4', -- platinum: types, definitions, titles
  text = '#c6cbd0',
  comment = '#8d99ae', -- lavender grey
  keyword = '#f46677', -- punch red, lifted
  data = '#72cabf', -- teal: strings and constants
  error = '#f46677',
  warning = '#eca351',
  info = '#72cabf',
  note = '#c0af59', -- :Annotate notes, apart from comments
  -- faint marks
  dim = '#7c808d',
  faint = '#5a5c6d',
  guide = '#3e4154',
  -- crimson fill for the cursor and the current match
  fill = '#d80032',
  fill_ink = '#edf2f4',
  -- terminal hues, kept apart from one another
  term_red = '#f46677',
  term_green = '#61c059',
  term_yellow = '#eca351',
  term_blue = '#5a84e7',
  term_magenta = '#f65daa',
  term_cyan = '#72cabf',
}

-- Midnight: the same colors on surfaces at half the light, scaled in linear
-- RGB so every surface keeps its place relative to the others.
M.midnight = vim.tbl_extend('force', M.palette, {
  canvas = '#13141f',
  cursorline = '#181a26',
  panel = '#1d1e2e',
  selection = '#2c1020',
  added = '#192029',
  changed = '#1f1c21',
  removed = '#271420',
  added_text = '#142123',
  changed_text = '#281d12',
  removed_text = '#32171d',
  guide = '#2b2d3b',
})

-- Colorscheme name -> display name and palette.
M.variants = {
  redshift = { name = 'Redshift', palette = M.palette },
  ['redshift-midnight'] = { name = 'Redshift Midnight', palette = M.midnight },
}

-- Pure palette -> highlight groups, compiled from fnl/config/redshift_highlights.fnl.
M.highlights = require('config.redshift_highlights')

-- The 16 ANSI colors, in order, for Neovim's terminal buffers and the
-- terminal emulator theme alike. Black is a surface, as programs mostly draw
-- backgrounds with it; bright black is the readable dim text.
function M.terminal(p)
  local hues = { p.term_red, p.term_green, p.term_yellow, p.term_blue, p.term_magenta, p.term_cyan }
  local normal = vim.list_extend({ p.panel }, hues)
  local bright = vim.list_extend({ p.comment }, hues)
  table.insert(normal, p.text)
  table.insert(bright, p.strong)
  return vim.list_extend(normal, bright)
end

---Render the palette as a Ghostty theme file, which Ghostty and Rex import.
---@param p table Palette.
---@param name? string Theme name, 'Redshift' by default.
---@return string[] lines
function M.ghostty(p, name)
  local lines = {
    ('# %s: generated from lua/config/redshift.lua by `make extras`.'):format(name or 'Redshift'),
    'background = ' .. p.canvas,
    'foreground = ' .. p.text,
    'cursor-color = ' .. p.fill,
    'cursor-text = ' .. p.fill_ink,
    'selection-background = ' .. p.selection,
    'selection-foreground = ' .. p.strong,
  }
  for i, color in ipairs(M.terminal(p)) do
    lines[#lines + 1] = ('palette = %d=%s'):format(i - 1, color)
  end
  return lines
end

local function json_lines(value)
  return vim.split(vim.json.encode(value, { indent = '  ', sort_keys = true }), '\n', { plain = true })
end

local ansi_names = { 'black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white' }

---Render the palette as a Zed theme family, for ~/.config/zed/themes.
---@param p table Palette.
---@param name? string Theme name, 'Redshift' by default.
---@return string[] lines
function M.zed(p, name)
  name = name or 'Redshift'
  local transparent = '#00000000'
  local style = {
    background = p.panel,
    border = p.guide,
    ['border.variant'] = p.cursorline,
    ['border.focused'] = p.fill,
    ['border.selected'] = p.fill,
    ['border.transparent'] = transparent,
    ['border.disabled'] = p.guide,
    ['pane_group.border'] = p.guide,
    ['pane.focused_border'] = p.faint,
    ['panel.focused_border'] = p.faint,
    ['surface.background'] = p.panel,
    ['elevated_surface.background'] = p.panel,
    ['panel.background'] = p.panel,
    ['panel.indent_guide'] = p.guide,
    ['panel.indent_guide_active'] = p.faint,
    ['panel.indent_guide_hover'] = p.faint,
    ['element.background'] = p.cursorline,
    ['element.hover'] = p.guide,
    ['element.active'] = p.selection,
    ['element.selected'] = p.selection,
    ['element.disabled'] = p.cursorline,
    ['ghost_element.background'] = transparent,
    ['ghost_element.hover'] = p.guide,
    ['ghost_element.active'] = p.selection,
    ['ghost_element.selected'] = p.selection,
    ['ghost_element.disabled'] = transparent,
    ['drop_target.background'] = p.selection,
    text = p.text,
    ['text.muted'] = p.comment,
    ['text.placeholder'] = p.dim,
    ['text.disabled'] = p.faint,
    ['text.accent'] = p.keyword,
    icon = p.text,
    ['icon.muted'] = p.comment,
    ['icon.placeholder'] = p.dim,
    ['icon.disabled'] = p.faint,
    ['icon.accent'] = p.keyword,
    ['link_text.hover'] = p.data,
    ['status_bar.background'] = p.panel,
    ['title_bar.background'] = p.panel,
    ['title_bar.inactive_background'] = p.canvas,
    ['toolbar.background'] = p.canvas,
    ['tab_bar.background'] = p.panel,
    ['tab.inactive_background'] = p.panel,
    ['tab.active_background'] = p.canvas,
    ['scrollbar.thumb.background'] = p.guide,
    ['scrollbar.thumb.hover_background'] = p.faint,
    ['scrollbar.thumb.border'] = transparent,
    ['scrollbar.track.background'] = transparent,
    ['scrollbar.track.border'] = transparent,
    -- Zed keeps syntax colors on matches, so the current match cannot take
    -- the crimson fill; amber tint keeps it apart and every text color legible.
    ['search.match_background'] = p.selection,
    ['search.active_match_background'] = p.changed_text,
    ['editor.foreground'] = p.text,
    ['editor.background'] = p.canvas,
    ['editor.gutter.background'] = p.canvas,
    ['editor.subheader.background'] = p.panel,
    ['editor.active_line.background'] = p.cursorline,
    ['editor.highlighted_line.background'] = p.cursorline,
    ['editor.line_number'] = p.faint,
    ['editor.active_line_number'] = p.strong,
    ['editor.invisible'] = p.faint,
    ['editor.wrap_guide'] = p.guide,
    ['editor.active_wrap_guide'] = p.faint,
    ['editor.indent_guide'] = p.guide,
    ['editor.indent_guide_active'] = p.faint,
    ['editor.document_highlight.read_background'] = p.panel,
    ['editor.document_highlight.write_background'] = p.panel,
    ['editor.document_highlight.bracket_background'] = p.panel,
    ['terminal.background'] = p.canvas,
    ['terminal.ansi.background'] = p.canvas,
    ['terminal.foreground'] = p.text,
    ['terminal.bright_foreground'] = p.strong,
    ['terminal.dim_foreground'] = p.comment,
    ['version_control.added'] = p.data,
    ['version_control.modified'] = p.warning,
    ['version_control.deleted'] = p.error,
    ['version_control.renamed'] = p.warning,
    ['version_control.conflict'] = p.warning,
    ['version_control.ignored'] = p.dim,
    ['version_control.word_added'] = p.added_text,
    ['version_control.word_deleted'] = p.removed_text,
    ['vim.yank.background'] = p.selection,
    ['vim.helix_jump_label.foreground'] = p.keyword,
  }

  for i, color in ipairs(M.terminal(p)) do
    local name = ansi_names[(i - 1) % 8 + 1]
    style['terminal.ansi.' .. (i > 8 and 'bright_' or '') .. name] = color
  end

  -- status = { foreground, background }; borders take the foreground
  for status, colors in pairs({
    error = { p.error, p.removed },
    warning = { p.warning, p.changed_text },
    info = { p.info, p.added_text },
    hint = { p.info, p.added_text },
    success = { p.data, p.added },
    created = { p.data, p.added },
    modified = { p.warning, p.changed },
    renamed = { p.warning, p.changed },
    conflict = { p.warning, p.changed },
    deleted = { p.error, p.removed },
    hidden = { p.faint, p.cursorline },
    ignored = { p.dim, p.cursorline },
    predictive = { p.dim, p.cursorline },
    unreachable = { p.comment, p.cursorline },
  }) do
    style[status] = colors[1]
    style[status .. '.background'] = colors[2]
    style[status .. '.border'] = colors[1]
  end

  -- the statusline's mode badges
  for mode, color in pairs({
    normal = p.strong,
    helix_normal = p.strong,
    insert = p.keyword,
    visual = p.keyword,
    visual_line = p.keyword,
    visual_block = p.keyword,
    helix_select = p.keyword,
    replace = p.error,
  }) do
    style['vim.' .. mode .. '.background'] = color
    style['vim.' .. mode .. '.foreground'] = p.canvas
  end

  style.players = { { cursor = p.fill, background = p.fill, selection = p.selection } }

  local function fg(color) return { color = color } end
  -- Zed picks the key sharing the most dot-separated parts with a capture,
  -- so definitions need keys at least as long as the call keys they beat.
  style.syntax = {
    attribute = fg(p.text),
    boolean = fg(p.data),
    comment = fg(p.comment),
    ['comment.doc'] = fg(p.comment),
    constant = fg(p.data),
    constructor = fg(p.strong),
    embedded = fg(p.text),
    emphasis = { font_style = 'italic' },
    ['emphasis.strong'] = { font_weight = 700 },
    enum = fg(p.strong),
    ['function'] = fg(p.text),
    ['function.definition'] = fg(p.strong),
    ['function.method'] = fg(p.text),
    ['function.method.definition'] = fg(p.strong),
    hint = fg(p.faint),
    keyword = fg(p.keyword),
    label = fg(p.strong),
    link_text = fg(p.text),
    link_uri = fg(p.data),
    number = fg(p.data),
    operator = fg(p.keyword),
    predictive = { color = p.dim, font_style = 'italic' },
    preproc = fg(p.keyword),
    primary = fg(p.text),
    property = fg(p.text),
    punctuation = fg(p.dim),
    ['punctuation.bracket'] = fg(p.dim),
    ['punctuation.delimiter'] = fg(p.dim),
    ['punctuation.list_marker'] = fg(p.keyword),
    ['punctuation.special'] = fg(p.dim),
    string = fg(p.data),
    ['string.escape'] = fg(p.keyword),
    ['string.regex'] = fg(p.data),
    ['string.special'] = fg(p.data),
    ['string.special.symbol'] = fg(p.data),
    tag = fg(p.keyword),
    ['text.literal'] = fg(p.data),
    title = { color = p.strong, font_weight = 700 },
    type = fg(p.strong),
    variable = fg(p.text),
    ['variable.special'] = fg(p.text),
    variant = fg(p.data),
  }

  return json_lines({
    ['$schema'] = 'https://zed.dev/schema/themes/v0.2.0.json',
    name = name,
    author = 'Claudemiro A F Neto',
    themes = { { name = name, appearance = 'dark', style = style } },
  })
end

---Render the palette as a Sublime Text 4 color scheme, for Packages/User.
---@param p table Palette.
---@return string[] lines
function M.sublime(p)
  local variables = {}
  for role, color in pairs(p) do
    variables[role] = color
  end

  local globals = {
    background = 'var(canvas)',
    foreground = 'var(text)',
    caret = 'var(fill)',
    block_caret = 'var(fill)',
    invisibles = 'var(faint)',
    line_highlight = 'var(cursorline)',
    selection = 'var(selection)',
    selection_border = 'var(selection)',
    inactive_selection = 'var(panel)',
    gutter = 'var(canvas)',
    gutter_foreground = 'var(faint)',
    gutter_foreground_highlight = 'var(strong)',
    line_diff_added = 'var(data)',
    line_diff_modified = 'var(warning)',
    line_diff_deleted = 'var(error)',
    find_highlight = 'var(fill)',
    find_highlight_foreground = 'var(fill_ink)',
    highlight = 'var(strong)',
    guide = 'var(guide)',
    active_guide = 'var(faint)',
    stack_guide = 'var(guide)',
    rulers = 'var(guide)',
    brackets_foreground = 'var(strong)',
    brackets_options = 'foreground bold',
    bracket_contents_foreground = 'var(strong)',
    bracket_contents_options = 'underline',
    tags_foreground = 'var(strong)',
    tags_options = 'foreground bold',
    accent = 'var(keyword)',
    misspelling = 'var(error)',
    fold_marker = 'var(comment)',
    minimap_border = 'var(faint)',
  }

  local rules = {}
  local function rule(name, scope, attributes)
    local r = { name = name, scope = scope }
    for k, v in pairs(attributes) do
      r[k] = v
    end
    rules[#rules + 1] = r
  end
  local function fg(role) return { foreground = ('var(%s)'):format(role) } end

  rule('Comment', 'comment, punctuation.definition.comment', fg('comment'))
  rule('String', 'string, punctuation.definition.string', fg('data'))
  rule('Escape', 'constant.character.escape, constant.other.placeholder', fg('keyword'))
  rule('Constant', 'constant, support.constant, entity.name.constant, variable.other.constant', fg('data'))
  rule('Keyword', 'keyword, storage.modifier, keyword.declaration, keyword.operator.word', fg('keyword'))
  rule('Operator', 'keyword.operator', fg('keyword'))
  rule('Preprocessor', 'meta.preprocessor, keyword.directive', fg('keyword'))
  -- Builtin types (int, string) are storage.type; definitions are platinum.
  rule('Type', 'storage.type, support.type, support.class, entity.name.type, entity.name.class, '
    .. 'entity.name.struct, entity.name.enum, entity.name.union, entity.name.interface, '
    .. 'entity.name.trait, entity.other.inherited-class', fg('strong'))
  rule('Definition', 'entity.name.function, entity.name.label, entity.name.section', fg('strong'))
  rule('Call', 'variable.function, support.function, meta.function-call', fg('text'))
  rule('Variable', 'variable, variable.parameter, variable.language, variable.other.member, '
    .. 'entity.name.namespace, entity.other.attribute-name, meta.attribute', fg('text'))
  rule('Punctuation', 'punctuation, meta.brackets', fg('dim'))
  rule('Tag', 'entity.name.tag', fg('keyword'))
  rule('Heading', 'markup.heading, markup.heading punctuation.definition.heading',
    { foreground = 'var(strong)', font_style = 'bold' })
  rule('Bold', 'markup.bold', { font_style = 'bold' })
  rule('Italic', 'markup.italic', { font_style = 'italic' })
  rule('Underline', 'markup.underline, markup.underline.link', { font_style = 'underline' })
  rule('Quote', 'markup.quote', fg('comment'))
  rule('Raw', 'markup.raw', fg('data'))
  rule('List marker', 'markup.list punctuation.definition.list_item', fg('keyword'))
  rule('Inserted', 'markup.inserted', fg('data'))
  rule('Changed', 'markup.changed', fg('warning'))
  rule('Deleted', 'markup.deleted', fg('error'))
  rule('Diff header', 'meta.diff.header, meta.diff.range', fg('comment'))
  rule('Diff file', 'meta.diff.header.from-file, meta.diff.header.to-file',
    { foreground = 'var(strong)', font_style = 'bold' })
  rule('Invalid', 'invalid', fg('error'))
  rule('Deprecated', 'invalid.deprecated', fg('warning'))
  rule('Diff added line', 'diff.inserted', { background = 'var(added)' })
  rule('Diff added word', 'diff.inserted.char', { background = 'var(added_text)' })
  rule('Diff deleted line', 'diff.deleted', { background = 'var(removed)' })
  rule('Diff deleted word', 'diff.deleted.char', { background = 'var(removed_text)' })
  -- Packages such as LSP and GitGutter draw annotations with these hues.
  for _, region in ipairs({
    { 'redish', 'term_red' },
    { 'orangish', 'warning' },
    { 'yellowish', 'term_yellow' },
    { 'greenish', 'term_green' },
    { 'cyanish', 'term_cyan' },
    { 'bluish', 'term_blue' },
    { 'purplish', 'term_magenta' },
    { 'pinkish', 'term_magenta' },
  }) do
    rules[#rules + 1] = { scope = 'region.' .. region[1], foreground = ('var(%s)'):format(region[2]) }
  end

  return json_lines({
    name = 'Redshift',
    author = 'Claudemiro A F Neto',
    variables = variables,
    globals = globals,
    rules = rules,
  })
end

-- Generated theme files for other programs, by path, each rendered by
-- calling it; `make extras` writes them and a test fails when a committed
-- one drifts.
M.extras = {
  ['extras/ghostty/redshift'] = function() return M.ghostty(M.palette) end,
  ['extras/zed/redshift.json'] = function() return M.zed(M.palette) end,
  ['extras/sublime/Redshift.sublime-color-scheme'] = function() return M.sublime(M.palette) end,
  ['extras/ghostty/redshift-midnight'] = function() return M.ghostty(M.midnight, 'Redshift Midnight') end,
  ['extras/zed/redshift-midnight.json'] = function() return M.zed(M.midnight, 'Redshift Midnight') end,
}

---Load a Redshift variant as the current colorscheme.
---@param variant? string Key of `M.variants`, 'redshift' by default.
function M.apply(variant)
  variant = variant or 'redshift'
  local p = M.variants[variant].palette
  vim.o.termguicolors = true
  -- With colors_name still set, changing 'background' would reload the
  -- previous scheme over this one.
  vim.g.colors_name = nil
  vim.o.background = 'dark'
  vim.cmd('highlight clear')
  vim.g.colors_name = variant

  for group, attributes in pairs(M.highlights(p)) do
    vim.api.nvim_set_hl(0, group, attributes)
  end
  for i, color in ipairs(M.terminal(p)) do
    vim.g['terminal_color_' .. (i - 1)] = color
  end
end

return M
