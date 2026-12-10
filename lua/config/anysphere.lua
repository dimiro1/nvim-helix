-- Port of ~/.emacs.d/themes/anysphere-theme.el, including its blended diffs.
-- Palette copyright (c) 2024 Anysphere, MIT; see docs/anysphere-LICENSE.
local M = {}

local p = {
  bg = '#181818',
  popup = '#1d1d1d',
  hover = '#2a282a',
  inactive = '#3c3b3c',
  border = '#383838',
  fg = '#d6d6dd',
  comment = '#6d6d6d',
  muted = '#6b6b6b',
  alt = '#a6a6a6',
  line_number = '#535353',
  line_current = '#c2c2c2',
  selection = '#163761',
  search = '#7c511a',
  search_current = '#163764',
  red = '#f14c4c',
  green = '#a8cc7c',
  teal = '#83d6c5',
  cyan = '#82d2ce',
  gold = '#ebc88d',
  peach = '#efb080',
  blue = '#87c3ff',
  pink = '#e394dc',
  lavender = '#aaa0fa',
  property = '#aa9bf5',
  warning = '#ea7620',
  info = '#228df2',
  added = '#15ac91',
  changed = '#e5b95c',
  add_bg = '#25302e',
  add_refine = '#2c3c39',
  change_bg = '#322c21',
  change_refine = '#3f3625',
  delete_bg = '#331f1f',
  delete_refine = '#412222',
}

