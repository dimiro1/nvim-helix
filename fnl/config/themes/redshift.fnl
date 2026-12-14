;; Share highlights and terminal colors across Redshift and Midnight.
(import-macros {: deftheme} :fnl.config.highlights)

;; Red light on a space-indigo night. Coral text clears 4.5:1 on every
;; surface. Reserve the deeper crimson for fills under platinum text.
(local palette
  {:canvas "#1e202e" :cursorline "#252738" :panel "#2b2d42" :selection "#3f1a2f"
   :added "#262f3b" :changed "#2e2a31" :removed "#392030"
   ;; Keep word-level diff backgrounds saturated but no brighter than the panel.
   :added_text "#1f3133" :changed_text "#3a2b1d" :removed_text "#47242c"

   :strong "#edf2f4" :text "#c6cbd0" :comment "#8d99ae" :keyword "#f46677" :data "#72cabf"
   :error "#f46677" :warning "#eca351" :info "#72cabf" :note "#c0af59"
   :dim "#7c808d" :faint "#5a5c6d" :guide "#3e4154"
   :fill "#d80032" :fill_ink "#edf2f4"

   :term_red "#f46677" :term_green "#61c059" :term_yellow "#eca351"
   :term_blue "#5a84e7" :term_magenta "#f65daa" :term_cyan "#72cabf"})

;; Midnight halves surface brightness in linear RGB and keeps the same ink.
(local midnight
  (vim.tbl_extend :force palette
    {:canvas "#13141f" :cursorline "#181a26" :panel "#1d1e2e" :selection "#2c1020"
     :added "#192029" :changed "#1f1c21" :removed "#271420"
     :added_text "#142123" :changed_text "#281d12" :removed_text "#32171d"
     :guide "#2b2d3b"}))

