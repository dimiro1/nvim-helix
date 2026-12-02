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
---@return string[] lines
function M.ghostty(p)
  local lines = {
    '# Redshift: generated from lua/config/redshift.lua by `make extras`.',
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

function M.apply()
  local p = M.palette
  vim.o.termguicolors = true
  -- With colors_name still set, changing 'background' would reload the
  -- previous scheme over this one.
  vim.g.colors_name = nil
  vim.o.background = 'dark'
  vim.cmd('highlight clear')
  vim.g.colors_name = 'redshift'

  for group, attributes in pairs(M.highlights(p)) do
    vim.api.nvim_set_hl(0, group, attributes)
  end
  for i, color in ipairs(M.terminal(p)) do
    vim.g['terminal_color_' .. (i - 1)] = color
  end
end

return M
