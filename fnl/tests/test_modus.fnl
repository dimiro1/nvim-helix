;; Check every Modus and Standard variant against its source palette.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq test.expect.equality)
(local themes
  [:modus-operandi :modus-operandi-tinted :modus-operandi-deuteranopia
   :modus-operandi-tritanopia :modus-vivendi :modus-vivendi-tinted
   :modus-vivendi-deuteranopia :modus-vivendi-tritanopia :standard-light
   :standard-light-tinted :standard-dark :standard-dark-tinted
   :standard-adwaita :standard-wombat])

(fn hex [color]
  "Convert a palette color to the number used by Neovim highlights."
  (tonumber (color:sub 2) 16))

(deftest T "every upstream variant is a colorscheme with its palette"
  (eq (child.lua_func #(. (require :config.modus) :themes)) themes)
  (local names
    (child.lua_func
      (fn []
        (local names (vim.tbl_keys (. (require :config.modus) :palettes)))
        (table.sort names)
        names)))
  (local sorted (vim.deepcopy themes))
  (table.sort sorted)
  (eq names sorted)
  (each [_ theme (ipairs themes)]
    (eq
      (length (child.api.nvim_get_runtime_file (.. "colors/" theme ".lua") false))
      1
      theme)))

(deftest T "each colorscheme paints its own canvas, background, and a flat gutter"
  (each [_ theme (ipairs themes)]
    (child.cmd (.. "colorscheme " theme))
    (local result
      (child.lua_func
        (fn []
          (local p (. (require :config.modus) :palettes vim.g.colors_name))
          (local normal (vim.api.nvim_get_hl 0 {:name :Normal}))
          {:name vim.g.colors_name
           :background vim.o.background
           :expected_background p.background
           :fg normal.fg
           :bg normal.bg
           :expected_fg (tonumber (p.fg_main:sub 2) 16)
           :expected_bg (tonumber (p.bg_main:sub 2) 16)
           :rgb vim.o.termguicolors
           :flat_gutter
             (and (= (. (vim.api.nvim_get_hl 0 {:name :SignColumn}) :bg) nil)
               (= (. (vim.api.nvim_get_hl 0 {:name :LineNr}) :bg) nil)
               (= (. (vim.api.nvim_get_hl 0 {:name :CursorLineNr}) :bg) nil))})))
    (eq result.name theme)
    (eq result.background result.expected_background theme)
    (eq [result.fg result.bg] [result.expected_fg result.expected_bg] theme)
    (eq result.rgb true)
    (eq result.flat_gutter true theme)))

(deftest T "palettes carry upstream values"
  (fn pick-colors [theme keys]
    "Select the requested keys from one palette."
    (child.lua_func
      (fn [theme keys]
        (local p (. (require :config.modus) :palettes theme))
        (local out [])
        (each [_ key (ipairs keys)]
          (tset out key (. p key)))
        out)
      theme
      keys))
  (local keys [:bg_main :fg_main :keyword :string :comment :fnname])
  (eq (pick-colors :modus-operandi keys)
    {:bg_main "#ffffff"
     :fg_main "#000000"
     :keyword "#531ab6"
     :string "#3548cf"
     :comment "#595959"
     :fnname "#721045"})
  (eq (pick-colors :modus-vivendi keys)
    {:bg_main "#000000"
     :fg_main "#ffffff"
     :keyword "#b6a0ff"
     :string "#79a8ff"
     :comment "#989898"
     :fnname "#feacd0"})
  (eq (pick-colors :standard-light keys)
    {:bg_main "#ffffff"
     :fg_main "#000000"
     :keyword "#800080"
     :string "#8b2252"
     :comment "#b22222"
     :fnname "#0000ff"})
  (eq (pick-colors :standard-wombat [:bg_dim :bg_completion])
    {:bg_dim "#2f2f2f" :bg_completion "#6b4519"})
  (eq (pick-colors :standard-light [:fg_region :bg_prose_code])
    {:fg_region :NONE :bg_prose_code :NONE}))

(deftest T "the builder reads only palette entries every theme defines"
  (local problems
    (child.lua_func
      (fn []
        (local modus (require :config.modus))
        (local problems [])
        (each [name palette (pairs modus.palettes)]
          (local strict
            (setmetatable []
              {:__index (fn [_ key]
                 (local value (. palette key))
                 (if (= value nil) (table.insert problems (.. name ": missing " key))
                   (not (or (= value :NONE) (value:match "^#%x%x%x%x%x%x$")))
                   (table.insert problems (.. name ": bad " key " " value)))
                 value)}))
          (modus.highlights strict)
          (modus.terminal strict))
        problems)))
  (eq problems []))

(deftest T "palette semantics land on the matching groups"
  (child.cmd "colorscheme modus-operandi-tinted")
  (local result
    (child.lua_func
      (fn []
        (local p (. (require :config.modus) :palettes :modus-operandi-tinted))
        (fn hl [name]
          "Read the effective highlight attributes in the child."
          (vim.api.nvim_get_hl 0 {: name :link false}))
        (fn n [color]
          "Convert a hex color to a numeric RGB value."
          (tonumber (color:sub 2) 16))
        {:comment [(= (. (hl :Comment) :fg) (n p.comment)) (. (hl :Comment) :italic)]
         :keyword [(= (. (hl :Keyword) :fg) (n p.keyword)) (. (hl :Keyword) :bold)]
         :visual (= (. (hl :Visual) :bg) (n p.bg_region))
         :search (= (. (hl :Search) :bg) (n p.bg_search_lazy))
         :current (= (. (hl :CurSearch) :bg) (n p.bg_search_current))
         :popup (= (. (hl :Pmenu) :bg) (n p.bg_popup))
         :selected (= (. (hl :PmenuSel) :bg) (n p.bg_completion))
         :bar (= (. (hl :StatusLine) :bg) (n p.bg_mode_line_active))
         :bar_inactive (= (. (hl :StatusLineNC) :bg) (n p.bg_mode_line_inactive))
         :current_number
           [(= (. (hl :CursorLineNr) :fg) (n p.fg_line_number_active))
            (. (hl :CursorLineNr) :bold)]
         :add_sign (= (. (hl :MiniDiffSignAdd) :fg) (n p.bg_added_fringe))
         :diff_line
           [(= (. (hl :diffAdded) :fg) (n p.fg_added))
            (= (. (hl :diffAdded) :bg) (n p.bg_added))]
         :error (= (. (hl :DiagnosticError) :fg) (n p.err))
         :undercurl (= (. (hl :DiagnosticUnderlineWarn) :sp) (n p.underline_warning))
         :hint (= (. (hl :DiagnosticHint) :fg) (n p.info))
         :reference
           [(. (hl :LspReferenceText) :underline)
            (= (. (hl :LspReferenceText) :sp) (n p.border))]
         :key (= (. (hl :WhichKey) :fg) (n p.keybind))
         :heading (= (. (hl "@markup.heading.2") :fg) (n p.fg_heading_2))})))
  (eq result
    {:comment [true nil]
     :keyword [true nil]
     :visual true
     :search true
     :current true
     :popup true
     :selected true
     :bar true
     :bar_inactive true
     :current_number [true true]
     :add_sign true
     :diff_line [true true]
     :error true
     :undercurl true
     :hint true
     :reference [true true]
     :key true
     :heading true}))

(deftest T "selections keep syntax colors and the gutter sits on the canvas"
  (child.cmd "colorscheme standard-light")
  (local p (child.lua_func #(. (require :config.modus) :palettes :standard-light)))
  (local result
    (child.lua_func
      (fn []
        (fn hl [name]
          "Read the effective highlight attributes in the child."
          (vim.api.nvim_get_hl 0 {: name :link false}))
        {:visual_fg (= (. (hl :Visual) :fg) nil)
         :visual_bg (. (hl :Visual) :bg)
         :number_fg (. (hl :LineNr) :fg)
         :number_bg (= (. (hl :LineNr) :bg) nil)
         :current_bg (= (. (hl :CursorLineNr) :bg) nil)
         :signs_bg (= (. (hl :SignColumn) :bg) nil)
         :folds_bg (= (. (hl :FoldColumn) :bg) nil)})))
  (eq result
    {:visual_fg true
     :visual_bg (hex p.bg_region)
     :number_fg (hex p.fg_line_number_inactive)
     :number_bg true
     :current_bg true
     :signs_bg true
     :folds_bg true}))

(deftest T "real Lua captures follow the Modus code mappings"
  (child.cmd "colorscheme modus-vivendi")
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines 0 0 -1 false
        ["local function greet(person)" "  return \"hi \" .. person.name .. 42"
         :end "greet({ name = \"Ada\" })" "print(\"done\")" "-- a comment"])
      (set vim.bo.filetype :lua)
      (vim.treesitter.start)
      (: (vim.treesitter.get_parser) :parse)
      nil))
  (local p (child.lua_func #(. (require :config.modus) :palettes :modus-vivendi)))
  (local samples
    [[0 0 :keyword p.keyword] [0 15 :function p.fnname]
     [0 21 :variable.parameter p.fg_main] [1 10 :string p.string]
     [1 25 :variable.member p.property] [1 33 :number p.number]
     [3 0 :function.call p.fnname_call] [3 6 :constructor p.bracket]
     [4 0 :function.builtin p.builtin] [5 3 :comment p.comment]])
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

(deftest T "semantic modifiers keep declarations distinct from uses"
  (child.cmd "colorscheme modus-vivendi")
  (local p (child.lua_func #(. (require :config.modus) :palettes :modus-vivendi)))
  (local colors
    (child.lua_func
      (fn []
        (vim.tbl_map
          (fn [name] (. (vim.api.nvim_get_hl 0 {: name :link false}) :fg))
          ["@lsp.type.function" "@lsp.typemod.function.declaration"
           "@lsp.typemod.method.definition" "@lsp.typemod.function.defaultLibrary"
           "@lsp.type.variable" "@lsp.typemod.variable.declaration"]))))
  (eq colors
    [(hex p.fnname_call) (hex p.fnname) (hex p.fnname) (hex p.builtin)
     (hex p.fg_main) (hex p.variable)]))

(deftest T "switching between light and dark variants keeps the requested one"
  (each [_ step
   (ipairs
     [[:modus-vivendi :dark 0x000000] [:modus-operandi :light 0xffffff]
      [:standard-dark-tinted :dark 0x182440]
      [:standard-light-tinted :light 0xeeecd9] [:anysphere :dark 0x181818]
      [:modus-operandi-tinted :light 0xfbf7f0]])]
    (child.cmd (.. "colorscheme " (. step 1)))
    (eq
      (child.lua_func
        (fn []
          [vim.g.colors_name vim.o.background
           (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)]))
      step
      (. step 1))))

(deftest T "integrations repaint from the active variant"
  (child.cmd "colorscheme standard-dark-tinted")
  (local p
    (child.lua_func #(. (require :config.modus) :palettes :standard-dark-tinted)))
  (local result
    (child.lua_func
      (fn []
        (fn hl [name]
          "Read the effective highlight attributes in the child."
          (vim.api.nvim_get_hl 0 {: name :link false}))
        {:terminal_background ((. (require :config.termbg) :background))
         :picker (. (hl :FzfLuaFzfNormal) :bg)
         :directory (. (hl :Directory) :fg)
         :mode_badge (. (hl :StatuslineModeNormal) :bg)
         :ansi [vim.g.terminal_color_1 vim.g.terminal_color_15]})))
  (eq result
    {:terminal_background (hex p.bg_main)
     :picker (hex p.bg_popup)
     :directory (hex p.accent_0)
     :mode_badge (hex p.fnname)
     :ansi [p.fg_term_red p.fg_term_white_bright]}))

(deftest T "statusline diff counts stay legible on every Modus bar"
  (local low
    (child.lua_func
      (fn []
        (fn luminance [color]
          "Compute relative luminance from a theme color."
          (var total 0)
          (each [i weight (ipairs [0.2126 0.7152 0.0722])]
            (var v (/ (_G.bit.band (_G.bit.rshift color (* 8 (- 3 i))) 0xff) 255))
            (set v (or (and (<= v 0.03928) (/ v 12.92)) (^ (/ (+ v 0.055) 1.055) 2.4)))
            (set total (+ total (* weight v))))
          total)
        (local low [])
        (each [_ theme (ipairs (. (require :config.modus) :themes))]
          (when (theme:match "^modus")
            (vim.cmd.colorscheme theme)
            (each [_ group
             (ipairs [:StatuslineDiffAdd :StatuslineDiffChange :StatuslineDiffDelete])]
              (local hl (vim.api.nvim_get_hl 0 {:name group :link false}))
              (local a (luminance hl.fg))
              (local b (luminance hl.bg))
              (local ratio (/ (+ (math.max a b) 0.05) (+ (math.min a b) 0.05)))
              (when (< ratio 4.5)
                (table.insert low (string.format "%s %s %.1f" theme group ratio))))))
        low)))
  (eq low []))

(deftest T "the original module paths share the theme and its builder"
  (eq
    (child.lua_func #(= (require :config.modus) (require :config.themes.modus)))
    true)
  (eq
    (child.lua_func
      (fn []
        (= (require :config.modus_highlights) (. (require :config.modus) :highlights))))
    true))

(deftest T "an unknown variant leaves the active theme intact"
  (child.cmd "colorscheme standard-light")
  (local result
    (child.lua_func
      (fn []
        (local (ok err) (pcall (. (require :config.modus) :apply) :missing))
        [ok (string.match (tostring err) "unknown theme missing") vim.g.colors_name
         vim.o.background (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg)])))
  (eq result [false "unknown theme missing" :standard-light :light 0xffffff]))

(deftest T "all variants set the ANSI slots in order without plugin setup"
  (child.restart ["-u" :NONE])
  (child.lua_func
    (fn []
      (vim.opt.runtimepath:prepend (vim.fn.getcwd))
      (set vim.o.background :dark)))
  (each [_ name (ipairs themes)]
    (child.cmd (.. "colorscheme " name))
    (local result
      (child.lua_func
        (fn []
          (local p (. (require :config.themes.modus) :palettes vim.g.colors_name))
          (local actual [])
          (local expected [])
          (each [_ suffix (ipairs ["" :_bright])]
            (each [_ color (ipairs [:black :red :green :yellow :blue :magenta :cyan :white])]
              (table.insert actual (. vim.g (.. :terminal_color_ (length expected))))
              (table.insert expected (. p (.. :fg_term_ color suffix)))))
          {:name vim.g.colors_name
           :actual [vim.o.background (. (vim.api.nvim_get_hl 0 {:name :Normal}) :bg) actual]
           :expected [p.background (tonumber (p.bg_main:sub 2) 16) expected]})))
    (eq result.name name)
    (eq result.actual result.expected name)))

T
