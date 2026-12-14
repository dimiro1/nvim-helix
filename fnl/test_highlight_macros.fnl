;; Check generated highlight groups and reject invalid theme declarations.
(local fennel (require :fennel))
(import-macros {: defhighlights} :fnl.config.highlights)

(defhighlights example
  (Keyword :link :Statement)
  (defsemantic :keyword Statement "@keyword")
  ([Title Label] :fg :text :bold true)
  (MatchParen :sp :accent :underline (present :accent)))

(local groups (example {:keyword "#123456" :text "#abcdef" :accent "NONE"}))
(assert (= groups.Keyword.link "Statement"))
(assert (= groups.Statement.fg (. groups "@keyword" :fg) "#123456"))
(assert (and groups.Title.bold groups.Label.bold (= groups.Label.fg "#abcdef")))
(assert (not= groups.Title groups.Label))
(assert (= false groups.MatchParen.underline))
(assert (= true (. (example {:accent "#123456"}) :MatchParen :underline)))

(fn reject-source [forms expected]
  "Check the compiler diagnostic for an invalid theme or highlight declaration."
  (local source (.. "(import-macros {: defhighlights : deftheme} :fnl.config.highlights) " forms))
  (local (ok result) (pcall fennel.compileString source))
  (assert (and (not ok) (string.find (tostring result) expected 1 true))
          (.. forms " should fail with " expected ", got " (tostring result))))

(fn reject [forms expected]
  "Compile a rejected group inside a complete highlight builder."
  (reject-source (.. "(defhighlights example " forms ") example") expected))

(reject "(defsemantic :text Normal Title) (normal :fg :text)" "Duplicate highlight")
(reject "(Normal :fg :text :fg :dim)" "Duplicate fg")
(reject "(Normal :blod true)" "Unknown attribute")
(reject "(Title :bold :yes)" "Expected boolean")
(reject "(Title :fg)" "Missing attribute value")
(reject "(Title :fg \"#abc\")" "Invalid palette role")
(reject "(Title :link :Normal :bold true)" "Link mixed with styles")
(reject "([Title Label] :link :Missing)" "Unknown highlight link")
(reject "(Title :link :Label) (Label :link :Title)" "Highlight link cycle")
(reject "(defsemantic :text)" "Empty semantic family")
(reject "([] :bold true)" "Empty highlight family")

(reject-source "(deftheme \"../bad\" {})" "Invalid colorscheme name")
(reject-source "(deftheme :demo {:backgrond :dark})" "Unknown theme option")
(reject-source "(deftheme :demo {:background :dim})" "Expected :dark or :light")
(reject-source "(deftheme :demo {:background :dark})" "Missing theme palette")
(reject-source "(deftheme :demo {:palettes {}})" "Expected a nonempty :variants vector")
(reject-source "(deftheme :demo {:variants [] :palettes {}})" "Expected a nonempty :variants vector")
(reject-source "(deftheme :demo {:variants [:dusk]})" "Missing :palettes")
(reject-source "(deftheme :demo {:variants [:dusk] :palette {} :palettes {}})" "Use :palettes alone")
(reject-source "(deftheme :demo {:variants [:dusk :dusk] :palettes {}})" "Duplicate variant")
(reject-source "(deftheme :demo {:variants [\"../bad\"] :palettes {}})" "Invalid colorscheme name")
(reject-source "(deftheme :demo {:background :light :palette {} :terminal [:fg]})"
               "Expected 16 terminal colors")
(local header (.. "(deftheme :demo {:background :light :palette {} :terminal ["
                  (string.rep ":fg " 15)))
(reject-source (.. header "\"#abc\"]})") "Invalid palette role")
(reject-source (.. header ":bg]} (Normal :link :Missing))") "Unknown highlight link")
(print "Highlight macro validation verified")
