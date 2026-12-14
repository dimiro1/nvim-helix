(import-macros {: set-options} :fnl.config.macros)
(local fennel (require :fennel))

(local writes [])
(local vim
  {:o (setmetatable {} {:__newindex (fn [_ key value] (table.insert writes [key value]))})
   :opt {:shortmess {:append (fn [_ flags] (table.insert writes [:append flags]))}}})

(set-options
  (enable number relativenumber)
  (disable showmode)
  (shortmess "I")
  (append shortmess "cS")
  (completeopt [:menuone :noselect])
  (tabstop (+ 2 2)))

(local expected [[:number true] [:relativenumber true] [:showmode false]
                 [:shortmess "I"] [:append "cS"] [:completeopt [:menuone :noselect]] [:tabstop 4]])
(assert (= (fennel.view writes) (fennel.view expected)))

(fn reject [forms message]
  "Check that invalid declarations fail during expansion with an actionable diagnostic."
  (local src (.. "(import-macros {: set-options} :fnl.config.macros) (set-options " forms ")"))
  (local (ok result) (pcall fennel.compileString src))
  (assert (and (not ok) (string.find (tostring result) message 1 true)) (tostring result)))

(reject ":number" "Expected an option declaration")
(reject "(enable)" "Expected at least one boolean option")
(reject "(disable :showmode)" "Invalid option name")
(reject "(vim.o.tabstop 4)" "Invalid option name")
(reject "(enable number) (number false)" "Duplicate option: number")
(reject "(disable wrap) (enable wrap)" "Duplicate option: wrap")
(reject "(tabstop)" "Expected (option value)")
(reject "(tabstop 2 4)" "Expected (option value)")
(reject "(append shortmess)" "Expected (append option value)")
(print "Option declarations verified")
