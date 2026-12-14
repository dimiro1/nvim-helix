;; Exercise editing shortcuts on real text and preserve native motions.
(import-macros {: deftest} :fnl.tests.macros)
(local (T child) (dofile "tests/helpers/editor.lua"))
(local {: eq : eventually} (dofile "tests/helpers/expect.lua"))

(fn set-lines [text col]
  "Replace the child buffer and start on the first line at a zero-based column."
  (child.api.nvim_buf_set_lines 0 0 -1 false text)
  (child.api.nvim_win_set_cursor 0 [1 (or col 0)]))

(fn lines []
  "Read the entire child buffer after an edit."
  (child.api.nvim_buf_get_lines 0 0 -1 false))

(deftest T "gS splits and rejoins arguments while respecting nested commas"
  (local original "call(alpha, nested(beta, gamma), \"a,b\")")
  (set-lines [original] 6)
  (child.type_keys "gS")
  (eq (lines) ["call(" "\talpha," "\tnested(beta, gamma)," "\t\"a,b\"" ")"])
  (child.type_keys "gS")
  (eq (lines) [original]))

(deftest T "Space q removes a buffer and keeps its windows"
  (local removed (child.api.nvim_get_current_buf))
  (child.cmd "vsplit")
  (local windows (child.api.nvim_list_wins))
  (child.type_keys "<Space>q")
  (eq (child.api.nvim_list_wins) windows)
  (eq (child.fn.buflisted removed) 0)
  (eq (not= (child.api.nvim_get_current_buf) removed) true))

(deftest T "alignment previews assignments on a visual selection"
  (set-lines ["a = 1" "long_name = 2"])
  (child.type_keys "Vj<Space>oa=<CR>")
  (eq (lines) ["a         = 1" "long_name = 2"]))

(deftest T "alignment can be canceled without changing the selection text"
  (local original ["a = 1" "long_name = 2"])
  (set-lines original)
  (child.type_keys "Vj<Space>oa=<Esc>")
  (eq (lines) original))

(fn move-and-undo [keys]
  "Move a line twice, check it remains selected and undo both moves together."
  (local original [:alpha :beta :gamma])
  (set-lines original)
  (child.type_keys keys)
  (eq (lines) [:beta :gamma :alpha])
  (eq (child.fn.mode) "V")
  (child.type_keys "<Esc>u")
  (eq (lines) original))

(deftest T "Alt movement preserves the selection and groups moves for undo"
  (move-and-undo "V<M-j><M-j>"))

(deftest T "Space o m moves lines without Alt keys"
  (set-lines [:alpha :beta :gamma])
  (child.type_keys "<Space>omj")
  (eq (lines) [:beta :alpha :gamma])
  (child.type_keys "<Space>omk")
  (eq (lines) [:alpha :beta :gamma]))

(deftest T "Space o m moves a selection horizontally and keeps it selected"
  (set-lines ["abcde"] 1)
  (child.type_keys "vl<Space>oml")
  (eq (lines) ["adbce"])
  (eq (child.fn.mode) "v")
  (child.type_keys "<Space>omh")
  (eq (lines) ["abcde"]))

(deftest T "Space o m groups consecutive selection moves into one undo step"
  (move-and-undo "V<Space>omj<Space>omj"))

(deftest T "exchange swaps two text objects"
  (set-lines ["one two"])
  (child.type_keys "<Space>oxiw" "w" "<Space>oxiw")
  (eq (lines) ["two one"]))

(deftest T "duplication composes with text objects and dot-repeat"
  (set-lines ["one two"])
  (child.type_keys "<Space>odiw")
  (eq (lines) ["oneone two"])
  (child.type_keys ".")
  (eq (lines) ["oneoneoneone two"]))

(deftest T "the doubled duplicate operator acts on a line"
  (set-lines ["one" "two"])
  (child.type_keys "<Space>odd")
  (eq (lines) ["one" "one" "two"]))

(deftest T "replace uses the selected register"
  (set-lines ["old name"])
  (child.fn.setreg "a" "new")
  (child.type_keys "\"a<Space>oriw")
  (eq (lines) ["new name"]))

(deftest T "sort handles comma-separated items inside a text object"
  (set-lines ["(charlie, alpha, bravo)"] 3)
  (child.type_keys "<Space>osi(")
  (eq (lines) ["(alpha, bravo, charlie)"]))

(deftest T "evaluate replaces a selected Lua expression with its result"
  (set-lines ["6 * 7"])
  (child.type_keys "v$<Space>o=")
  (eq (lines) ["42"]))

(deftest T "new text operations preserve native ga, gm, gs and gx"
  (each [_ lhs (ipairs ["ga" "gm" "gs" "gX"])]
    (eq (child.fn.maparg lhs :n) "" lhs))
  (local desc (child.lua_func #(. (vim.fn.maparg "gx" :n false true) :desc)))
  (eq (not= nil (desc:find "Opens filepath or URI" 1 true)) true))

(deftest T "pattern highlighting matches whole markers and previews hex colors"
  (set-lines ["TODO TODOING MYTODO FIXME HACK NOTE #87c3ff"])
  (child.lua_func #((. (require :mini.hipatterns) :update)))
  (fn highlighters []
    "Read the current highlight names in a stable order."
    (local patterns (require :mini.hipatterns))
    (local names (icollect [_ hit (ipairs (patterns.get_matches))] hit.highlighter))
    (table.sort names)
    names)
  (eventually #(child.lua_func highlighters) [:fixme :hack :hex_color :note :todo] 1000))

T
