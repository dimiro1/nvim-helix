-- Generated from fnl/config/themes/anysphere.fnl by make fennel. Edit the Fennel source.
--[[ "Palette copyright (c) 2024 Anysphere, MIT. See docs/anysphere-LICENSE." ]]
local palette = {canvas = "#181818", popup = "#1d1d1d", hover = "#2a282a", inactive = "#3c3b3c", border = "#383838", text = "#d6d6dd", comment = "#6d6d6d", muted = "#6b6b6b", alt = "#a6a6a6", line_number = "#535353", line_current = "#c2c2c2", selection = "#163761", search = "#7c511a", search_current = "#163764", red = "#f14c4c", green = "#a8cc7c", teal = "#83d6c5", cyan = "#82d2ce", gold = "#ebc88d", peach = "#efb080", blue = "#87c3ff", pink = "#e394dc", lavender = "#aaa0fa", property = "#aa9bf5", warning = "#ea7620", info = "#228df2", added = "#15ac91", changed = "#e5b95c", add_bg = "#25302e", add_refine = "#2c3c39", change_bg = "#322c21", change_refine = "#3f3625", delete_bg = "#331f1f", delete_refine = "#412222"}
local function highlights_1_(p)
  local groups = {}
  groups["Normal"] = {bg = p.canvas, fg = p.text}
  groups["NormalNC"] = {link = "Normal"}
  groups["MsgArea"] = {link = "Normal"}
  groups["NormalFloat"] = {bg = p.popup, fg = p.text}
  groups["FloatBorder"] = {bg = p.popup, fg = p.border}
  groups["FloatTitle"] = {bg = p.popup, bold = true, fg = p.teal}
  groups["FloatFooter"] = {bg = p.popup, fg = p.alt}
  groups["WinSeparator"] = {bg = p.canvas, fg = p.border}
  groups["EndOfBuffer"] = {fg = p.canvas}
  groups["NonText"] = {fg = p.line_number}
  groups["Whitespace"] = {fg = p.border}
  groups["SpecialKey"] = {link = "NonText"}
  groups["Conceal"] = {fg = p.comment}
  groups["Cursor"] = {bg = p.text, fg = p.canvas}
  groups["lCursor"] = {link = "Cursor"}
  groups["CursorIM"] = {link = "Cursor"}
  groups["TermCursor"] = {link = "Cursor"}
  groups["CursorLine"] = {bg = p.canvas}
  groups["CursorColumn"] = {link = "CursorLine"}
  groups["ColorColumn"] = {bg = p.popup}
  groups["LineNr"] = {bg = p.canvas, fg = p.line_number}
  groups["CursorLineNr"] = {bg = p.canvas, fg = p.line_current}
  groups["SignColumn"] = {bg = p.canvas}
  groups["CursorLineSign"] = {link = "SignColumn"}
  groups["FoldColumn"] = {link = "LineNr"}
  groups["Folded"] = {bg = p.popup, fg = p.alt}
  groups["StatusLine"] = {bg = p.popup, fg = p.text}
  groups["StatusLineNC"] = {bg = p.popup, fg = p.muted}
  groups["TabLine"] = {bg = p.canvas, fg = p.alt}
  groups["WinBar"] = {bg = p.canvas, fg = p.alt}
  groups["TabLineSel"] = {bg = p.canvas, bold = true, fg = p.text}
  groups["TabLineFill"] = {bg = p.canvas}
  groups["WinBarNC"] = {link = "WinBar"}
  groups["MsgSeparator"] = {link = "WinSeparator"}
  groups["Visual"] = {bg = p.selection, fg = p.text}
  groups["VisualNOS"] = {bg = p.inactive, fg = p.text}
  groups["Search"] = {bg = p.search, fg = p.text}
  groups["IncSearch"] = {bg = p.search_current, fg = p.text}
  groups["CurSearch"] = {link = "IncSearch"}
  groups["Substitute"] = {link = "IncSearch"}
  groups["MatchParen"] = {bg = p.selection, bold = true, fg = p.text}
  groups["Pmenu"] = {link = "NormalFloat"}
  groups["PmenuSel"] = {bg = p.selection, fg = p.text}
  groups["PmenuKind"] = {bg = p.popup, fg = p.blue}
  groups["PmenuKindSel"] = {bg = p.selection, fg = p.blue}
  groups["PmenuExtra"] = {bg = p.popup, fg = p.alt}
  groups["PmenuExtraSel"] = {bg = p.selection, fg = p.alt}
  groups["PmenuMatch"] = {bg = p.popup, bold = true, fg = p.teal}
  groups["PmenuMatchSel"] = {bg = p.selection, bold = true, fg = p.teal}
  groups["PmenuSbar"] = {bg = p.popup}
  groups["PmenuThumb"] = {bg = p.border}
  groups["PmenuBorder"] = {link = "FloatBorder"}
  groups["PmenuShadow"] = {bg = p.canvas}
  groups["PmenuShadowThrough"] = {bg = p.canvas}
  groups["WildMenu"] = {link = "PmenuSel"}
  groups["Directory"] = {fg = p.blue}
  groups["Title"] = {bold = true, fg = p.text}
  groups["Question"] = {fg = p.teal}
  groups["MoreMsg"] = {fg = p.teal}
  groups["ModeMsg"] = {fg = p.text}
  groups["ErrorMsg"] = {fg = p.red}
  groups["WarningMsg"] = {fg = p.warning}
  groups["Comment"] = {fg = p.comment, italic = true}
  groups["Constant"] = {fg = p.cyan}
  groups["Special"] = {fg = p.cyan}
  groups["String"] = {fg = p.pink}
  groups["Character"] = {link = "String"}
  groups["SpecialChar"] = {link = "String"}
  groups["Number"] = {fg = p.gold}
  groups["Boolean"] = {link = "Constant"}
  groups["Float"] = {link = "Number"}
  groups["Identifier"] = {fg = p.text}
  groups["Operator"] = {fg = p.text}
  groups["Delimiter"] = {fg = p.text}
  groups["Function"] = {fg = p.peach}
  groups["Statement"] = {fg = p.teal}
  groups["Keyword"] = {link = "Statement"}
  groups["PreProc"] = {fg = p.green}
  groups["Type"] = {fg = p.blue}
  groups["Underlined"] = {fg = p.info, underline = true}
  groups["Ignore"] = {fg = p.comment}
  groups["Error"] = {fg = p.red}
  groups["Todo"] = {bold = true, fg = p.red}
  groups["@variable"] = {link = "Identifier"}
  groups["@variable.parameter"] = {link = "Identifier"}
  groups["@variable.builtin"] = {link = "Special"}
  groups["@variable.member"] = {fg = p.property}
  groups["@property"] = {link = "@variable.member"}
  groups["@constant"] = {link = "Constant"}
  groups["@constant.macro"] = {link = "PreProc"}
  groups["@module"] = {fg = p.lavender}
  groups["@label"] = {link = "Statement"}
  groups["@string"] = {link = "String"}
  groups["@string.documentation"] = {link = "Comment"}
  groups["@string.regexp"] = {fg = p.text}
  groups["@string.escape"] = {fg = p.text}
  groups["@string.special.url"] = {link = "Underlined"}
  groups["@character"] = {link = "Character"}
  groups["@boolean"] = {link = "Boolean"}
  groups["@number"] = {link = "Number"}
  groups["@type"] = {link = "Type"}
  groups["@attribute"] = {link = "PreProc"}
  groups["@function"] = {link = "Function"}
  groups["@function.method"] = {link = "Function"}
  groups["@function.call"] = {fg = p.gold}
  groups["@function.method.call"] = {link = "@function.call"}
  groups["@function.builtin"] = {fg = p.cyan}
  groups["@function.macro"] = {link = "PreProc"}
  groups["@constructor"] = {link = "Type"}
  groups["@operator"] = {link = "Operator"}
  groups["@keyword"] = {link = "Keyword"}
  groups["@keyword.directive"] = {link = "PreProc"}
  groups["@punctuation"] = {link = "Delimiter"}
  groups["@comment"] = {link = "Comment"}
  groups["@comment.error"] = {fg = p.red}
  groups["@comment.warning"] = {fg = p.warning}
  groups["@comment.todo"] = {link = "Todo"}
  groups["@comment.note"] = {fg = p.info}
  groups["@markup.strong"] = {bold = true}
  groups["@markup.italic"] = {italic = true}
  groups["@markup.strikethrough"] = {strikethrough = true}
  groups["@markup.underline"] = {underline = true}
  groups["@markup.heading"] = {link = "Title"}
  groups["@markup.quote"] = {fg = p.alt}
  groups["@markup.math"] = {link = "Constant"}
  groups["@markup.link"] = {link = "Underlined"}
  groups["@markup.link.url"] = {link = "Underlined"}
  groups["@markup.link.label"] = {fg = p.info}
  groups["@markup.raw"] = {link = "String"}
  groups["@markup.list"] = {fg = p.alt}
  groups["@markup.list.checked"] = {fg = p.added}
  groups["@markup.list.unchecked"] = {fg = p.red}
  groups["@tag"] = {link = "Type"}
  groups["@tag.attribute"] = {link = "@property"}
  groups["@tag.delimiter"] = {link = "Delimiter"}
  groups["@lsp.type.function"] = {link = "@function.call"}
  groups["@lsp.type.method"] = {link = "@function.method.call"}
  groups["@lsp.type.variable"] = {link = "Identifier"}
  groups["@lsp.type.parameter"] = {link = "Identifier"}
  groups["@lsp.type.property"] = {link = "@property"}
  groups["@lsp.type.enumMember"] = {link = "Constant"}
  groups["@lsp.type.namespace"] = {link = "@module"}
  groups["@lsp.type.decorator"] = {link = "PreProc"}
  groups["@lsp.type.macro"] = {link = "PreProc"}
  groups["@lsp.type.modifier"] = {link = "Keyword"}
  groups["@lsp.type.regexp"] = {link = "@string.regexp"}
  groups["@lsp.typemod.function.declaration"] = {link = "Function"}
  groups["@lsp.typemod.function.definition"] = {link = "Function"}
  groups["@lsp.typemod.method.declaration"] = {link = "Function"}
  groups["@lsp.typemod.method.definition"] = {link = "Function"}
  groups["@lsp.typemod.function.defaultLibrary"] = {link = "@function.builtin"}
  groups["@lsp.typemod.method.defaultLibrary"] = {link = "@function.builtin"}
  groups["DiffAdd"] = {bg = p.add_bg}
  groups["DiffChange"] = {bg = p.change_bg}
  groups["DiffText"] = {bg = p.change_refine}
  groups["DiffDelete"] = {bg = p.delete_bg, fg = p.red}
  groups["Added"] = {fg = p.teal}
  groups["Changed"] = {fg = p.changed}
  groups["Removed"] = {fg = p.red}
  groups["@diff.plus"] = {link = "Added"}
  groups["diffAdded"] = {link = "Added"}
  groups["@diff.delta"] = {link = "Changed"}
  groups["diffChanged"] = {link = "Changed"}
  groups["@diff.minus"] = {link = "Removed"}
  groups["diffRemoved"] = {link = "Removed"}
  groups["LspReferenceText"] = {bg = p.hover}
  groups["LspReferenceRead"] = {link = "LspReferenceText"}
  groups["LspReferenceTarget"] = {link = "LspReferenceText"}
  groups["LspReferenceWrite"] = {bg = p.selection}
  groups["SnippetTabstop"] = {bg = p.selection}
  groups["LspSignatureActiveParameter"] = {bold = true, fg = p.peach}
  groups["LspInlayHint"] = {bg = p.popup, fg = p.comment}
  groups["FzfLuaNormal"] = {link = "NormalFloat"}
  groups["FzfLuaBorder"] = {link = "FloatBorder"}
  groups["FzfLuaTitle"] = {link = "FloatTitle"}
  groups["FzfLuaCursorLine"] = {link = "PmenuSel"}
  groups["FzfLuaPreviewCursorLine"] = {bg = p.hover}
  groups["FzfLuaDirPart"] = {fg = p.comment}
  groups["FzfLuaHeaderBind"] = {fg = p.blue}
  groups["FzfLuaHeaderText"] = {fg = p.alt}
  groups["FzfLuaPathColNr"] = {fg = p.gold}
  groups["FzfLuaPathLineNr"] = {fg = p.gold}
  groups["FzfLuaBufNr"] = {fg = p.gold}
  groups["FzfLuaLivePrompt"] = {fg = p.teal}
  groups["FzfLuaBufFlagCur"] = {fg = p.teal}
  groups["FzfLuaFzfPrompt"] = {fg = p.teal}
  groups["FzfLuaFzfPointer"] = {fg = p.teal}
  groups["FzfLuaLiveSym"] = {fg = p.pink}
  groups["FzfLuaBufFlagAlt"] = {fg = p.lavender}
  groups["FzfLuaTabTitle"] = {bold = true, fg = p.blue}
  groups["FzfLuaTabMarker"] = {bold = true, fg = p.teal}
  groups["FzfLuaFzfMatch"] = {bold = true, fg = p.teal}
  groups["WhichKeyGroup"] = {fg = p.lavender}
  groups["WhichKey"] = {fg = p.blue}
  groups["WhichKeySeparator"] = {fg = p.comment}
  groups["MiniIndentscopeSymbol"] = {fg = p.border}
  groups["MiniDiffSignAdd"] = {fg = p.added}
  groups["MiniDiffSignChange"] = {fg = p.changed}
  groups["MiniDiffSignDelete"] = {fg = p.red}
  groups["MiniDiffOverAdd"] = {bg = p.add_bg}
  groups["MiniDiffOverContextBuf"] = {bg = p.add_bg}
  groups["MiniDiffOverChange"] = {bg = p.delete_refine}
  groups["MiniDiffOverChangeBuf"] = {bg = p.add_refine}
  groups["MiniDiffOverContext"] = {bg = p.delete_bg}
  groups["MiniDiffOverDelete"] = {bg = p.delete_bg, fg = p.red}
  groups["TreesitterContext"] = {bg = p.popup}
  groups["TreesitterContextLineNumber"] = {bg = p.popup, fg = p.line_number}
  groups["TreesitterContextBottom"] = {sp = p.border, underline = true}
  groups["FlashBackdrop"] = {fg = p.comment}
  groups["FlashMatch"] = {link = "Search"}
  groups["FlashCurrent"] = {link = "IncSearch"}
  groups["FlashLabel"] = {bg = p.pink, bold = true, fg = p.canvas}
  groups["DiagnosticError"] = {fg = p.red}
  groups["DiagnosticWarn"] = {fg = p.warning}
  groups["DiagnosticInfo"] = {fg = p.info}
  groups["DiagnosticHint"] = {fg = p.teal}
  groups["DiagnosticOk"] = {fg = p.added}
  groups["DiagnosticUnderlineError"] = {sp = p.red, undercurl = true}
  groups["SpellBad"] = {sp = p.red, undercurl = true}
  groups["DiagnosticUnderlineWarn"] = {sp = p.warning, undercurl = true}
  groups["SpellCap"] = {sp = p.warning, undercurl = true}
  groups["DiagnosticUnderlineInfo"] = {sp = p.info, undercurl = true}
  groups["SpellLocal"] = {sp = p.info, undercurl = true}
  groups["DiagnosticUnderlineHint"] = {sp = p.teal, undercurl = true}
  groups["DiagnosticUnderlineOk"] = {sp = p.added, undercurl = true}
  groups["SpellRare"] = {sp = p.lavender, undercurl = true}
  groups["DiagnosticDeprecated"] = {fg = p.comment, strikethrough = true}
  groups["DiagnosticUnnecessary"] = {fg = p.comment}
  return groups
end
local function _2_(p)
  return {p.canvas, p.red, p.green, p.gold, p.blue, p.pink, p.cyan, p.text, p.comment, p.red, p.teal, p.peach, p.info, p.lavender, p.teal, p.text}
end
return require("config.themes.core").define({background = "dark", highlights = highlights_1_, name = "anysphere", palette = palette, terminal = _2_})
