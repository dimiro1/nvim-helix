;; Map Redshift colors to Sublime Text's interface and syntax scopes.
(local globals
  {:background "var(canvas)"
   :foreground "var(text)"
   :caret "var(fill)"
   :block_caret "var(fill)"
   :invisibles "var(faint)"
   :line_highlight "var(cursorline)"
   :selection "var(selection)"
   :selection_border "var(selection)"
   :inactive_selection "var(panel)"
   :gutter "var(canvas)"
   :gutter_foreground "var(faint)"
   :gutter_foreground_highlight "var(strong)"
   :line_diff_added "var(data)"
   :line_diff_modified "var(warning)"
   :line_diff_deleted "var(error)"
   :find_highlight "var(fill)"
   :find_highlight_foreground "var(fill_ink)"
   :highlight "var(strong)"
   :guide "var(guide)"
   :active_guide "var(faint)"
   :stack_guide "var(guide)"
   :rulers "var(guide)"
   :brackets_foreground "var(strong)"
   :brackets_options "foreground bold"
   :bracket_contents_foreground "var(strong)"
   :bracket_contents_options "underline"
   :tags_foreground "var(strong)"
   :tags_options "foreground bold"
   :accent "var(keyword)"
   :misspelling "var(error)"
   :fold_marker "var(comment)"
   :minimap_border "var(faint)"})

(fn variable [role]
  "Refer to a named Sublime color so users can override the palette in one place."
  (.. "var(" role ")"))

(fn rule [name scope style]
  "Use a palette role for a foreground or supply explicit Sublime attributes."
  (local attrs (if (= :string (type style)) {:foreground (variable style)} style))
  (vim.tbl_extend :force {: name : scope} attrs))

(local rules
  [(rule "Comment" "comment, punctuation.definition.comment" :comment)
   (rule "String" "string, punctuation.definition.string" :data)
   (rule "Escape" "constant.character.escape, constant.other.placeholder" :keyword)
   (rule "Constant" "constant, support.constant, entity.name.constant, variable.other.constant"
         :data)
   (rule "Keyword" "keyword, storage.modifier, keyword.declaration, keyword.operator.word"
         :keyword)
   (rule "Operator" "keyword.operator" :keyword)
   (rule "Preprocessor" "meta.preprocessor, keyword.directive" :keyword)
   (rule "Type"
         (.. "storage.type, support.type, support.class, entity.name.type, entity.name.class, "
             "entity.name.struct, entity.name.enum, entity.name.union, entity.name.interface, "
             "entity.name.trait, entity.other.inherited-class")
         :strong)
   (rule "Definition" "entity.name.function, entity.name.label, entity.name.section" :strong)
   (rule "Call" "variable.function, support.function, meta.function-call" :text)
   (rule "Variable"
         (.. "variable, variable.parameter, variable.language, variable.other.member, "
             "entity.name.namespace, entity.other.attribute-name, meta.attribute")
         :text)
   (rule "Punctuation" "punctuation, meta.brackets" :dim)
   (rule "Tag" "entity.name.tag" :keyword)
   (rule "Heading" "markup.heading, markup.heading punctuation.definition.heading"
         {:foreground "var(strong)" :font_style "bold"})
   (rule "Bold" "markup.bold" {:font_style "bold"})
   (rule "Italic" "markup.italic" {:font_style "italic"})
   (rule "Underline" "markup.underline, markup.underline.link" {:font_style "underline"})
   (rule "Quote" "markup.quote" :comment)
   (rule "Raw" "markup.raw" :data)
   (rule "List marker" "markup.list punctuation.definition.list_item" :keyword)
   (rule "Inserted" "markup.inserted" :data)
   (rule "Changed" "markup.changed" :warning)
   (rule "Deleted" "markup.deleted" :error)
   (rule "Diff header" "meta.diff.header, meta.diff.range" :comment)
   (rule "Diff file" "meta.diff.header.from-file, meta.diff.header.to-file"
         {:foreground "var(strong)" :font_style "bold"})
   (rule "Invalid" "invalid" :error)
   (rule "Deprecated" "invalid.deprecated" :warning)
   (rule "Diff added line" "diff.inserted" {:background "var(added)"})
   (rule "Diff added word" "diff.inserted.char" {:background "var(added_text)"})
   (rule "Diff deleted line" "diff.deleted" {:background "var(removed)"})
   (rule "Diff deleted word" "diff.deleted.char" {:background "var(removed_text)"})])

;; LSP and GitGutter draw annotations using these region scopes.
(local regions
  [[:redish :term_red] [:orangish :warning] [:yellowish :term_yellow] [:greenish :term_green]
   [:cyanish :term_cyan] [:bluish :term_blue] [:purplish :term_magenta] [:pinkish :term_magenta]])
(each [_ [region role] (ipairs regions)]
  (table.insert rules {:scope (.. "region." region) :foreground (variable role)}))

(fn render [palette name]
  "Assemble Sublime's ordered scope rules and resolve colors through the supplied variables."
  {: name :author "Claudemiro A F Neto" :variables palette : globals : rules})

render
