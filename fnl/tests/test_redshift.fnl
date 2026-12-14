;; Check Redshift highlights, readability and exported theme colors.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local {: eq : neq} (dofile "tests/helpers/expect.lua"))

(fn restart []
  "Select Redshift after normal startup."
  (child.restart ["-u" "init.lua"])
  (child.cmd "colorscheme redshift"))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))

(fn hex [color]
  "Convert a palette color to the number used by Neovim highlights."
  (tonumber (color:sub 2) 16))

(fn palette []
  "Read the active Redshift palette in the child."
  (child.lua_func #(. (require :config.redshift) :palette)))

(fn variants []
  "List the available Redshift variants."
  (child.lua_func
    #(vim.tbl_map (fn [v] v.palette) (. (require :config.redshift) :variants))))

(fn hl [name]
  "Read the effective highlight attributes in the child."
  (child.api.nvim_get_hl 0 {: name :link false}))

(local contrast (dofile "tests/helpers/contrast.lua"))
(local linear contrast.linear)
(local ratio contrast.ratio)

;; CIE76 color difference.
(fn delta-e [a b]
  "Measure the perceptual distance between two palette colors."
  (fn lab [color]
    "Convert a color to perceptual lightness and chromatic coordinates."
    (local c (linear color))
    (local xyz
      [(/ (+ (* 0.4124 (. c 1)) (* 0.3576 (. c 2)) (* 0.1805 (. c 3))) 0.95047)
       (+ (* 0.2126 (. c 1)) (* 0.7152 (. c 2)) (* 0.0722 (. c 3)))
       (/ (+ (* 0.0193 (. c 1)) (* 0.1192 (. c 2)) (* 0.9505 (. c 3))) 1.08883)])
    (each [i t (ipairs xyz)]
      (tset xyz i (or (and (> t 0.008856) (^ t (/ 1 3))) (+ (* 7.787 t) (/ 16 116)))))
    [(- (* 116 (. xyz 2)) 16) (* 500 (- (. xyz 1) (. xyz 2)))
     (* 200 (- (. xyz 2) (. xyz 3)))])
  (local x (lab a))
  (local y (lab b))
  (math.sqrt
    (+ (^ (- (. x 1) (. y 1)) 2) (^ (- (. x 2) (. y 2)) 2) (^ (- (. x 3) (. y 3)) 2))))

(local surfaces
  [:canvas :cursorline :panel :selection :added :changed :removed :added_text
   :changed_text :removed_text])
(local text [:strong :text :comment :keyword :data :error :warning :info :note])
(local ansi
  [:term_red :term_green :term_yellow :term_blue :term_magenta :term_cyan])

(deftest T "is a dark colorscheme that paints its canvas and a flat gutter"
  (local p (palette))
  (local normal (hl :Normal))
  (eq [child.g.colors_name child.o.background child.o.termguicolors]
    [:redshift :dark true])
  (eq [normal.fg normal.bg] [(hex p.text) (hex p.canvas)])
  (eq
    [(. (hl :SignColumn) :bg) (. (hl :LineNr) :bg) (. (hl :CursorLineNr) :bg)]
    [nil nil nil])
  (eq (length (child.api.nvim_get_runtime_file "colors/redshift.lua" false)) 1))

(deftest T "keeps the source palette where it is used directly"
  (local p (palette))
  (eq [p.panel p.comment p.strong p.fill] ["#2b2d42" "#8d99ae" "#edf2f4" "#d80032"]))

(deftest T "every text color passes WCAG AA on every surface of every variant"
  (local low [])
  (each [variant p (pairs (variants))]
    (each [_ fg (ipairs text)]
      (each [_ bg (ipairs surfaces)]
        (local r (ratio (. p fg) (. p bg)))
        (when (< r 4.5)
          (table.insert low (string.format "%s: %s on %s %.2f" variant fg bg r)))))
    (eq (>= (ratio p.fill_ink p.fill) 4.5) true variant))
  (eq low []))

(deftest T "terminal hues pass AA on the canvas and stay apart from each other"
  (local p (palette))
  (local problems [])
  (each [variant v (pairs (variants))]
    (each [i a (ipairs ansi)]
      (when (< (ratio (. v a) v.canvas) 4.5)
        (table.insert problems (.. variant " " a " contrast")))
      (for [j (+ i 1) (length ansi)]
        (local d (delta-e (. v a) (. v (. ansi j))))
        (when (< d 25)
          (table.insert problems (string.format "%s %s~%s %.0f" variant a (. ansi j) d))))))
  (eq problems [])
  (local colors
    (child.lua_func
      (fn []
        (local out [])
        (for [i 0 15]
          (table.insert out (. vim.g (.. :terminal_color_ i))))
        out)))
  (local hues
    [p.term_red p.term_green p.term_yellow p.term_blue p.term_magenta
     p.term_cyan])
  (eq colors
    (vim.list_extend
      (vim.list_extend (vim.list_extend [p.panel] hues) [p.text p.comment])
      (vim.list_extend (vim.deepcopy hues) [p.strong])))
  (each [_ i (ipairs [8 7 15])]
    (eq (>= (ratio (. colors (+ i 1)) p.canvas) 4.5) true (.. "ANSI " i))))

(deftest T "the committed Ghostty theme matches the palette"
  (eq
    (child.lua_func
      (fn []
        (table.concat
          ((. (require :config.redshift) :ghostty) (. (require :config.redshift) :palette))
          "\n")))
    (table.concat (vim.fn.readfile "extras/ghostty/redshift") "\n")))

(deftest T "the original API shares the native palettes, builders and default variant"
  (child.cmd "colorscheme redshift-midnight")
  (local result
    (child.lua_func
      (fn []
        (local r (require :config.redshift))
        (local theme (require :config.themes.redshift))
        (var same
          (and (= r.highlights (require :config.redshift_highlights))
            (= r.highlights theme.highlights)
            (= r.terminal theme.terminal)
            (= r.palette theme.palettes.redshift)
            (= r.midnight (. theme.palettes :redshift-midnight))))
        (each [_ name (ipairs theme.themes)]
          (set same (and same (= (. r.variants name :palette) (. theme.palettes name)))))
        (r.apply)
        [same theme.themes vim.g.colors_name vim.g.terminal_color_0])))
  (eq result [true [:redshift :redshift-midnight] :redshift (. (palette) :panel)]))

(deftest T "custom export names and palettes leave the active theme unchanged"
  (local result
    (child.lua_func
      (fn []
        (local r (require :config.redshift))
        (local p (vim.tbl_extend :force r.midnight {:canvas "#112233"}))
        (local ghostty (r.ghostty p :Preview))
        (local zed (vim.json.decode (table.concat (r.zed p :Preview) "\n")))
        (local sublime (vim.json.decode (table.concat (r.sublime p) "\n")))
        [(string.match (. ghostty 1) "^# ([^:]+):") (. ghostty 2) zed.name
         (. zed.themes 1 :name) (. zed.themes 1 :style :editor.background)
         sublime.variables.canvas vim.g.colors_name
         (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)])))
  (eq result
    [:Preview "background = #112233" :Preview :Preview "#112233" "#112233"
     :redshift 0x1e202e]))

(deftest T "the Ghostty Midnight theme is named and drawn on the midnight canvas"
  (local m (. (variants) :redshift-midnight))
  (local lines (vim.fn.readfile "extras/ghostty/redshift-midnight"))
  (eq
    [(string.match (. lines 1) "^# ([^:]+):") (. lines 2) (. lines 3)
     (. lines 8)]
    ["Redshift Midnight" (.. "background = " m.canvas)
     (.. "foreground = " m.text) (.. "palette = 0=" m.panel)]))

(deftest T "every committed export matches the palette"
  (local exports
    (child.lua_func
      (fn []
        (local redshift (require :config.redshift))
        (local out [])
        (each [path render (pairs redshift.extras)]
          (tset out path (table.concat (render) "\n")))
        out)))
  (local paths (vim.tbl_keys exports))
  (table.sort paths)
  (eq paths
    ["extras/ghostty/redshift" "extras/ghostty/redshift-midnight"
     "extras/sublime/Redshift.sublime-color-scheme"
     "extras/zed/redshift-midnight.json" "extras/zed/redshift.json"])
  (each [path rendered (pairs exports)]
    (eq rendered (table.concat (vim.fn.readfile path) "\n") path)))

(deftest T "make install-extras copies every export where its program looks"
  (local root (vim.fn.tempname))
  (local dirs
    {:GHOSTTY_THEMES (.. root "/ghostty/themes")
     :ZED_THEMES (.. root "/zed/themes")
     :SUBLIME_USER (.. root "/Sublime Text/Packages/User")})
  (local cmd [:make "-s" :install-extras])
  (each [name dir (pairs dirs)]
    (table.insert cmd (.. name "=" dir)))
  (local result (: (vim.system cmd {:text true}) :wait))
  (eq [result.code result.stderr] [0 ""])
  (each [source target
   (pairs
     {"extras/ghostty/redshift" (.. dirs.GHOSTTY_THEMES "/redshift")
      "extras/zed/redshift.json" (.. dirs.ZED_THEMES "/redshift.json")
      "extras/ghostty/redshift-midnight" (.. dirs.GHOSTTY_THEMES "/redshift-midnight")
      "extras/zed/redshift-midnight.json" (.. dirs.ZED_THEMES "/redshift-midnight.json")
      "extras/sublime/Redshift.sublime-color-scheme" (.. dirs.SUBLIME_USER "/Redshift.sublime-color-scheme")})]
    (eq (vim.fn.readfile target) (vim.fn.readfile source) target))
  (vim.fn.delete root :rf))

(fn zed-theme [file]
  "Read the exported Zed theme for this variant."
  (local family
    (vim.json.decode
      (table.concat (vim.fn.readfile (or file "extras/zed/redshift.json")) "\n")))
  (values family (. family.themes 1 :style)))

(fn sublime-scheme []
  "Read the exported Sublime Text color scheme."
  (vim.json.decode
    (table.concat
      (vim.fn.readfile "extras/sublime/Redshift.sublime-color-scheme")
      "\n")))

(deftest T "the Zed theme is one dark Redshift theme on the canvas"
  (local p (palette))
  (local (family style) (zed-theme))
  (eq
    [family.name (length family.themes) (. family.themes 1 :name)
     (. family.themes 1 :appearance)]
    [:Redshift 1 :Redshift :dark])
  (eq
    {:editor [(. style :editor.background) (. style :editor.foreground)]
     :gutter (. style :editor.gutter.background)
     :active_line (. style :editor.active_line.background)
     :numbers [(. style :editor.line_number) (. style :editor.active_line_number)]
     :bars [(. style :status_bar.background) (. style :title_bar.background)
      (. style :tab_bar.background)]
     :tabs [(. style :tab.active_background) (. style :tab.inactive_background)]
     :popups (. style :elevated_surface.background)
     :player (. style.players 1)
     :matches [(. style :search.match_background)
      (. style :search.active_match_background)]
     :references (. style :editor.document_highlight.read_background)
     :guides [(. style :editor.indent_guide) (. style :editor.indent_guide_active)]
     :text [style.text (. style :text.muted) (. style :text.accent)]
     :diagnostics [style.error style.warning style.info style.hint]
     :gutter_diff
       [(. style :version_control.added) (. style :version_control.modified)
        (. style :version_control.deleted)]
     :insert_badge [(. style :vim.insert.background) (. style :vim.insert.foreground)]
     :normal_badge
       [(. style :vim.helix_normal.background)
        (. style :vim.helix_normal.foreground)]}
    {:editor [p.canvas p.text]
     :gutter p.canvas
     :active_line p.cursorline
     :numbers [p.faint p.strong]
     :bars [p.panel p.panel p.panel]
     :tabs [p.canvas p.panel]
     :popups p.panel
     :player {:cursor p.fill :background p.fill :selection p.selection}
     :matches [p.selection p.changed_text]
     :references p.panel
     :guides [p.guide p.faint]
     :text [p.text p.comment p.keyword]
     :diagnostics [p.error p.warning p.info p.info]
     :gutter_diff [p.data p.warning p.error]
     :insert_badge [p.keyword p.canvas]
     :normal_badge [p.strong p.canvas]}))

(deftest T "the Zed Midnight theme is the same theme on the midnight surfaces"
  (local m (. (variants) :redshift-midnight))
  (local (family style) (zed-theme "extras/zed/redshift-midnight.json"))
  (eq
    [family.name (length family.themes) (. family.themes 1 :name)
     (. family.themes 1 :appearance)]
    ["Redshift Midnight" 1 "Redshift Midnight" :dark])
  (eq
    [(. style :editor.background) (. style :editor.active_line.background)
     (. style :status_bar.background) (. style :terminal.background)
     (. style :search.active_match_background) (. style.players 1 :cursor)
     (. style :editor.foreground) style.syntax.keyword.color]
    [m.canvas m.cursorline m.panel m.canvas m.changed_text m.fill m.text
     m.keyword])
  (local (_ base) (zed-theme))
  (eq (vim.tbl_keys style) (vim.tbl_keys base)))

(deftest T "the Zed terminal uses the shared 16-color mapping"
  (local (_ style) (zed-theme))
  (local colors [])
  (each [_ prefix (ipairs ["" :bright_])]
    (each [_ name (ipairs [:black :red :green :yellow :blue :magenta :cyan :white])]
      (table.insert colors (. style (.. "terminal.ansi." prefix name)))))
  (eq colors
    (child.lua_func
      (fn []
        ((. (require :config.redshift) :terminal) (. (require :config.redshift) :palette)))))
  (local p (palette))
  (eq
    [(. style :terminal.background) (. style :terminal.foreground)
     (. style :terminal.bright_foreground)]
    [p.canvas p.text p.strong]))

(deftest T "Zed syntax separates definitions, calls, keywords, and data"
  (local p (palette))
  (local (_ style) (zed-theme))
  (fn color [key]
    "Read the exported syntax color for a token."
    (. style.syntax key :color))
  (eq
    {:keyword (color :keyword)
     :operator (color :operator)
     :tag (color :tag)
     :string (color :string)
     :number (color :number)
     :escape (color :string.escape)
     :definition (color :function.definition)
     :method_definition (color :function.method.definition)
     :call (color :function)
     :method_call (color :function.method)
     :type (color :type)
     :variable (color :variable)
     :punctuation (color :punctuation.bracket)
     :list (color :punctuation.list_marker)
     :comment (color :comment)
     :hint (color :hint)}
    {:keyword p.keyword
     :operator p.keyword
     :tag p.keyword
     :string p.data
     :number p.data
     :escape p.keyword
     :definition p.strong
     :method_definition p.strong
     :call p.text
     :method_call p.text
     :type p.strong
     :variable p.text
     :punctuation p.dim
     :list p.keyword
     :comment p.comment
     :hint p.faint})
  (eq
    [style.syntax.title.font_weight
     (. style.syntax :emphasis.strong :font_weight)
     style.syntax.emphasis.font_style]
    [700 700 :italic]))

(deftest T "the Sublime scheme carries the palette as variables"
  (local p (palette))
  (local scheme (sublime-scheme))
  (eq [scheme.name scheme.variables] [:Redshift p])
  (eq
    {:background scheme.globals.background
     :foreground scheme.globals.foreground
     :caret scheme.globals.caret
     :line_highlight scheme.globals.line_highlight
     :selection scheme.globals.selection
     :gutter [scheme.globals.gutter_foreground
      scheme.globals.gutter_foreground_highlight]
     :find [scheme.globals.find_highlight scheme.globals.find_highlight_foreground]
     :diff [scheme.globals.line_diff_added scheme.globals.line_diff_modified
      scheme.globals.line_diff_deleted]
     :guides [scheme.globals.guide scheme.globals.active_guide]}
    {:background "var(canvas)"
     :foreground "var(text)"
     :caret "var(fill)"
     :line_highlight "var(cursorline)"
     :selection "var(selection)"
     :gutter ["var(faint)" "var(strong)"]
     :find ["var(fill)" "var(fill_ink)"]
     :diff ["var(data)" "var(warning)" "var(error)"]
     :guides ["var(guide)" "var(faint)"]}))

(deftest T "Sublime scopes land on the matching roles"
  (local scheme (sublime-scheme))
  (local by-scope [])
  (each [_ rule (ipairs scheme.rules)]
    (each [scope (vim.gsplit rule.scope ",%s*")]
      (eq (. by-scope scope) nil (.. "duplicate scope " scope))
      (tset by-scope scope rule)))
  (fn fg [scope]
    "Read the foreground color for the requested group."
    (. by-scope scope :foreground))
  (eq
    {:comment (fg :comment)
     :string (fg :string)
     :escape (fg :constant.character.escape)
     :number (fg :constant)
     :keyword (fg :keyword)
     :operator (fg :keyword.operator)
     :builtin_type (fg :storage.type)
     :type (fg :entity.name.type)
     :definition (fg :entity.name.function)
     :call (fg :variable.function)
     :variable (fg :variable)
     :punctuation (fg :punctuation)
     :quote_marks (fg :punctuation.definition.string)
     :tag (fg :entity.name.tag)
     :inserted (fg :markup.inserted)
     :deleted (fg :markup.deleted)
     :invalid (fg :invalid)
     :lsp_error (fg :region.redish)
     :lsp_warning (fg :region.yellowish)}
    {:comment "var(comment)"
     :string "var(data)"
     :escape "var(keyword)"
     :number "var(data)"
     :keyword "var(keyword)"
     :operator "var(keyword)"
     :builtin_type "var(strong)"
     :type "var(strong)"
     :definition "var(strong)"
     :call "var(text)"
     :variable "var(text)"
     :punctuation "var(dim)"
     :quote_marks "var(data)"
     :tag "var(keyword)"
     :inserted "var(data)"
     :deleted "var(error)"
     :invalid "var(error)"
     :lsp_error "var(term_red)"
     :lsp_warning "var(term_yellow)"})
  (eq
    [(. by-scope :diff.inserted :background)
     (. by-scope :diff.inserted.char :background)
     (. by-scope :diff.deleted :background)
     (. by-scope :diff.deleted.char :background)]
    ["var(added)" "var(added_text)" "var(removed)" "var(removed_text)"])
  (eq
    [(. by-scope :markup.heading :font_style)
     (. by-scope :markup.bold :font_style)]
    [:bold :bold]))

(deftest T "exports draw only palette colors"
  (local stray [])
  (fn walk [p value path]
    "Visit nested values and retain the path to each leaf."
    (if (= (type value) :table)
      (each [k v (pairs value)]
        (walk p v (.. path "." k)))
      (= (type value) :string)
      (do
        (local role (value:match "^var%((.+)%)$"))
        (local known
          (or (= value "#00000000") (vim.tbl_contains (vim.tbl_values p) value)))
        (when (or (and (value:match "^#") (not known)) (and role (not (. p role))))
          (table.insert stray (.. path " " value))
          nil))))
  (local all (variants))
  (local (_ style) (zed-theme))
  (walk all.redshift style :zed)
  (local (_ midnight) (zed-theme "extras/zed/redshift-midnight.json"))
  (walk (. all :redshift-midnight) midnight :zed-midnight)
  (local scheme (sublime-scheme))
  (walk all.redshift scheme.globals :sublime.globals)
  (walk all.redshift scheme.rules :sublime.rules)
  (eq stray []))

(deftest T "changed-word tints are never brighter than the panel"
  (each [variant p (pairs (variants))]
    (each [_ tint (ipairs [:added_text :changed_text :removed_text])]
      (eq (<= (ratio (. p tint) p.canvas) (ratio p.panel p.canvas)) true
        (.. variant " " tint))
      (eq (not= (. p tint) (. p (tint:gsub "_text$" ""))) true (.. variant " " tint)))))

(deftest T "midnight changes only the surfaces, each one darker"
  (local all (variants))
  (local p all.redshift)
  (local m (. all :redshift-midnight))
  (local changed [])
  (local lighter [])
  (each [role color (pairs p)]
    (when (not= (. m role) color)
      (table.insert changed role)
      (when (>= (ratio (. m role) "#000000") (ratio color "#000000"))
        (table.insert lighter role))))
  (table.sort changed)
  (local want (vim.list_extend (vim.deepcopy surfaces) [:guide]))
  (table.sort want)
  (eq [changed lighter (vim.tbl_count m)] [want [] (vim.tbl_count p)]))

(deftest T "midnight is its own colorscheme on the midnight canvas"
  (local m (. (variants) :redshift-midnight))
  (child.cmd "colorscheme redshift-midnight")
  (eq
    (child.lua_func
      (fn []
        [vim.g.colors_name vim.o.background
         (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)
         (. (vim.api.nvim_get_hl 0 {:name :StatusLine}) :bg)
         (. (vim.api.nvim_get_hl 0 {:name :Keyword :link false}) :fg)
         vim.g.terminal_color_0 ((. (require :config.termbg) :background))]))
    [:redshift-midnight :dark (hex m.canvas) (hex m.panel) (hex m.keyword)
     m.panel (hex m.canvas)])
  (eq
    (length (child.api.nvim_get_runtime_file "colors/redshift-midnight.lua" false))
    1))

(deftest T "the builder reads only palette entries the palette defines"
  (eq
    (child.lua_func
      (fn []
        (local redshift (require :config.redshift))
        (local problems [])
        (local strict
          (setmetatable []
            {:__index (fn [_ key]
               (local value (. redshift.palette key))
               (if (= value nil) (table.insert problems (.. "missing " key))
                 (not (value:match "^#%x%x%x%x%x%x$"))
                 (table.insert problems (.. "bad " key " " value)))
               value)}))
        (redshift.highlights strict)
        (redshift.terminal strict)
        (redshift.ghostty strict)
        (redshift.zed strict)
        problems))
    []))

(deftest T "roles land on the matching groups"
  (local p (palette))
  (fn fg [name]
    "Read the foreground color for the requested group."
    (. (hl name) :fg))
  (eq
    {:comment (fg :Comment)
     :keyword (fg :Keyword)
     :operator (fg :Operator)
     :tag (fg "@tag")
     :string (fg :String)
     :number (fg :Number)
     :boolean (fg :Boolean)
     :escape (fg "@string.escape")
     :definition (fg :Function)
     :call (fg "@function.call")
     :type (fg :Type)
     :variable (fg "@variable")
     :punctuation (fg "@punctuation.bracket")
     :list (fg "@markup.list")}
    {:comment (hex p.comment)
     :keyword (hex p.keyword)
     :operator (hex p.keyword)
     :tag (hex p.keyword)
     :string (hex p.data)
     :number (hex p.data)
     :boolean (hex p.data)
     :escape (hex p.keyword)
     :definition (hex p.strong)
     :call (hex p.text)
     :type (hex p.strong)
     :variable (hex p.text)
     :punctuation (hex p.dim)
     :list (hex p.keyword)})
  (eq
    {:float [(. (hl :NormalFloat) :fg) (. (hl :NormalFloat) :bg)]
     :bar [(. (hl :StatusLine) :fg) (. (hl :StatusLine) :bg)]
     :visual (. (hl :Visual) :bg)
     :search [(. (hl :Search) :fg) (. (hl :Search) :bg)]
     :current [(. (hl :CurSearch) :fg) (. (hl :CurSearch) :bg)]
     :cursor [(. (hl :Cursor) :fg) (. (hl :Cursor) :bg)]
     :cursorline (. (hl :CursorLine) :bg)
     :number (. (hl :LineNr) :fg)
     :current_number (. (hl :CursorLineNr) :fg)
     :menu_selected [(. (hl :PmenuSel) :fg) (. (hl :PmenuSel) :bg)]
     :menu_match (. (hl :PmenuMatch) :fg)
     :label [(. (hl :FlashLabel) :fg) (. (hl :FlashLabel) :bg)]
     :guide (. (hl :MiniIndentscopeSymbol) :fg)
     :hint [(. (hl :LspInlayHint) :fg) (. (hl :LspInlayHint) :underdotted)]}
    {:float [(hex p.text) (hex p.panel)]
     :bar [(hex p.text) (hex p.panel)]
     :visual (hex p.selection)
     :search [(hex p.strong) (hex p.selection)]
     :current [(hex p.fill_ink) (hex p.fill)]
     :cursor [(hex p.fill_ink) (hex p.fill)]
     :cursorline (hex p.cursorline)
     :number (hex p.faint)
     :current_number (hex p.strong)
     :menu_selected [(hex p.strong) (hex p.selection)]
     :menu_match (hex p.keyword)
     :label [(hex p.fill_ink) (hex p.fill)]
     :guide (hex p.guide)
     :hint [(hex p.faint) true]}))

(deftest T "diagnostics and diffs use red, amber, and teal"
  (local p (palette))
  (local error (hl :DiagnosticError))
  (local under (hl :DiagnosticUnderlineWarn))
  (eq [error.fg error.bold] [(hex p.error) true])
  (eq [under.fg under.bold] [(hex p.warning) true])
  (eq (. (hl :DiagnosticHint) :fg) (hex p.info))
  (eq
    [(. (hl :MiniDiffSignAdd) :fg) (. (hl :MiniDiffSignChange) :fg)
     (. (hl :MiniDiffSignDelete) :fg)]
    [(hex p.data) (hex p.warning) (hex p.error)])
  (eq
    [(. (hl :DiffAdd) :bg) (. (hl :DiffChange) :bg) (. (hl :DiffText) :bg)
     (. (hl :DiffTextAdd) :bg) (. (hl :DiffDelete) :bg)]
    [(hex p.added) (hex p.changed) (hex p.changed_text) (hex p.added_text)
     (hex p.removed)])
  (eq [(. (hl :diffRemoved) :fg) (. (hl :diffRemoved) :bg)]
    [(hex p.error) (hex p.removed)]))

(deftest T "real Lua captures separate definitions, calls, keywords, and data"
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines 0 0 -1 false
        ["local function greet(person)" "  return \"hi\\n\" .. person.name .. 42"
         :end "greet({ name = \"Ada\" })" "print(\"done\")" "-- a comment"])
      (set vim.bo.filetype :lua)
      (vim.treesitter.start)
      (: (vim.treesitter.get_parser) :parse)
      nil))
  (local p (palette))
  (local samples
    [[0 0 :keyword p.keyword] [0 15 :function p.strong]
     [0 21 :variable.parameter p.text] [1 10 :string p.data]
     [1 13 :string.escape p.keyword] [1 27 :variable.member p.text]
     [1 35 :number p.data] [3 0 :function.call p.text] [3 6 :constructor p.dim]
     [4 0 :function.builtin p.text] [5 3 :comment p.comment]])
  (each [_ sample (ipairs samples)]
    (local captures
      (child.lua_func
        (fn [row col] (vim.treesitter.get_captures 0 [row col]))
        (. sample 1)
        (. sample 2)))
    (var found false)
    (each [_ capture (ipairs captures)]
      (when (= capture.capture (. sample 3))
        (set found true)))
    (eq found true (.. (. sample 3) " capture missing"))
    (eq
      (. (child.api.nvim_get_hl 0 {:name (.. "@" (. sample 3) ".lua") :link false}) :fg)
      (hex (. sample 4))
      (. sample 3))))

(deftest T "semantic tokens keep definitions distinct from calls"
  (local p (palette))
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_map
          (fn [name] (. (vim.api.nvim_get_hl 0 {: name :link false}) :fg))
          ["@lsp.type.function" "@lsp.type.method"
           "@lsp.typemod.function.declaration" "@lsp.typemod.method.definition"
           "@lsp.type.enumMember"])))
    [(hex p.text) (hex p.text) (hex p.strong) (hex p.strong) (hex p.data)]))

