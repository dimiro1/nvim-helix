;; Compare text and changing editor state with MiniTest's failure reports.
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

(fn eventually [read expected timeout-ms]
  "Poll a read-only function until its value matches, showing the last value on timeout."
  (local timeout (or timeout-ms 5000))
  (var actual nil)
  (fn ready? []
    "Keep the last observation so a failure never needs an extra read."
    (set actual (read))
    (vim.deep_equal actual expected))
  (local (ok reason) (vim.wait timeout ready? 20))
  (when (= reason -2) (error "Interrupted while waiting for the expected value"))
  (or ok (test.expect.equality actual expected
           {:fail_reason (.. "Expected value within " timeout " ms")})))

{:eq test.expect.equality :neq test.expect.no_equality : contains : matches : eventually}