function M.apply()
  vim.o.termguicolors = true
  vim.o.background = 'dark'
  vim.cmd('highlight clear')
  vim.g.colors_name = 'anysphere'

  local groups = {
    -- Flat editor and tabs, as in the Emacs theme.
    Normal = { fg = p.fg, bg = p.bg },
    NormalNC = { link = 'Normal' },
    NormalFloat = { fg = p.fg, bg = p.popup },
    FloatBorder = { fg = p.border, bg = p.popup },
    FloatTitle = { fg = p.teal, bg = p.popup, bold = true },
    FloatFooter = { fg = p.alt, bg = p.popup },
    WinSeparator = { fg = p.border, bg = p.bg },
    EndOfBuffer = { fg = p.bg },
    NonText = { fg = p.line_number },
    Whitespace = { fg = p.border },
    SpecialKey = { link = 'NonText' },
    Conceal = { fg = p.comment },
    Cursor = { fg = p.bg, bg = p.fg },
    lCursor = { link = 'Cursor' },
    CursorIM = { link = 'Cursor' },
    TermCursor = { link = 'Cursor' },
    CursorLine = { bg = p.bg },
    CursorColumn = { link = 'CursorLine' },
    ColorColumn = { bg = p.popup },
    LineNr = { fg = p.line_number, bg = p.bg },
    CursorLineNr = { fg = p.line_current, bg = p.bg },
    SignColumn = { bg = p.bg },
    CursorLineSign = { link = 'SignColumn' },
    FoldColumn = { link = 'LineNr' },
    Folded = { fg = p.alt, bg = p.popup },
    -- A faint band rather than flat: stacked splits need some edge, and the
    -- bars are the only horizontal one.
    StatusLine = { fg = p.fg, bg = p.popup },
    StatusLineNC = { fg = p.muted, bg = p.popup },
    TabLine = { fg = p.alt, bg = p.bg },
    TabLineSel = { fg = p.fg, bg = p.bg, bold = true },
    TabLineFill = { bg = p.bg },
    WinBar = { fg = p.alt, bg = p.bg },
    WinBarNC = { link = 'WinBar' },
    MsgArea = { link = 'Normal' },
    MsgSeparator = { link = 'WinSeparator' },
    Visual = { fg = p.fg, bg = p.selection },
    VisualNOS = { fg = p.fg, bg = p.inactive },
    Search = { fg = p.fg, bg = p.search },
    IncSearch = { fg = p.fg, bg = p.search_current },
    CurSearch = { link = 'IncSearch' },
    Substitute = { link = 'IncSearch' },
    MatchParen = { fg = p.fg, bg = p.selection, bold = true },
    Pmenu = { link = 'NormalFloat' },
    PmenuSel = { fg = p.fg, bg = p.selection },
    PmenuKind = { fg = p.blue, bg = p.popup },
    PmenuKindSel = { fg = p.blue, bg = p.selection },
    PmenuExtra = { fg = p.alt, bg = p.popup },
    PmenuExtraSel = { fg = p.alt, bg = p.selection },
    PmenuMatch = { fg = p.teal, bg = p.popup, bold = true },
    PmenuMatchSel = { fg = p.teal, bg = p.selection, bold = true },
    PmenuSbar = { bg = p.popup },
    PmenuThumb = { bg = p.border },
    PmenuBorder = { link = 'FloatBorder' },
    PmenuShadow = { bg = p.bg },
    PmenuShadowThrough = { bg = p.bg },
    WildMenu = { link = 'PmenuSel' },
    Directory = { fg = p.blue },
    Title = { fg = p.fg, bold = true },
    Question = { fg = p.teal },
    MoreMsg = { fg = p.teal },
    ModeMsg = { fg = p.fg },
    ErrorMsg = { fg = p.red },
    WarningMsg = { fg = p.warning },

    -- Legacy syntax also supplies the statusline's mode badge accents.
    Comment = { fg = p.comment, italic = true },
    Constant = { fg = p.cyan },
    String = { fg = p.pink },
    Character = { link = 'String' },
    Number = { fg = p.gold },
    Boolean = { link = 'Constant' },
    Float = { link = 'Number' },
    Identifier = { fg = p.fg },
    Function = { fg = p.peach },
    Statement = { fg = p.teal },
    Operator = { fg = p.fg },
    Keyword = { link = 'Statement' },
    PreProc = { fg = p.green },
    Type = { fg = p.blue },
    Special = { fg = p.cyan },
    SpecialChar = { link = 'String' },
    Delimiter = { fg = p.fg },
    Underlined = { fg = p.info, underline = true },
    Ignore = { fg = p.comment },
    Error = { fg = p.red },
    Todo = { fg = p.red, bold = true },

    -- Tree-sitter distinguishes peach declarations from gold calls.
    ['@variable'] = { link = 'Identifier' },
    ['@variable.builtin'] = { link = 'Special' },
    ['@variable.parameter'] = { link = 'Identifier' },
    ['@variable.member'] = { fg = p.property },
    ['@property'] = { link = '@variable.member' },
    ['@constant'] = { link = 'Constant' },
    ['@constant.macro'] = { link = 'PreProc' },
    ['@module'] = { fg = p.lavender },
    ['@label'] = { link = 'Statement' },
    ['@string'] = { link = 'String' },
    ['@string.documentation'] = { link = 'Comment' },
    ['@string.regexp'] = { fg = p.fg },
    ['@string.escape'] = { fg = p.fg },
    ['@string.special.url'] = { link = 'Underlined' },
    ['@character'] = { link = 'Character' },
    ['@boolean'] = { link = 'Boolean' },
    ['@number'] = { link = 'Number' },
    ['@type'] = { link = 'Type' },
    ['@attribute'] = { link = 'PreProc' },
    ['@function'] = { link = 'Function' },
    ['@function.call'] = { fg = p.gold },
    ['@function.method'] = { link = 'Function' },
    ['@function.method.call'] = { link = '@function.call' },
    ['@function.builtin'] = { fg = p.cyan },
    ['@function.macro'] = { link = 'PreProc' },
    ['@constructor'] = { link = 'Type' },
    ['@operator'] = { link = 'Operator' },
    ['@keyword'] = { link = 'Keyword' },
    ['@keyword.directive'] = { link = 'PreProc' },
    ['@punctuation'] = { link = 'Delimiter' },
    ['@comment'] = { link = 'Comment' },
    ['@comment.error'] = { fg = p.red },
    ['@comment.warning'] = { fg = p.warning },
    ['@comment.todo'] = { link = 'Todo' },
    ['@comment.note'] = { fg = p.info },
    ['@markup.strong'] = { bold = true },
    ['@markup.italic'] = { italic = true },
    ['@markup.strikethrough'] = { strikethrough = true },
    ['@markup.underline'] = { underline = true },
    ['@markup.heading'] = { link = 'Title' },
    ['@markup.quote'] = { fg = p.alt },
    ['@markup.math'] = { link = 'Constant' },
    ['@markup.link'] = { link = 'Underlined' },
    ['@markup.link.label'] = { fg = p.info },
    ['@markup.link.url'] = { link = 'Underlined' },
    ['@markup.raw'] = { link = 'String' },
    ['@markup.list'] = { fg = p.alt },
    ['@markup.list.checked'] = { fg = p.added },
    ['@markup.list.unchecked'] = { fg = p.red },
    ['@tag'] = { link = 'Type' },
    ['@tag.attribute'] = { link = '@property' },
    ['@tag.delimiter'] = { link = 'Delimiter' },

    -- LSP semantic tokens take precedence over Tree-sitter. Declaration
    -- modifiers restore peach without turning references/calls peach too.
    ['@lsp.type.function'] = { link = '@function.call' },
    ['@lsp.type.method'] = { link = '@function.method.call' },
    ['@lsp.type.variable'] = { link = 'Identifier' },
    ['@lsp.type.parameter'] = { link = 'Identifier' },
    ['@lsp.type.property'] = { link = '@property' },
    ['@lsp.type.enumMember'] = { link = 'Constant' },
    ['@lsp.type.namespace'] = { link = '@module' },
    ['@lsp.type.decorator'] = { link = 'PreProc' },
    ['@lsp.type.macro'] = { link = 'PreProc' },
    ['@lsp.type.modifier'] = { link = 'Keyword' },
    ['@lsp.type.regexp'] = { link = '@string.regexp' },

    DiffAdd = { bg = p.add_bg },
    DiffChange = { bg = p.change_bg },
    DiffText = { bg = p.change_refine },
    DiffDelete = { fg = p.red, bg = p.delete_bg },
    Added = { fg = p.teal },
    Changed = { fg = p.changed },
    Removed = { fg = p.red },
    ['@diff.plus'] = { link = 'Added' },
    ['@diff.delta'] = { link = 'Changed' },
    ['@diff.minus'] = { link = 'Removed' },
    diffAdded = { link = 'Added' },
    diffChanged = { link = 'Changed' },
    diffRemoved = { link = 'Removed' },
    LspReferenceText = { bg = p.hover },
    LspReferenceRead = { link = 'LspReferenceText' },
    LspReferenceWrite = { bg = p.selection },
    LspReferenceTarget = { link = 'LspReferenceText' },
    LspSignatureActiveParameter = { fg = p.peach, bold = true },
    LspInlayHint = { fg = p.comment, bg = p.popup },
    SnippetTabstop = { bg = p.selection },

    -- Existing plugins inherit the same surfaces and semantic accents.
    FzfLuaNormal = { link = 'NormalFloat' },
    FzfLuaBorder = { link = 'FloatBorder' },
    FzfLuaTitle = { link = 'FloatTitle' },
    FzfLuaCursorLine = { link = 'PmenuSel' },
    FzfLuaPreviewCursorLine = { bg = p.hover },
    FzfLuaDirPart = { fg = p.comment },
    FzfLuaHeaderBind = { fg = p.blue },
    FzfLuaHeaderText = { fg = p.alt },
    FzfLuaPathColNr = { fg = p.gold },
    FzfLuaPathLineNr = { fg = p.gold },
    FzfLuaLivePrompt = { fg = p.teal },
    FzfLuaLiveSym = { fg = p.pink },
    FzfLuaBufNr = { fg = p.gold },
    FzfLuaBufFlagCur = { fg = p.teal },
    FzfLuaBufFlagAlt = { fg = p.lavender },
    FzfLuaTabTitle = { fg = p.blue, bold = true },
    FzfLuaTabMarker = { fg = p.teal, bold = true },
    FzfLuaFzfMatch = { fg = p.teal, bold = true },
    FzfLuaFzfPrompt = { fg = p.teal },
    FzfLuaFzfPointer = { fg = p.teal },
    WhichKeyGroup = { fg = p.lavender },
    WhichKey = { fg = p.blue },
    WhichKeySeparator = { fg = p.comment },
    MiniIndentscopeSymbol = { fg = p.border },
    MiniDiffSignAdd = { fg = p.added },
    MiniDiffSignChange = { fg = p.changed },
    MiniDiffSignDelete = { fg = p.red },
    MiniDiffOverAdd = { bg = p.add_bg },
    MiniDiffOverChange = { bg = p.delete_refine },
    MiniDiffOverChangeBuf = { bg = p.add_refine },
    MiniDiffOverContext = { bg = p.delete_bg },
    MiniDiffOverContextBuf = { bg = p.add_bg },
    MiniDiffOverDelete = { fg = p.red, bg = p.delete_bg },
    TreesitterContext = { bg = p.popup },
    TreesitterContextLineNumber = { fg = p.line_number, bg = p.popup },
    TreesitterContextBottom = { sp = p.border, underline = true },
    FlashBackdrop = { fg = p.comment },
    FlashMatch = { link = 'Search' },
    FlashCurrent = { link = 'IncSearch' },
    FlashLabel = { fg = p.bg, bg = p.pink, bold = true },
  }

  for _, kind in ipairs({ 'function', 'method' }) do
    for _, modifier in ipairs({ 'declaration', 'definition' }) do
      groups['@lsp.typemod.' .. kind .. '.' .. modifier] = { link = 'Function' }
    end
    groups['@lsp.typemod.' .. kind .. '.defaultLibrary'] = { link = '@function.builtin' }
  end

  for severity, color in pairs({
    Error = p.red, Warn = p.warning, Info = p.info, Hint = p.teal, Ok = p.added,
  }) do
    groups['Diagnostic' .. severity] = { fg = color }
    groups['DiagnosticUnderline' .. severity] = { sp = color, undercurl = true }
  end
  groups.SpellBad = { sp = p.red, undercurl = true }
  groups.SpellCap = { sp = p.warning, undercurl = true }
  groups.SpellLocal = { sp = p.info, undercurl = true }
  groups.SpellRare = { sp = p.lavender, undercurl = true }
  groups.DiagnosticDeprecated = { fg = p.comment, strikethrough = true }
  groups.DiagnosticUnnecessary = { fg = p.comment }

  for name, attributes in pairs(groups) do
    vim.api.nvim_set_hl(0, name, attributes)
  end

  -- Terminal buffers use the same named accents instead of the terminal's
  -- unrelated ANSI palette. Indexing is zero-based, as Neovim expects.
  local terminal = {
    p.bg, p.red, p.green, p.gold, p.blue, p.pink, p.cyan, p.fg,
    p.comment, p.red, p.teal, p.peach, p.info, p.lavender, p.teal, p.fg,
  }
  for i, color in ipairs(terminal) do
    vim.g['terminal_color_' .. (i - 1)] = color
  end
end

return M
