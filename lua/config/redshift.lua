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

-- Palette -> highlight groups. Pure, so tests can check every lookup.
function M.highlights(p)
  local groups = {
    Normal = { fg = p.text, bg = p.canvas },
    NormalNC = { link = 'Normal' },
    NormalFloat = { fg = p.text, bg = p.panel },
    FloatBorder = { fg = p.faint, bg = p.panel },
    FloatTitle = { fg = p.strong, bg = p.panel, bold = true },
    FloatFooter = { fg = p.comment, bg = p.panel },
    WinSeparator = { fg = p.faint, bg = p.canvas },
    EndOfBuffer = { fg = p.canvas },
    NonText = { fg = p.faint },
    Whitespace = { fg = p.faint },
    SpecialKey = { link = 'NonText' },
    Conceal = { fg = p.comment },
    Cursor = { fg = p.fill_ink, bg = p.fill },
    lCursor = { link = 'Cursor' },
    CursorIM = { link = 'Cursor' },
    TermCursor = { link = 'Cursor' },
    CursorLine = { bg = p.cursorline },
    CursorColumn = { link = 'CursorLine' },
    ColorColumn = { bg = p.cursorline },
    LineNr = { fg = p.faint },
    CursorLineNr = { fg = p.strong },
    SignColumn = {},
    CursorLineSign = { link = 'SignColumn' },
    FoldColumn = { fg = p.faint },
    Folded = { fg = p.comment, bg = p.cursorline },
    StatusLine = { fg = p.text, bg = p.panel },
    StatusLineNC = { fg = p.comment, bg = p.canvas },
    TabLine = { fg = p.comment, bg = p.panel },
    TabLineSel = { fg = p.strong, bg = p.canvas, bold = true },
    TabLineFill = { bg = p.panel },
    WinBar = { fg = p.text, bg = p.canvas },
    WinBarNC = { fg = p.comment, bg = p.canvas },
    Visual = { bg = p.selection },
    VisualNOS = { link = 'Visual' },
    Search = { fg = p.strong, bg = p.selection },
    IncSearch = { fg = p.fill_ink, bg = p.fill, bold = true },
    CurSearch = { link = 'IncSearch' },
    Substitute = { link = 'IncSearch' },
    MatchParen = { fg = p.strong, bold = true },
    QuickFixLine = { bg = p.selection },
    Pmenu = { fg = p.text, bg = p.panel },
    PmenuSel = { fg = p.strong, bg = p.selection, bold = true },
    PmenuKind = { fg = p.comment, bg = p.panel },
    PmenuKindSel = { fg = p.comment, bg = p.selection },
    PmenuExtra = { fg = p.comment, bg = p.panel },
    PmenuExtraSel = { fg = p.comment, bg = p.selection },
    PmenuMatch = { fg = p.keyword, bg = p.panel, bold = true },
    PmenuMatchSel = { fg = p.keyword, bg = p.selection, bold = true },
    PmenuSbar = { bg = p.panel },
    PmenuThumb = { bg = p.faint },
    PmenuBorder = { link = 'FloatBorder' },
    WildMenu = { link = 'PmenuSel' },
    Directory = { fg = p.strong },
    Title = { fg = p.strong, bold = true },
    Question = { fg = p.strong },
    MoreMsg = { fg = p.info },
    ModeMsg = { fg = p.strong, bold = true },
    ErrorMsg = { fg = p.error },
    WarningMsg = { fg = p.warning },

    -- Legacy syntax also supplies the statusline's mode badge accents.
    Comment = { fg = p.comment },
    Constant = { fg = p.data },
    String = { fg = p.data },
    Character = { link = 'String' },
    Number = { link = 'Constant' },
    Boolean = { link = 'Constant' },
    Float = { link = 'Number' },
    Identifier = { fg = p.text },
    Function = { fg = p.strong },
    Statement = { fg = p.keyword },
    Operator = { fg = p.keyword },
    Keyword = { link = 'Statement' },
    PreProc = { fg = p.keyword },
    Type = { fg = p.strong },
    Special = { fg = p.text },
    -- Escapes share teal with the string around them, so they take red.
    SpecialChar = { fg = p.keyword },
    Delimiter = { fg = p.dim },
    Underlined = { underline = true },
    Ignore = { fg = p.faint },
    Error = { fg = p.error },
    Todo = { fg = p.keyword, bold = true },

    -- Definitions are platinum; uses of the same names stay body text.
    ['@variable'] = { fg = p.text },
    ['@variable.builtin'] = { link = '@variable' },
    ['@variable.parameter'] = { link = '@variable' },
    ['@variable.member'] = { link = '@variable' },
    ['@property'] = { link = '@variable.member' },
    ['@constant'] = { link = 'Constant' },
    ['@constant.builtin'] = { link = 'Constant' },
    ['@constant.macro'] = { link = 'Constant' },
    ['@module'] = { fg = p.text },
    ['@label'] = { fg = p.strong },
    ['@string'] = { link = 'String' },
    ['@string.documentation'] = { link = 'String' },
    ['@string.regexp'] = { link = 'String' },
    ['@string.escape'] = { link = 'SpecialChar' },
    ['@string.special.url'] = { link = 'Underlined' },
    ['@character'] = { link = 'Character' },
    ['@boolean'] = { link = 'Boolean' },
    ['@number'] = { link = 'Number' },
    ['@type'] = { link = 'Type' },
    ['@type.builtin'] = { link = 'Type' },
    ['@attribute'] = { fg = p.text },
    ['@function'] = { link = 'Function' },
    ['@function.call'] = { fg = p.text },
    ['@function.method'] = { link = 'Function' },
    ['@function.method.call'] = { link = '@function.call' },
    ['@function.builtin'] = { link = '@function.call' },
    ['@function.macro'] = { link = 'Function' },
    ['@constructor'] = { fg = p.strong },
    -- Lua captures table braces as constructors.
    ['@constructor.lua'] = { link = '@punctuation.bracket' },
    ['@operator'] = { link = 'Operator' },
    ['@keyword'] = { link = 'Keyword' },
    ['@keyword.directive'] = { link = 'PreProc' },
    ['@punctuation'] = { fg = p.dim },
    ['@punctuation.bracket'] = { link = '@punctuation' },
    ['@punctuation.special'] = { link = '@punctuation' },
    ['@punctuation.delimiter'] = { link = 'Delimiter' },
    ['@comment'] = { link = 'Comment' },
    ['@comment.documentation'] = { link = 'Comment' },
    ['@comment.error'] = { fg = p.error, bold = true },
    ['@comment.warning'] = { fg = p.warning, bold = true },
    ['@comment.todo'] = { link = 'Todo' },
    ['@comment.note'] = { fg = p.info, bold = true },
    ['@markup.strong'] = { bold = true },
    ['@markup.italic'] = { italic = true },
    ['@markup.strikethrough'] = { strikethrough = true },
    ['@markup.underline'] = { underline = true },
    ['@markup.heading'] = { link = 'Title' },
    ['@markup.quote'] = { fg = p.comment },
    ['@markup.math'] = { fg = p.data },
    ['@markup.link'] = {},
    ['@markup.link.label'] = { underdotted = true },
    ['@markup.link.url'] = { link = 'Underlined' },
    ['@markup.raw'] = { fg = p.data },
    ['@markup.list'] = { fg = p.keyword },
    ['@tag'] = { fg = p.keyword },
    ['@tag.attribute'] = { link = '@attribute' },
    ['@tag.delimiter'] = { link = '@punctuation.bracket' },

    -- LSP semantic tokens take precedence over Tree-sitter; declaration
    -- modifiers restore the definition color (added below).
    ['@lsp.type.function'] = { link = '@function.call' },
    ['@lsp.type.method'] = { link = '@function.method.call' },
    ['@lsp.type.variable'] = { link = '@variable' },
    ['@lsp.type.parameter'] = { link = '@variable.parameter' },
    ['@lsp.type.property'] = { link = '@property' },
    ['@lsp.type.enumMember'] = { link = 'Constant' },
    ['@lsp.type.namespace'] = { link = '@module' },
    ['@lsp.type.decorator'] = { link = '@attribute' },
    ['@lsp.type.macro'] = { link = '@function.macro' },
    ['@lsp.type.modifier'] = { link = 'Keyword' },
    ['@lsp.type.regexp'] = { link = '@string.regexp' },

    DiffAdd = { bg = p.added },
    DiffChange = { bg = p.changed },
    DiffText = { bg = p.changed_text },
    DiffTextAdd = { bg = p.added_text },
    DiffDelete = { fg = p.error, bg = p.removed },
    Added = { fg = p.data },
    Changed = { fg = p.warning },
    Removed = { fg = p.error },
    diffAdded = { fg = p.data, bg = p.added },
    diffChanged = { fg = p.warning, bg = p.changed },
    diffRemoved = { fg = p.error, bg = p.removed },
    ['@diff.plus'] = { link = 'diffAdded' },
    ['@diff.delta'] = { link = 'diffChanged' },
    ['@diff.minus'] = { link = 'diffRemoved' },
    diffLine = { fg = p.comment, bg = p.cursorline },
    diffSubname = { link = 'diffLine' },
    diffFile = { fg = p.strong, bold = true },
    diffIndexLine = { link = 'diffFile' },
    diffNewFile = { link = 'diffFile' },
    diffOldFile = { link = 'diffFile' },

    LspReferenceText = { bg = p.panel },
    LspReferenceRead = { link = 'LspReferenceText' },
    LspReferenceWrite = { link = 'LspReferenceText' },
    LspReferenceTarget = { link = 'LspReferenceText' },
    LspSignatureActiveParameter = { fg = p.strong, bold = true },
    LspInlayHint = { fg = p.faint, underdotted = true },
    AnnotateNote = { fg = p.note },
    AnnotateOverview = { fg = p.note, bold = true },
    AnnotateStale = { fg = p.faint },
    SnippetTabstop = { bg = p.panel },
    SpellBad = { sp = p.error, undercurl = true },
    SpellCap = { sp = p.warning, undercurl = true },
    SpellLocal = { sp = p.info, undercurl = true },
    SpellRare = { sp = p.info, undercurl = true },
    DiagnosticDeprecated = { strikethrough = true },
    DiagnosticUnnecessary = { fg = p.comment },

    FzfLuaNormal = { link = 'NormalFloat' },
    FzfLuaBorder = { link = 'FloatBorder' },
    FzfLuaTitle = { link = 'FloatTitle' },
    FzfLuaCursorLine = { fg = p.strong, bg = p.selection },
    FzfLuaPreviewCursorLine = { link = 'CursorLine' },
    FzfLuaDirPart = { fg = p.comment },
    FzfLuaHeaderBind = { fg = p.keyword },
    FzfLuaHeaderText = { fg = p.comment },
    FzfLuaPathColNr = { fg = p.comment },
    FzfLuaPathLineNr = { fg = p.comment },
    FzfLuaLivePrompt = { fg = p.strong },
    FzfLuaLiveSym = { fg = p.keyword, bold = true },
    FzfLuaBufNr = { fg = p.comment },
    FzfLuaBufFlagCur = { fg = p.keyword },
    FzfLuaBufFlagAlt = { fg = p.data },
    FzfLuaTabTitle = { fg = p.strong, bold = true },
    FzfLuaTabMarker = { fg = p.keyword, bold = true },
    FzfLuaFzfMatch = { fg = p.keyword, bold = true },
    FzfLuaFzfPrompt = { fg = p.strong },
    FzfLuaFzfPointer = { fg = p.keyword },
    WhichKey = { fg = p.keyword, bold = true },
    WhichKeyGroup = { fg = p.data },
    WhichKeyDesc = { fg = p.text },
    WhichKeySeparator = { fg = p.dim },
    MiniIndentscopeSymbol = { fg = p.guide },
    MiniDiffSignAdd = { fg = p.data },
    MiniDiffSignChange = { fg = p.warning },
    MiniDiffSignDelete = { fg = p.error },
    MiniDiffOverAdd = { bg = p.added },
    MiniDiffOverChange = { bg = p.removed_text },
    MiniDiffOverChangeBuf = { bg = p.added_text },
    MiniDiffOverContext = { bg = p.removed },
    MiniDiffOverContextBuf = { bg = p.added },
    MiniDiffOverDelete = { fg = p.error, bg = p.removed },
    TreesitterContext = { bg = p.cursorline },
    TreesitterContextLineNumber = { fg = p.faint, bg = p.cursorline },
    TreesitterContextBottom = { sp = p.faint, underline = true },
    FlashBackdrop = { fg = p.faint },
    FlashMatch = { link = 'Search' },
    FlashCurrent = { link = 'IncSearch' },
    FlashLabel = { fg = p.fill_ink, bg = p.fill, bold = true },
    NvimTreeNormal = { link = 'Normal' },
    NvimTreeNormalNC = { link = 'Normal' },
    NvimTreeCursorLine = { link = 'CursorLine' },
    NvimTreeRootFolder = { fg = p.strong, bold = true },
    NvimTreeFolderIcon = { link = 'Directory' },
    NvimTreeIndentMarker = { fg = p.guide },
    NvimTreeGitNewIcon = { fg = p.data },
    NvimTreeGitDirtyIcon = { fg = p.warning },
    NvimTreeGitDeletedIcon = { fg = p.error },
    NvimTreeGitStagedIcon = { fg = p.strong },
    NvimTreeGitRenamedIcon = { fg = p.warning },
    NvimTreeGitMergeIcon = { fg = p.keyword },
    NvimTreeModifiedIcon = { fg = p.warning },
    NvimTreeWindowPicker = { fg = p.fill_ink, bg = p.fill, bold = true },
  }

  for _, kind in ipairs({ 'function', 'method' }) do
    for _, modifier in ipairs({ 'declaration', 'definition' }) do
      groups['@lsp.typemod.' .. kind .. '.' .. modifier] = { link = 'Function' }
    end
  end

  -- Diagnostics are bold in their color, in the gutter, at the end of the
  -- line, and on the offending code.
  for severity, color in pairs({
    Error = p.error, Warn = p.warning, Info = p.info, Hint = p.info, Ok = p.data,
  }) do
    groups['Diagnostic' .. severity] = { fg = color, bold = true }
    groups['DiagnosticUnderline' .. severity] = { fg = color, bold = true }
  end

  return groups
end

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
