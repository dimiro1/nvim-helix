-- Generated from fnl/config/redshift_highlights.fnl by make fennel. Edit the Fennel source.
local function redshift(p)
  local groups = {}
  groups["Normal"] = {bg = p.canvas, fg = p.text}
  groups["NormalNC"] = {link = "Normal"}
  groups["NormalFloat"] = {bg = p.panel, fg = p.text}
  groups["FloatBorder"] = {bg = p.panel, fg = p.faint}
  groups["FloatTitle"] = {bg = p.panel, bold = true, fg = p.strong}
  groups["FloatFooter"] = {bg = p.panel, fg = p.comment}
  groups["WinSeparator"] = {bg = p.canvas, fg = "#484b5d"}
  groups["EndOfBuffer"] = {fg = p.canvas}
  groups["NonText"] = {fg = p.faint}
  groups["Whitespace"] = {fg = p.faint}
  groups["LineNr"] = {fg = p.faint}
  groups["FoldColumn"] = {fg = p.faint}
  groups["SpecialKey"] = {link = "NonText"}
  groups["Conceal"] = {fg = p.comment}
  groups["Cursor"] = {bg = p.fill, fg = p.fill_ink}
  groups["lCursor"] = {link = "Cursor"}
  groups["CursorIM"] = {link = "Cursor"}
  groups["TermCursor"] = {link = "Cursor"}
  groups["CursorLine"] = {bg = p.cursorline}
  groups["ColorColumn"] = {bg = p.cursorline}
  groups["CursorColumn"] = {link = "CursorLine"}
  groups["CursorLineNr"] = {fg = p.strong}
  groups["SignColumn"] = {}
  groups["CursorLineSign"] = {link = "SignColumn"}
  groups["Folded"] = {bg = p.cursorline, fg = p.comment}
  groups["StatusLine"] = {bg = p.panel, fg = p.text}
  groups["StatusLineNC"] = {bg = p.panel, fg = p.comment}
  groups["TabLine"] = {bg = p.panel, fg = p.comment}
  groups["TabLineSel"] = {bg = p.canvas, bold = true, fg = p.strong}
  groups["TabLineFill"] = {bg = p.panel}
  groups["WinBar"] = {bg = p.canvas, fg = p.text}
  groups["WinBarNC"] = {bg = p.canvas, fg = p.comment}
  groups["Visual"] = {bg = p.selection}
  groups["QuickFixLine"] = {bg = p.selection}
  groups["VisualNOS"] = {link = "Visual"}
  groups["Search"] = {bg = p.selection, fg = p.strong}
  groups["IncSearch"] = {bg = p.fill, bold = true, fg = p.fill_ink}
  groups["CurSearch"] = {link = "IncSearch"}
  groups["Substitute"] = {link = "IncSearch"}
  groups["MatchParen"] = {bold = true, fg = p.strong}
  groups["Pmenu"] = {bg = p.panel, fg = p.text}
  groups["PmenuSel"] = {bg = p.selection, bold = true, fg = p.strong}
  groups["PmenuKind"] = {bg = p.panel, fg = p.comment}
  groups["PmenuExtra"] = {bg = p.panel, fg = p.comment}
  groups["PmenuKindSel"] = {bg = p.selection, fg = p.comment}
  groups["PmenuExtraSel"] = {bg = p.selection, fg = p.comment}
  groups["PmenuMatch"] = {bg = p.panel, bold = true, fg = p.keyword}
  groups["PmenuMatchSel"] = {bg = p.selection, bold = true, fg = p.keyword}
  groups["PmenuSbar"] = {bg = p.panel}
  groups["PmenuThumb"] = {bg = p.faint}
  groups["PmenuBorder"] = {link = "FloatBorder"}
  groups["WildMenu"] = {link = "PmenuSel"}
  groups["Directory"] = {fg = p.strong}
  groups["Question"] = {fg = p.strong}
  groups["Title"] = {bold = true, fg = p.strong}
  groups["ModeMsg"] = {bold = true, fg = p.strong}
  groups["MoreMsg"] = {fg = p.info}
  groups["ErrorMsg"] = {fg = p.error}
  groups["WarningMsg"] = {fg = p.warning}
  groups["Comment"] = {fg = p.comment}
  groups["Constant"] = {fg = p.data}
  groups["String"] = {fg = p.data}
  groups["Character"] = {link = "String"}
  groups["Number"] = {link = "Constant"}
  groups["Boolean"] = {link = "Constant"}
  groups["Float"] = {link = "Number"}
  groups["Identifier"] = {fg = p.text}
  groups["Special"] = {fg = p.text}
  groups["Function"] = {fg = p.strong}
  groups["Type"] = {fg = p.strong}
  groups["Statement"] = {fg = p.keyword}
  groups["Operator"] = {fg = p.keyword}
  groups["PreProc"] = {fg = p.keyword}
  groups["SpecialChar"] = {fg = p.keyword}
  groups["Keyword"] = {link = "Statement"}
  groups["Delimiter"] = {fg = p.dim}
  groups["Underlined"] = {underline = true}
  groups["Ignore"] = {fg = p.faint}
  groups["Error"] = {fg = p.error}
  groups["Todo"] = {bold = true, fg = p.keyword}
  groups["@variable"] = {fg = p.text}
  groups["@module"] = {fg = p.text}
  groups["@attribute"] = {fg = p.text}
  groups["@function.call"] = {fg = p.text}
  groups["@variable.builtin"] = {link = "@variable"}
  groups["@variable.parameter"] = {link = "@variable"}
  groups["@variable.member"] = {link = "@variable"}
  groups["@property"] = {link = "@variable.member"}
  groups["@constant"] = {link = "Constant"}
  groups["@constant.builtin"] = {link = "Constant"}
  groups["@constant.macro"] = {link = "Constant"}
  groups["@label"] = {fg = p.strong}
  groups["@constructor"] = {fg = p.strong}
  groups["@string"] = {link = "String"}
  groups["@string.documentation"] = {link = "String"}
  groups["@string.regexp"] = {link = "String"}
  groups["@string.escape"] = {link = "SpecialChar"}
  groups["@string.special.url"] = {link = "Underlined"}
  groups["@markup.link.url"] = {link = "Underlined"}
  groups["@character"] = {link = "Character"}
  groups["@boolean"] = {link = "Boolean"}
  groups["@number"] = {link = "Number"}
  groups["@type"] = {link = "Type"}
  groups["@type.builtin"] = {link = "Type"}
  groups["@function"] = {link = "Function"}
  groups["@function.method"] = {link = "Function"}
  groups["@function.macro"] = {link = "Function"}
  groups["@function.method.call"] = {link = "@function.call"}
  groups["@function.builtin"] = {link = "@function.call"}
  groups["@constructor.lua"] = {link = "@punctuation.bracket"}
  groups["@tag.delimiter"] = {link = "@punctuation.bracket"}
  groups["@operator"] = {link = "Operator"}
  groups["@keyword"] = {link = "Keyword"}
  groups["@keyword.directive"] = {link = "PreProc"}
  groups["@punctuation"] = {fg = p.dim}
  groups["@punctuation.bracket"] = {link = "@punctuation"}
  groups["@punctuation.special"] = {link = "@punctuation"}
  groups["@punctuation.delimiter"] = {link = "Delimiter"}
  groups["@comment"] = {link = "Comment"}
  groups["@comment.documentation"] = {link = "Comment"}
  groups["@comment.error"] = {bold = true, fg = p.error}
  groups["@comment.warning"] = {bold = true, fg = p.warning}
  groups["@comment.todo"] = {link = "Todo"}
  groups["@comment.note"] = {bold = true, fg = p.info}
  groups["@markup.strong"] = {bold = true}
  groups["@markup.italic"] = {italic = true}
  groups["@markup.strikethrough"] = {strikethrough = true}
  groups["@markup.underline"] = {underline = true}
  groups["@markup.heading"] = {link = "Title"}
  groups["@markup.quote"] = {fg = p.comment}
  groups["@markup.math"] = {fg = p.data}
  groups["@markup.raw"] = {fg = p.data}
  groups["@markup.link"] = {}
  groups["@markup.link.label"] = {underdotted = true}
  groups["@markup.list"] = {fg = p.keyword}
  groups["@tag"] = {fg = p.keyword}
  groups["@tag.attribute"] = {link = "@attribute"}
  groups["@lsp.type.function"] = {link = "@function.call"}
  groups["@lsp.type.method"] = {link = "@function.method.call"}
  groups["@lsp.type.variable"] = {link = "@variable"}
  groups["@lsp.type.parameter"] = {link = "@variable.parameter"}
  groups["@lsp.type.property"] = {link = "@property"}
  groups["@lsp.type.enumMember"] = {link = "Constant"}
  groups["@lsp.type.namespace"] = {link = "@module"}
  groups["@lsp.type.decorator"] = {link = "@attribute"}
  groups["@lsp.type.macro"] = {link = "@function.macro"}
  groups["@lsp.type.modifier"] = {link = "Keyword"}
  groups["@lsp.type.regexp"] = {link = "@string.regexp"}
  groups["@lsp.typemod.function.declaration"] = {link = "Function"}
  groups["@lsp.typemod.function.definition"] = {link = "Function"}
  groups["@lsp.typemod.method.declaration"] = {link = "Function"}
  groups["@lsp.typemod.method.definition"] = {link = "Function"}
  groups["DiffAdd"] = {bg = p.added}
  groups["DiffChange"] = {bg = p.changed}
  groups["DiffText"] = {bg = p.changed_text}
  groups["DiffTextAdd"] = {bg = p.added_text}
  groups["DiffDelete"] = {bg = p.removed, fg = p.error}
  groups["diffRemoved"] = {bg = p.removed, fg = p.error}
  groups["Added"] = {fg = p.data}
  groups["Changed"] = {fg = p.warning}
  groups["Removed"] = {fg = p.error}
  groups["diffAdded"] = {bg = p.added, fg = p.data}
  groups["diffChanged"] = {bg = p.changed, fg = p.warning}
  groups["@diff.plus"] = {link = "diffAdded"}
  groups["@diff.delta"] = {link = "diffChanged"}
  groups["@diff.minus"] = {link = "diffRemoved"}
  groups["diffLine"] = {bg = p.cursorline, fg = p.comment}
  groups["diffSubname"] = {link = "diffLine"}
  groups["diffFile"] = {bold = true, fg = p.strong}
  groups["diffIndexLine"] = {link = "diffFile"}
  groups["diffNewFile"] = {link = "diffFile"}
  groups["diffOldFile"] = {link = "diffFile"}
  groups["LspReferenceText"] = {bg = p.panel}
  groups["SnippetTabstop"] = {bg = p.panel}
  groups["LspReferenceRead"] = {link = "LspReferenceText"}
  groups["LspReferenceWrite"] = {link = "LspReferenceText"}
  groups["LspReferenceTarget"] = {link = "LspReferenceText"}
  groups["LspSignatureActiveParameter"] = {bold = true, fg = p.strong}
  groups["LspInlayHint"] = {fg = p.faint, underdotted = true}
  groups["AnnotateNote"] = {fg = p.note}
  groups["AnnotateOverview"] = {bold = true, fg = p.note}
  groups["AnnotateStale"] = {fg = p.faint}
  groups["SpellBad"] = {sp = p.error, undercurl = true}
  groups["SpellCap"] = {sp = p.warning, undercurl = true}
  groups["SpellLocal"] = {sp = p.info, undercurl = true}
  groups["SpellRare"] = {sp = p.info, undercurl = true}
  groups["DiagnosticDeprecated"] = {strikethrough = true}
  groups["DiagnosticUnnecessary"] = {fg = p.comment}
  groups["FzfLuaNormal"] = {link = "NormalFloat"}
  groups["FzfLuaBorder"] = {link = "FloatBorder"}
  groups["FzfLuaTitle"] = {link = "FloatTitle"}
  groups["FzfLuaCursorLine"] = {bg = p.selection, fg = p.strong}
  groups["FzfLuaPreviewCursorLine"] = {link = "CursorLine"}
  groups["FzfLuaDirPart"] = {fg = p.comment}
  groups["FzfLuaHeaderText"] = {fg = p.comment}
  groups["FzfLuaPathColNr"] = {fg = p.comment}
  groups["FzfLuaPathLineNr"] = {fg = p.comment}
  groups["FzfLuaBufNr"] = {fg = p.comment}
  groups["FzfLuaHeaderBind"] = {fg = p.keyword}
  groups["FzfLuaBufFlagCur"] = {fg = p.keyword}
  groups["FzfLuaFzfPointer"] = {fg = p.keyword}
  groups["FzfLuaLivePrompt"] = {fg = p.strong}
  groups["FzfLuaFzfPrompt"] = {fg = p.strong}
  groups["FzfLuaLiveSym"] = {bold = true, fg = p.keyword}
  groups["FzfLuaTabMarker"] = {bold = true, fg = p.keyword}
  groups["FzfLuaFzfMatch"] = {bold = true, fg = p.keyword}
  groups["FzfLuaBufFlagAlt"] = {fg = p.data}
  groups["FzfLuaTabTitle"] = {bold = true, fg = p.strong}
  groups["WhichKey"] = {bold = true, fg = p.keyword}
  groups["WhichKeyGroup"] = {fg = p.data}
  groups["WhichKeyDesc"] = {fg = p.text}
  groups["WhichKeySeparator"] = {fg = p.dim}
  groups["MiniIndentscopeSymbol"] = {fg = p.guide}
  groups["MiniDiffSignAdd"] = {fg = p.data}
  groups["MiniDiffSignChange"] = {fg = p.warning}
  groups["MiniDiffSignDelete"] = {fg = p.error}
  groups["MiniDiffOverAdd"] = {bg = p.added}
  groups["MiniDiffOverContextBuf"] = {bg = p.added}
  groups["MiniDiffOverChange"] = {bg = p.removed_text}
  groups["MiniDiffOverChangeBuf"] = {bg = p.added_text}
  groups["MiniDiffOverContext"] = {bg = p.removed}
  groups["MiniDiffOverDelete"] = {bg = p.removed, fg = p.error}
  groups["TreesitterContext"] = {bg = p.cursorline}
  groups["TreesitterContextLineNumber"] = {bg = p.cursorline, fg = p.faint}
  groups["TreesitterContextBottom"] = {sp = p.faint, underline = true}
  groups["FlashBackdrop"] = {fg = p.faint}
  groups["FlashMatch"] = {link = "Search"}
  groups["FlashCurrent"] = {link = "IncSearch"}
  groups["FlashLabel"] = {bg = p.fill, bold = true, fg = p.fill_ink}
  groups["DiagnosticError"] = {bold = true, fg = p.error}
  groups["DiagnosticUnderlineError"] = {bold = true, fg = p.error}
  groups["DiagnosticWarn"] = {bold = true, fg = p.warning}
  groups["DiagnosticUnderlineWarn"] = {bold = true, fg = p.warning}
  groups["DiagnosticInfo"] = {bold = true, fg = p.info}
  groups["DiagnosticUnderlineInfo"] = {bold = true, fg = p.info}
  groups["DiagnosticHint"] = {bold = true, fg = p.info}
  groups["DiagnosticUnderlineHint"] = {bold = true, fg = p.info}
  groups["DiagnosticOk"] = {bold = true, fg = p.data}
  groups["DiagnosticUnderlineOk"] = {bold = true, fg = p.data}
  return groups
end
return redshift