(deftheme :redshift
  {:background :dark
   :variants [:redshift :redshift-midnight]
   :palettes {:redshift palette :redshift-midnight midnight}
   ;; Programs use normal black as a background and bright black as dim text.
   :terminal [:panel :term_red :term_green :term_yellow :term_blue :term_magenta :term_cyan :text
              :comment :term_red :term_green :term_yellow :term_blue :term_magenta :term_cyan :strong]}

  ;; Editor surfaces
  (Normal :fg :text :bg :canvas)
  (NormalNC :link :Normal)
  (NormalFloat :fg :text :bg :panel)
  (FloatBorder :fg :faint :bg :panel)
  (FloatTitle :fg :strong :bg :panel :bold true)
  (FloatFooter :fg :comment :bg :panel)
  (WinSeparator :fg "#484b5d" :bg :canvas)
  (EndOfBuffer :fg :canvas)
  (defsemantic :faint NonText Whitespace LineNr FoldColumn)
  (SpecialKey :link :NonText)
  (Conceal :fg :comment)
  (Cursor :fg :fill_ink :bg :fill)
  ([lCursor CursorIM TermCursor] :link :Cursor)
  ([CursorLine ColorColumn] :bg :cursorline)
  (CursorColumn :link :CursorLine)
  (CursorLineNr :fg :strong)
  (SignColumn)
  (CursorLineSign :link :SignColumn)
  (Folded :fg :comment :bg :cursorline)

  ;; Bars and selection
  (StatusLine :fg :text :bg :panel)
  ([StatusLineNC TabLine] :fg :comment :bg :panel)
  (TabLineSel :fg :strong :bg :canvas :bold true)
  (TabLineFill :bg :panel)
  (WinBar :fg :text :bg :canvas)
  (WinBarNC :fg :comment :bg :canvas)
  ([Visual QuickFixLine] :bg :selection)
  (VisualNOS :link :Visual)
  (Search :fg :strong :bg :selection)
  (IncSearch :fg :fill_ink :bg :fill :bold true)
  ([CurSearch Substitute] :link :IncSearch)
  (MatchParen :fg :strong :bold true)

  ;; Completion
  (Pmenu :fg :text :bg :panel)
  (PmenuSel :fg :strong :bg :selection :bold true)
  ([PmenuKind PmenuExtra] :fg :comment :bg :panel)
  ([PmenuKindSel PmenuExtraSel] :fg :comment :bg :selection)
  (PmenuMatch :fg :keyword :bg :panel :bold true)
  (PmenuMatchSel :fg :keyword :bg :selection :bold true)
  (PmenuSbar :bg :panel)
  (PmenuThumb :bg :faint)
  (PmenuBorder :link :FloatBorder)
  (WildMenu :link :PmenuSel)

  ;; Messages and titles
  (defsemantic :strong Directory Question)
  ([Title ModeMsg] :fg :strong :bold true)
  (MoreMsg :fg :info)
  (ErrorMsg :fg :error)
  (WarningMsg :fg :warning)

  ;; Syntax and mode badge accents
  (Comment :fg :comment)
  (defsemantic :data Constant String)
  (Character :link :String)
  ([Number Boolean] :link :Constant)
  (Float :link :Number)
  (defsemantic :text Identifier Special)
  (defsemantic :strong Function Type)
  (defsemantic :keyword Statement Operator PreProc SpecialChar)
  (Keyword :link :Statement)
  (Delimiter :fg :dim)
  (Underlined :underline true)
  (Ignore :fg :faint)
  (Error :fg :error)
  (Todo :fg :keyword :bold true)

  ;; Tree-sitter keeps definitions platinum and uses in body text.
  (defsemantic :text "@variable" "@module" "@attribute" "@function.call")
  (["@variable.builtin" "@variable.parameter" "@variable.member"] :link "@variable")
  ("@property" :link "@variable.member")
  (["@constant" "@constant.builtin" "@constant.macro"] :link :Constant)
  (defsemantic :strong "@label" "@constructor")
  (["@string" "@string.documentation" "@string.regexp"] :link :String)
  ;; Red escapes stand out inside teal strings.
  ("@string.escape" :link :SpecialChar)
  (["@string.special.url" "@markup.link.url"] :link :Underlined)
  ("@character" :link :Character)
  ("@boolean" :link :Boolean)
  ("@number" :link :Number)
  (["@type" "@type.builtin"] :link :Type)
  (["@function" "@function.method" "@function.macro"] :link :Function)
  (["@function.method.call" "@function.builtin"] :link "@function.call")
  ;; Lua captures table braces as constructors.
  (["@constructor.lua" "@tag.delimiter"] :link "@punctuation.bracket")
  ("@operator" :link :Operator)
  ("@keyword" :link :Keyword)
  ("@keyword.directive" :link :PreProc)
  ("@punctuation" :fg :dim)
  (["@punctuation.bracket" "@punctuation.special"] :link "@punctuation")
  ("@punctuation.delimiter" :link :Delimiter)
  (["@comment" "@comment.documentation"] :link :Comment)
  ("@comment.error" :fg :error :bold true)
  ("@comment.warning" :fg :warning :bold true)
  ("@comment.todo" :link :Todo)
  ("@comment.note" :fg :info :bold true)
  ("@markup.strong" :bold true)
  ("@markup.italic" :italic true)
  ("@markup.strikethrough" :strikethrough true)
  ("@markup.underline" :underline true)
  ("@markup.heading" :link :Title)
  ("@markup.quote" :fg :comment)
  (defsemantic :data "@markup.math" "@markup.raw")
  ("@markup.link")
  ("@markup.link.label" :underdotted true)
  (defsemantic :keyword "@markup.list" "@tag")
  ("@tag.attribute" :link "@attribute")

  ;; LSP tokens override Tree-sitter, so declaration modifiers restore platinum.
  ("@lsp.type.function" :link "@function.call")
  ("@lsp.type.method" :link "@function.method.call")
  ("@lsp.type.variable" :link "@variable")
  ("@lsp.type.parameter" :link "@variable.parameter")
  ("@lsp.type.property" :link "@property")
  ("@lsp.type.enumMember" :link :Constant)
  ("@lsp.type.namespace" :link "@module")
  ("@lsp.type.decorator" :link "@attribute")
  ("@lsp.type.macro" :link "@function.macro")
  ("@lsp.type.modifier" :link :Keyword)
  ("@lsp.type.regexp" :link "@string.regexp")
  (["@lsp.typemod.function.declaration"
    "@lsp.typemod.function.definition"
    "@lsp.typemod.method.declaration"
    "@lsp.typemod.method.definition"] :link :Function)

  ;; Diff
  (DiffAdd :bg :added)
  (DiffChange :bg :changed)
  (DiffText :bg :changed_text)
  (DiffTextAdd :bg :added_text)
  ([DiffDelete diffRemoved] :fg :error :bg :removed)
  (Added :fg :data)
  (Changed :fg :warning)
  (Removed :fg :error)
  (diffAdded :fg :data :bg :added)
  (diffChanged :fg :warning :bg :changed)
  ("@diff.plus" :link :diffAdded)
  ("@diff.delta" :link :diffChanged)
  ("@diff.minus" :link :diffRemoved)
  (diffLine :fg :comment :bg :cursorline)
  (diffSubname :link :diffLine)
  (diffFile :fg :strong :bold true)
  ([diffIndexLine diffNewFile diffOldFile] :link :diffFile)

  ;; References, spelling and annotations
  ([LspReferenceText SnippetTabstop] :bg :panel)
  ([LspReferenceRead LspReferenceWrite LspReferenceTarget] :link :LspReferenceText)
  (LspSignatureActiveParameter :fg :strong :bold true)
  (LspInlayHint :fg :faint :underdotted true)
  (AnnotateNote :fg :note)
  (AnnotateOverview :fg :note :bold true)
  (AnnotateStale :fg :faint)
  (SpellBad :sp :error :undercurl true)
  (SpellCap :sp :warning :undercurl true)
  ([SpellLocal SpellRare] :sp :info :undercurl true)
  (DiagnosticDeprecated :strikethrough true)
  (DiagnosticUnnecessary :fg :comment)

  ;; Pickers
  (FzfLuaNormal :link :NormalFloat)
  (FzfLuaBorder :link :FloatBorder)
  (FzfLuaTitle :link :FloatTitle)
  (FzfLuaCursorLine :fg :strong :bg :selection)
  (FzfLuaPreviewCursorLine :link :CursorLine)
  (defsemantic :comment
    FzfLuaDirPart FzfLuaHeaderText FzfLuaPathColNr FzfLuaPathLineNr FzfLuaBufNr)
  (defsemantic :keyword FzfLuaHeaderBind FzfLuaBufFlagCur FzfLuaFzfPointer)
  (defsemantic :strong FzfLuaLivePrompt FzfLuaFzfPrompt)
  ([FzfLuaLiveSym FzfLuaTabMarker FzfLuaFzfMatch] :fg :keyword :bold true)
  (FzfLuaBufFlagAlt :fg :data)
  (FzfLuaTabTitle :fg :strong :bold true)

  ;; Infobox and editing plugins
  (WhichKey :fg :keyword :bold true)
  (WhichKeyGroup :fg :data)
  (WhichKeyDesc :fg :text)
  (WhichKeySeparator :fg :dim)
  (MiniIndentscopeSymbol :fg :guide)
  (MiniDiffSignAdd :fg :data)
  (MiniDiffSignChange :fg :warning)
  (MiniDiffSignDelete :fg :error)
  ([MiniDiffOverAdd MiniDiffOverContextBuf] :bg :added)
  (MiniDiffOverChange :bg :removed_text)
  (MiniDiffOverChangeBuf :bg :added_text)
  (MiniDiffOverContext :bg :removed)
  (MiniDiffOverDelete :fg :error :bg :removed)
  (TreesitterContext :bg :cursorline)
  (TreesitterContextLineNumber :fg :faint :bg :cursorline)
  (TreesitterContextBottom :sp :faint :underline true)
  (FlashBackdrop :fg :faint)
  (FlashMatch :link :Search)
  (FlashCurrent :link :IncSearch)
  (FlashLabel :fg :fill_ink :bg :fill :bold true)

  ;; Gutter signs and underlined diagnostics share the same bold ink.
  ([DiagnosticError DiagnosticUnderlineError] :fg :error :bold true)
  ([DiagnosticWarn DiagnosticUnderlineWarn] :fg :warning :bold true)
  ([DiagnosticInfo DiagnosticUnderlineInfo] :fg :info :bold true)
  ([DiagnosticHint DiagnosticUnderlineHint] :fg :info :bold true)
  ([DiagnosticOk DiagnosticUnderlineOk] :fg :data :bold true))
