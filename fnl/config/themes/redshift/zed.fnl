;; Map Redshift colors to Zed's interface, syntax and terminal settings.
(local ansi [:black :red :green :yellow :blue :magenta :cyan :white])

;; Zed matches the longest sequence of dot-separated capture parts.
;; Give definitions their own keys so they win over function calls.
(local captures
  {:text [:attribute :embedded :function :function.method :link_text :primary
          :property :variable :variable.special]
   :data [:boolean :constant :link_uri :number :string :string.regex
          :string.special :string.special.symbol :text.literal :variant]
   :comment [:comment :comment.doc]
   :strong [:constructor :enum :function.definition :function.method.definition
            :label :type]
   :faint [:hint]
   :keyword [:keyword :operator :preproc :punctuation.list_marker :string.escape :tag]
   :dim [:punctuation :punctuation.bracket :punctuation.delimiter
         :punctuation.special]})

(fn syntax [p]
  "Color related syntax captures together and preserve typography on special scopes."
  (local styles {:emphasis {:font_style :italic}
                 :emphasis.strong {:font_weight 700}
                 :predictive {:color p.dim :font_style :italic}
                 :title {:color p.strong :font_weight 700}})
  (each [role names (pairs captures)]
    (each [_ name (ipairs names)]
      (tset styles name {:color (. p role)})))
  styles)

(fn surfaces [p]
  "Map editor, panel and terminal surfaces to Zed style keys."
  (local transparent "#00000000")
  {:background p.panel
   :border p.guide
   :border.variant p.cursorline
   :border.focused p.fill
   :border.selected p.fill
   :border.transparent transparent
   :border.disabled p.guide
   :pane_group.border p.guide
   :pane.focused_border p.faint
   :panel.focused_border p.faint
   :surface.background p.panel
   :elevated_surface.background p.panel
   :panel.background p.panel
   :panel.indent_guide p.guide
   :panel.indent_guide_active p.faint
   :panel.indent_guide_hover p.faint
   :element.background p.cursorline
   :element.hover p.guide
   :element.active p.selection
   :element.selected p.selection
   :element.disabled p.cursorline
   :ghost_element.background transparent
   :ghost_element.hover p.guide
   :ghost_element.active p.selection
   :ghost_element.selected p.selection
   :ghost_element.disabled transparent
   :drop_target.background p.selection
   :text p.text
   :text.muted p.comment
   :text.placeholder p.dim
   :text.disabled p.faint
   :text.accent p.keyword
   :icon p.text
   :icon.muted p.comment
   :icon.placeholder p.dim
   :icon.disabled p.faint
   :icon.accent p.keyword
   :link_text.hover p.data
   :status_bar.background p.panel
   :title_bar.background p.panel
   :title_bar.inactive_background p.canvas
   :toolbar.background p.canvas
   :tab_bar.background p.panel
   :tab.inactive_background p.panel
   :tab.active_background p.canvas
   :scrollbar.thumb.background p.guide
   :scrollbar.thumb.hover_background p.faint
   :scrollbar.thumb.border transparent
   :scrollbar.track.background transparent
   :scrollbar.track.border transparent
   ;; Matches retain syntax colors, so use amber behind the active match.
   :search.match_background p.selection
   :search.active_match_background p.changed_text
   :editor.foreground p.text
   :editor.background p.canvas
   :editor.gutter.background p.canvas
   :editor.subheader.background p.panel
   :editor.active_line.background p.cursorline
   :editor.highlighted_line.background p.cursorline
   :editor.line_number p.faint
   :editor.active_line_number p.strong
   :editor.invisible p.faint
   :editor.wrap_guide p.guide
   :editor.active_wrap_guide p.faint
   :editor.indent_guide p.guide
   :editor.indent_guide_active p.faint
   :editor.document_highlight.read_background p.panel
   :editor.document_highlight.write_background p.panel
   :editor.document_highlight.bracket_background p.panel
   :terminal.background p.canvas
   :terminal.ansi.background p.canvas
   :terminal.foreground p.text
   :terminal.bright_foreground p.strong
   :terminal.dim_foreground p.comment
   :version_control.added p.data
   :version_control.modified p.warning
   :version_control.deleted p.error
   :version_control.renamed p.warning
   :version_control.conflict p.warning
   :version_control.ignored p.dim
   :version_control.word_added p.added_text
   :version_control.word_deleted p.removed_text
   :vim.yank.background p.selection
   :vim.helix_jump_label.foreground p.keyword})

(fn render [p name terminal]
  "Build one dark Zed theme with status colors, Vim mode badges and ANSI slots."
  (local style (surfaces p))
  (each [i color (ipairs terminal)]
    (local hue (. ansi (+ 1 (% (- i 1) 8))))
    (tset style (.. "terminal.ansi." (if (> i 8) "bright_" "") hue) color))

  (local statuses
    {:error [p.error p.removed]
     :warning [p.warning p.changed_text]
     :info [p.info p.added_text]
     :hint [p.info p.added_text]
     :success [p.data p.added]
     :created [p.data p.added]
     :modified [p.warning p.changed]
     :renamed [p.warning p.changed]
     :conflict [p.warning p.changed]
     :deleted [p.error p.removed]
     :hidden [p.faint p.cursorline]
     :ignored [p.dim p.cursorline]
     :predictive [p.dim p.cursorline]
     :unreachable [p.comment p.cursorline]})
  (each [status [fg bg] (pairs statuses)]
    (tset style status fg)
    (tset style (.. status ".background") bg)
    (tset style (.. status ".border") fg))

  (local modes
    {:normal p.strong
     :helix_normal p.strong
     :insert p.keyword
     :visual p.keyword
     :visual_line p.keyword
     :visual_block p.keyword
     :helix_select p.keyword
     :replace p.error})
  (each [mode color (pairs modes)]
    (tset style (.. "vim." mode ".background") color)
    (tset style (.. "vim." mode ".foreground") p.canvas))

  (set style.players [{:cursor p.fill :background p.fill :selection p.selection}])
  (set style.syntax (syntax p))
  {:$schema "https://zed.dev/schema/themes/v0.2.0.json"
   : name :author "Claudemiro A F Neto"
   :themes [{: name :appearance :dark : style}]})

render
