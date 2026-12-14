;; Check mapping expansion and diagnose conflicting keys before startup.
(import-macros {: defkeys} :fnl.config.macros)
(local fennel (require :fennel))

;; Keep the Lua row format, including an explicit false for encoded keys.
(local rows
  (defkeys {:bindings [[:i "<CR>" "x" "Enter" {:expr true :replace_keycodes false}]
                       [:n "gc" "gcc" "Comment" {:remap true}]
                       [:x "gc" "gc" "Comment selection"]]
            :textobjects [] :motions []}))
(assert (= true (. rows 1 :expr)))
(assert (= false (. rows 1 :replace_keycodes)))
(assert (= true (. rows 2 :remap)))
(assert (= nil (. rows 3 :remap)))

(fn reject [bindings reason]
  "Check the compiler diagnostic for an invalid keymap declaration."
  (local src (.. "(import-macros {: defkeys} :fnl.config.macros)"
                 "(defkeys {:bindings [" bindings "] :textobjects [[:f :function :Function]] :motions []})"))
  (local (ok result) (pcall fennel.compileString src))
  (assert (and (not ok) (string.find (tostring result) reason 1 true))
          (.. bindings " should fail with " reason ", got " (tostring result))))

(reject "[[:n :x] :if :x :Duplicate]" "Duplicate mapping: x if")
(reject "[:n :x :x :Example {:expr :yes}]" "Expected boolean for expr")
(reject "[:n :x :x :Example {:rempa true}]" "Unknown mapping option")
(reject "[:n :x :x :Example []]" "Expected mapping options")
(reject "[:n :x :x :Example {} {}]" "Expected [modes lhs action desc options?]")
(print "Keymap declarations verified")
