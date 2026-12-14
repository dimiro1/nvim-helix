;; Show the actual text when a literal or Lua pattern is missing.
(local test (require :mini.test))

(fn context [actual expected]
  "Quote both strings so whitespace and empty values are visible on failure."
  (.. "Expected: " (vim.inspect expected) "\nActual:   " (vim.inspect actual)))

(local contains
  (test.new_expectation "literal substring"
    (fn [text literal] (and (= (type text) :string) (text:find literal 1 true)))
    context))

(local matches
  (test.new_expectation "Lua pattern"
    (fn [text pattern] (and (= (type text) :string) (text:find pattern)))
    context))

{:eq test.expect.equality :neq test.expect.no_equality : contains : matches}
