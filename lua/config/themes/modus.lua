-- Generated from fnl/config/themes/modus.fnl by make fennel. Edit the Fennel source.
--[[ "Port of Protesilaos Stavrou's Modus and Standard themes.
Copyright (C) 2019-2026 Free Software Foundation, Inc. GPL-3.0-or-later.
See docs/modus-LICENSE." ]]
local function highlights_1_(p)
  local groups = {}
  groups["Normal"] = {bg = p.bg_main, fg = p.fg_main}
  groups["NormalNC"] = {link = "Normal"}
  groups["NormalFloat"] = {bg = p.bg_popup, fg = p.fg_main}
  groups["FloatBorder"] = {bg = p.bg_popup, fg = p.border}
  groups["FloatTitle"] = {bg = p.bg_popup, bold = true, fg = p.fg_prompt}
  groups["FloatFooter"] = {bg = p.bg_popup, fg = p.fg_dim}
  groups["WinSeparator"] = {bg = p.bg_main, fg = p.border}
  groups["EndOfBuffer"] = {fg = p.bg_main}
  groups["NonText"] = {fg = p.fg_dim}
  groups["Conceal"] = {fg = p.fg_dim}
  groups["FoldColumn"] = {fg = p.fg_dim}
  groups["Whitespace"] = {fg = p.fg_space}
  groups["SpecialKey"] = {link = "NonText"}
  groups["Cursor"] = {bg = p.cursor, fg = p.bg_main}
  groups["lCursor"] = {link = "Cursor"}
  groups["CursorIM"] = {link = "Cursor"}
  groups["TermCursor"] = {link = "Cursor"}
  groups["CursorLine"] = {bg = p.bg_hl_line}
  groups["CursorColumn"] = {link = "CursorLine"}
  groups["ColorColumn"] = {bg = p.bg_dim}
  groups["LineNr"] = {fg = p.fg_line_number_inactive}
  groups["CursorLineNr"] = {bold = true, fg = p.fg_line_number_active}
  groups["SignColumn"] = {}
  groups["CursorLineSign"] = {link = "SignColumn"}
  groups["Folded"] = {bg = p.bg_dim, fg = p.fg_dim}
  groups["StatusLine"] = {bg = p.bg_mode_line_active, fg = p.fg_mode_line_active}
  groups["StatusLineNC"] = {bg = p.bg_mode_line_inactive, fg = p.fg_mode_line_inactive}
  groups["TabLine"] = {bg = p.bg_tab_other, fg = p.fg_dim}
  groups["TabLineSel"] = {bg = p.bg_tab_current, bold = true, fg = p.fg_main}
  groups["TabLineFill"] = {bg = p.bg_tab_bar}
  groups["WinBar"] = {bg = p.bg_dim, fg = p.fg_main}
  groups["WinBarNC"] = {bg = p.bg_dim, fg = p.fg_dim}
  groups["Visual"] = {bg = p.bg_region, fg = p.fg_region}
  groups["VisualNOS"] = {bg = p.bg_hover_secondary}
  groups["Search"] = {bg = p.bg_search_lazy, fg = p.fg_search_lazy}
  groups["IncSearch"] = {bg = p.bg_search_current, fg = p.fg_search_current}
  groups["CurSearch"] = {link = "IncSearch"}
  groups["Substitute"] = {bg = p.bg_search_replace, fg = p.fg_search_replace}
  groups["MatchParen"] = {bg = p.bg_paren_match, fg = p.fg_paren_match, sp = p.underline_paren_match, underline = (p.underline_paren_match ~= "NONE")}
  groups["QuickFixLine"] = {bg = p.bg_completion}
  groups["Pmenu"] = {link = "NormalFloat"}
  groups["PmenuSel"] = {bg = p.bg_completion, fg = p.fg_main}
  groups["PmenuKind"] = {bg = p.bg_popup, fg = p.docstring}
  groups["PmenuExtra"] = {bg = p.bg_popup, fg = p.docstring}
  groups["PmenuKindSel"] = {bg = p.bg_completion, fg = p.docstring}
  groups["PmenuExtraSel"] = {bg = p.bg_completion, fg = p.docstring}
  groups["PmenuMatch"] = {bg = p.bg_popup, fg = p.fg_completion_match_0}
  groups["PmenuMatchSel"] = {bg = p.bg_completion, fg = p.fg_completion_match_0}
  groups["PmenuSbar"] = {bg = p.bg_popup}
  groups["PmenuThumb"] = {bg = p.fg_dim}
  groups["PmenuBorder"] = {link = "FloatBorder"}
  groups["WildMenu"] = {link = "PmenuSel"}
  groups["Directory"] = {fg = p.accent_0}
  groups["Title"] = {bold = true, fg = p.fg_heading_1}
  groups["Question"] = {fg = p.fg_prompt}
  groups["MoreMsg"] = {fg = p.info}
  groups["ModeMsg"] = {fg = p.fg_main}
  groups["ErrorMsg"] = {fg = p.err}
  groups["WarningMsg"] = {fg = p.warning}
  groups["Comment"] = {fg = p.comment}
  groups["Constant"] = {fg = p.constant}
  groups["String"] = {fg = p.string}
  groups["Character"] = {link = "String"}
  groups["Number"] = {fg = p.number}
  groups["Boolean"] = {link = "Constant"}
  groups["Float"] = {link = "Number"}
  groups["Identifier"] = {fg = p.variable}
  groups["Function"] = {fg = p.fnname}
  groups["Statement"] = {fg = p.keyword}
  groups["Operator"] = {fg = p.operator}
  groups["Keyword"] = {link = "Statement"}
  groups["PreProc"] = {fg = p.preprocessor}
  groups["Type"] = {fg = p.type}
  groups["Special"] = {fg = p.builtin}
  groups["SpecialChar"] = {fg = p.rx_backslash}
  groups["Delimiter"] = {fg = p.delimiter}
  groups["Underlined"] = {fg = p.fg_link, sp = p.underline_link, underline = true}
  groups["Ignore"] = {fg = p.fg_dim}
  groups["Error"] = {fg = p.err}
  groups["Todo"] = {bold = true, fg = p.prose_todo}
  groups["@variable"] = {fg = p.fg_main}
  groups["@variable.builtin"] = {link = "Special"}
  groups["@function.builtin"] = {link = "Special"}
  groups["@variable.parameter"] = {link = "@variable"}
  groups["@variable.member"] = {fg = p.property}
  groups["@property"] = {link = "@variable.member"}
  groups["@constant"] = {link = "Constant"}
  groups["@constant.builtin"] = {link = "Constant"}
  groups["@module"] = {link = "Constant"}
  groups["@label"] = {link = "Constant"}
  groups["@constant.macro"] = {link = "PreProc"}
  groups["@attribute"] = {link = "PreProc"}
  groups["@function.macro"] = {link = "PreProc"}
  groups["@keyword.directive"] = {link = "PreProc"}
  groups["@string"] = {link = "String"}
  groups["@string.regexp"] = {link = "String"}
  groups["@string.documentation"] = {fg = p.docstring}
  groups["@markup.quote"] = {fg = p.docstring}
  groups["@string.escape"] = {link = "SpecialChar"}
  groups["@string.special.url"] = {link = "Underlined"}
  groups["@markup.link"] = {link = "Underlined"}
  groups["@markup.link.url"] = {link = "Underlined"}
  groups["@character"] = {link = "Character"}
  groups["@boolean"] = {link = "Boolean"}
  groups["@number"] = {link = "Number"}
  groups["@type"] = {link = "Type"}
  groups["@type.builtin"] = {link = "Type"}
  groups["@constructor"] = {link = "Type"}
  groups["@markup.math"] = {link = "Type"}
  groups["@function"] = {link = "Function"}
  groups["@function.method"] = {link = "Function"}
  groups["@tag"] = {link = "Function"}
  groups["@function.call"] = {fg = p.fnname_call}
  groups["@function.method.call"] = {link = "@function.call"}
  groups["@constructor.lua"] = {link = "@punctuation.bracket"}
  groups["@operator"] = {link = "Operator"}
  groups["@keyword"] = {link = "Keyword"}
  groups["@punctuation"] = {link = "Delimiter"}
  groups["@punctuation.delimiter"] = {link = "Delimiter"}
  groups["@tag.delimiter"] = {link = "Delimiter"}
  groups["@punctuation.bracket"] = {fg = p.bracket}
  groups["@punctuation.special"] = {fg = p.punctuation}
  groups["@comment"] = {link = "Comment"}
  groups["@comment.documentation"] = {link = "@string.documentation"}
  groups["@comment.error"] = {fg = p.err}
  groups["@comment.warning"] = {fg = p.warning}
  groups["@comment.todo"] = {link = "Todo"}
  groups["@comment.note"] = {fg = p.info}
  groups["@markup.strong"] = {bold = true}
  groups["@markup.italic"] = {italic = true}
  groups["@markup.strikethrough"] = {strikethrough = true}
  groups["@markup.underline"] = {underline = true}
  groups["@markup.heading"] = {link = "Title"}
  groups["@markup.link.label"] = {fg = p.fg_link}
  groups["@markup.raw"] = {bg = p.bg_prose_code, fg = p.fg_prose_code}
  groups["@markup.list"] = {fg = p.fg_dim}
  groups["@markup.list.checked"] = {fg = p.prose_done}
  groups["@markup.list.unchecked"] = {fg = p.prose_todo}
  groups["@tag.attribute"] = {link = "Identifier"}
  groups["@markup.heading.1"] = {bold = true, fg = p.fg_heading_1}
  groups["@markup.heading.2"] = {bold = true, fg = p.fg_heading_2}
  groups["@markup.heading.3"] = {bold = true, fg = p.fg_heading_3}
  groups["@markup.heading.4"] = {bold = true, fg = p.fg_heading_4}
  groups["@markup.heading.5"] = {bold = true, fg = p.fg_heading_5}
  groups["@markup.heading.6"] = {bold = true, fg = p.fg_heading_6}
  groups["@lsp.type.function"] = {link = "@function.call"}
  groups["@lsp.type.method"] = {link = "@function.method.call"}
  groups["@lsp.type.variable"] = {link = "@variable"}
  groups["@lsp.type.parameter"] = {link = "@variable.parameter"}
  groups["@lsp.type.property"] = {link = "@property"}
  groups["@lsp.type.enumMember"] = {link = "Constant"}
  groups["@lsp.type.namespace"] = {link = "@module"}
  groups["@lsp.type.decorator"] = {link = "PreProc"}
  groups["@lsp.type.macro"] = {link = "PreProc"}
  groups["@lsp.type.modifier"] = {link = "Keyword"}
  groups["@lsp.type.regexp"] = {link = "@string.regexp"}
  groups["@lsp.typemod.variable.declaration"] = {link = "Identifier"}
  groups["@lsp.typemod.variable.definition"] = {link = "Identifier"}
  groups["@lsp.typemod.parameter.declaration"] = {link = "Identifier"}
  groups["@lsp.typemod.function.declaration"] = {link = "Function"}
  groups["@lsp.typemod.function.definition"] = {link = "Function"}
  groups["@lsp.typemod.method.declaration"] = {link = "Function"}
  groups["@lsp.typemod.method.definition"] = {link = "Function"}
  groups["@lsp.typemod.function.defaultLibrary"] = {link = "@function.builtin"}
  groups["@lsp.typemod.method.defaultLibrary"] = {link = "@function.builtin"}
  groups["DiffAdd"] = {bg = p.bg_added}
  groups["DiffChange"] = {bg = p.bg_changed}
  groups["DiffText"] = {bg = p.bg_changed_refine}
  groups["DiffTextAdd"] = {bg = p.bg_added_refine}
  groups["DiffDelete"] = {bg = p.bg_removed, fg = p.fg_removed}
  groups["diffRemoved"] = {bg = p.bg_removed, fg = p.fg_removed}
  groups["Added"] = {fg = p.fg_added}
  groups["Changed"] = {fg = p.fg_changed}
  groups["Removed"] = {fg = p.fg_removed}
  groups["diffAdded"] = {bg = p.bg_added, fg = p.fg_added}
  groups["diffChanged"] = {bg = p.bg_changed, fg = p.fg_changed}
  groups["@diff.plus"] = {link = "diffAdded"}
  groups["@diff.delta"] = {link = "diffChanged"}
  groups["@diff.minus"] = {link = "diffRemoved"}
  groups["diffLine"] = {bg = p.bg_inactive}
  groups["diffSubname"] = {link = "diffLine"}
  groups["diffFile"] = {bold = true}
  groups["diffIndexLine"] = {link = "diffFile"}
  groups["diffNewFile"] = {link = "diffFile"}
  groups["diffOldFile"] = {link = "diffFile"}
  groups["LspReferenceText"] = {sp = p.border, underline = true}
  groups["LspReferenceRead"] = {link = "LspReferenceText"}
  groups["LspReferenceWrite"] = {link = "LspReferenceText"}
  groups["LspReferenceTarget"] = {link = "LspReferenceText"}
  groups["LspSignatureActiveParameter"] = {bold = true, fg = p.fnname}
  groups["LspInlayHint"] = {fg = p.fg_dim}
  groups["SnippetTabstop"] = {bg = p.bg_hover, fg = p.fg_main}
  groups["SpellBad"] = {sp = p.underline_err, undercurl = true}
  groups["SpellCap"] = {sp = p.underline_warning, undercurl = true}
  groups["SpellLocal"] = {sp = p.underline_note, undercurl = true}
  groups["SpellRare"] = {sp = p.underline_note, undercurl = true}
  groups["DiagnosticUnnecessary"] = {sp = p.underline_note, undercurl = true}
  groups["DiagnosticDeprecated"] = {sp = p.fg_dim, strikethrough = true}
  groups["FzfLuaNormal"] = {link = "NormalFloat"}
  groups["FzfLuaBorder"] = {link = "FloatBorder"}
  groups["FzfLuaTitle"] = {link = "FloatTitle"}
  groups["FzfLuaCursorLine"] = {link = "PmenuSel"}
  groups["FzfLuaPreviewCursorLine"] = {link = "CursorLine"}
  groups["FzfLuaDirPart"] = {fg = p.fg_dim}
  groups["FzfLuaHeaderText"] = {fg = p.fg_dim}
  groups["FzfLuaPathColNr"] = {fg = p.fg_dim}
  groups["FzfLuaPathLineNr"] = {fg = p.fg_dim}
  groups["FzfLuaBufNr"] = {fg = p.fg_dim}
  groups["FzfLuaHeaderBind"] = {fg = p.keybind}
  groups["FzfLuaLivePrompt"] = {fg = p.fg_prompt}
  groups["FzfLuaFzfPrompt"] = {fg = p.fg_prompt}
  groups["FzfLuaFzfPointer"] = {fg = p.fg_prompt}
  groups["FzfLuaLiveSym"] = {fg = p.fg_completion_match_0}
  groups["FzfLuaFzfMatch"] = {fg = p.fg_completion_match_0}
  groups["FzfLuaBufFlagCur"] = {fg = p.accent_0}
  groups["FzfLuaBufFlagAlt"] = {fg = p.accent_1}
  groups["FzfLuaTabTitle"] = {bold = true, fg = p.accent_0}
  groups["FzfLuaTabMarker"] = {bold = true, fg = p.accent_1}
  groups["WhichKeyGroup"] = {fg = p.type}
  groups["WhichKey"] = {bold = true, fg = p.keybind}
  groups["WhichKeySeparator"] = {fg = p.fg_dim}
  groups["MiniIndentscopeSymbol"] = {fg = p.border}
  groups["MiniDiffSignAdd"] = {fg = p.bg_added_fringe}
  groups["MiniDiffSignChange"] = {fg = p.bg_changed_fringe}
  groups["MiniDiffSignDelete"] = {fg = p.bg_removed_fringe}
  groups["MiniDiffOverAdd"] = {bg = p.bg_added}
  groups["MiniDiffOverContextBuf"] = {bg = p.bg_added}
  groups["MiniDiffOverChange"] = {bg = p.bg_removed_refine}
  groups["MiniDiffOverChangeBuf"] = {bg = p.bg_added_refine}
  groups["MiniDiffOverContext"] = {bg = p.bg_removed}
  groups["MiniDiffOverDelete"] = {bg = p.bg_removed, fg = p.fg_removed}
  groups["TreesitterContext"] = {bg = p.bg_dim}
  groups["TreesitterContextLineNumber"] = {bg = p.bg_dim, fg = p.fg_dim}
  groups["TreesitterContextBottom"] = {sp = p.border, underline = true}
  groups["FlashBackdrop"] = {fg = p.fg_dim}
  groups["FlashMatch"] = {link = "Search"}
  groups["FlashCurrent"] = {link = "IncSearch"}
  groups["FlashLabel"] = {bg = p.bg_search_replace, bold = true, fg = p.fg_search_replace}
  groups["DiagnosticError"] = {fg = p.err}
  groups["DiagnosticWarn"] = {fg = p.warning}
  groups["DiagnosticInfo"] = {fg = p.info}
  groups["DiagnosticHint"] = {fg = p.info}
  groups["DiagnosticOk"] = {fg = p.info}
  groups["DiagnosticUnderlineError"] = {sp = p.underline_err, undercurl = true}
  groups["DiagnosticUnderlineWarn"] = {sp = p.underline_warning, undercurl = true}
  groups["DiagnosticUnderlineInfo"] = {sp = p.underline_note, undercurl = true}
  groups["DiagnosticUnderlineHint"] = {sp = p.underline_note, undercurl = true}
  groups["DiagnosticUnderlineOk"] = {sp = p.underline_note, undercurl = true}
  return groups
end
local function _2_(p)
  return {p.fg_term_black, p.fg_term_red, p.fg_term_green, p.fg_term_yellow, p.fg_term_blue, p.fg_term_magenta, p.fg_term_cyan, p.fg_term_white, p.fg_term_black_bright, p.fg_term_red_bright, p.fg_term_green_bright, p.fg_term_yellow_bright, p.fg_term_blue_bright, p.fg_term_magenta_bright, p.fg_term_cyan_bright, p.fg_term_white_bright}
end
return require("config.themes.core").define({highlights = highlights_1_, name = "modus", palettes = require("config.modus_palettes"), terminal = _2_, themes = {"modus-operandi", "modus-operandi-tinted", "modus-operandi-deuteranopia", "modus-operandi-tritanopia", "modus-vivendi", "modus-vivendi-tinted", "modus-vivendi-deuteranopia", "modus-vivendi-tritanopia", "standard-light", "standard-light-tinted", "standard-dark", "standard-dark-tinted", "standard-adwaita", "standard-wombat"}})