(deftest T "statusline accents pass WCAG AA on the bar"
  (local low [])
  (each [_ group
   (ipairs
     [:StatuslineDiffAdd :StatuslineDiffChange :StatuslineDiffDelete
      :StatuslineError :StatuslineWarn :StatuslineModified])]
    (local h (hl group))
    (local r (ratio (string.format "#%06x" h.fg) (string.format "#%06x" h.bg)))
    (when (< r 4.5)
      (table.insert low (string.format "%s %.2f" group r))))
  (eq low []))

(deftest T "annotations have their own color, never the comment color"
  (local p (palette))
  (eq
    {:note (. (hl :AnnotateNote) :fg)
     :overview [(. (hl :AnnotateOverview) :fg) (. (hl :AnnotateOverview) :bold)]
     :stale (. (hl :AnnotateStale) :fg)}
    {:note (hex p.note) :overview [(hex p.note) true] :stale (hex p.faint)})
  (neq p.note p.comment))

(deftest T "integrations repaint from the palette"
  (local p (palette))
  (eq
    {:terminal_background (child.lua_func #((. (require :config.termbg) :background)))
     :picker (. (hl :FzfLuaFzfNormal) :bg)
     :directory (. (hl :Directory) :fg)
     :normal_badge (. (hl :StatuslineModeNormal) :bg)
     :insert_badge (. (hl :StatuslineModeInsert) :bg)}
    {:terminal_background (hex p.canvas)
     :picker (hex p.panel)
     :directory (hex p.strong)
     :normal_badge (hex p.strong)
     :insert_badge (hex p.keyword)}))

(deftest T "switching away and back keeps the requested scheme"
  (each [_ step
   (ipairs
     [[:modus-operandi :light 0xffffff] [:redshift :dark 0x1e202e]
      [:modus-vivendi :dark 0x000000] [:redshift-midnight :dark 0x13141f]
      [:redshift :dark 0x1e202e]])]
    (child.cmd (.. "colorscheme " (. step 1)))
    (eq
      (child.lua_func
        (fn []
          [vim.g.colors_name vim.o.background
           (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)]))
      step
      (. step 1))))

(deftest T "loads on its own without plugin setup"
  (child.restart ["-u" :NONE])
  (child.lua_func
    (fn []
      (vim.opt.runtimepath:prepend (vim.fn.getcwd))
      (set vim.o.background :light)
      (vim.cmd.colorscheme :redshift)
      nil))
  (eq (child.lua_func (fn [] [vim.g.colors_name vim.o.background]))
    [:redshift :dark])
  (eq (child.lua_func #(. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)) 0x1e202e)
  (child.cmd "colorscheme redshift-midnight")
  (eq
    (child.lua_func
      (fn [] [vim.g.colors_name (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)]))
    [:redshift-midnight 0x13141f])
  (eq
    (child.lua_func
      (fn []
        (and (= (. package.loaded :config.redshift) nil)
          (= (. package.loaded :config.themes.redshift.zed) nil)
          (= (. package.loaded :config.themes.redshift.sublime) nil))))
    true))

T
