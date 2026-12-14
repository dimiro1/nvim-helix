;; Check the source locations reported for mistakes inside multiline macro calls.
(local fennel (require :fennel))
(local imports "(import-macros {: defkeys : augroup} :fnl.config.macros)
(import-macros {: defhighlights : deftheme} :fnl.config.highlights)
")

(fn reject [location reason form]
  "Require the diagnostic to name the bad declaration inside the enclosing macro."
  (local file "example.fnl")
  (local (ok result) (pcall fennel.compileString (.. imports form) {:filename file}))
  (local expected (.. file ":" location ": Compile error: " reason))
  (assert (and (not ok) (string.find (tostring result) expected 1 true))
          (.. "Expected " expected ", got " (tostring result))))

(reject "5:2" "Choose :buf or :pattern"
  "(augroup :demo
  (autocmd :BufEnter {} [] nil)
  (autocmd :BufWritePre {:buf 0 :pattern :*} [] nil))")

(reject "5:4" "Duplicate mapping: n a"
  "(defkeys
  {:bindings [[:n :a :x :First]
    [:n :a :y :Second]]
   :textobjects [] :motions []})")

(reject "5:5" "Duplicate mapping: x if"
  "(defkeys {:bindings [[:x :if :x :First]]
   :textobjects
    [[:f :function :Function]] :motions []})")

(reject "5:5" "Duplicate mapping: n ]f"
  "(defkeys {:bindings [[:n \"]f\" :x :First]]
   :textobjects [] :motions
    [[:f :function.outer :Function]]})")

(reject "5:2" "Unknown attribute blod"
  "(defhighlights example
  (Normal :fg :text)
  ([Title Label] :blod true))")

(reject "5:2" "Unknown highlight link"
  "(defhighlights example
  (Title :link :Label)
  (Label :link :Missing))")

(reject "5:4" "Duplicate variant"
  "(deftheme :demo
  {:variants
    [:dusk :dusk] :palettes {}})")

(reject "4:2" "Expected 16 terminal colors"
  "(deftheme :demo
  {:background :dark :palette {}})")

(print "Macro error locations verified")
