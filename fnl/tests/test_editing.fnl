;; Exercise editing shortcuts on real text and preserve native motions.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))

(fn set-lines [text col]
  "Replace the child buffer and start on the first line at a zero-based column."
  (child.api.nvim_buf_set_lines 0 0 -1 false text)
  (child.api.nvim_win_set_cursor 0 [1 (or col 0)]))

(fn lines []
  "Read the entire child buffer after an edit."
  (child.api.nvim_buf_get_lines 0 0 -1 false))

(tset T "gS splits and rejoins arguments while respecting nested commas"
  (fn []
    (local original "call(alpha, nested(beta, gamma), \"a,b\")")
    (set-lines [original] 6)
    (child.type_keys "gS")
    (eq (lines) ["call(" "\talpha," "\tnested(beta, gamma)," "\t\"a,b\"" ")"])
    (child.type_keys "gS")
    (eq (lines) [original])))

(tset T "Space q removes a buffer and keeps its windows"
  (fn []
    (local removed (child.api.nvim_get_current_buf))
    (child.cmd "vsplit")
    (local windows (child.api.nvim_list_wins))
    (child.type_keys "<Space>q")
    (eq (child.api.nvim_list_wins) windows)
    (eq (child.fn.buflisted removed) 0)
    (eq (not= (child.api.nvim_get_current_buf) removed) true)))

(tset T "alignment previews assignments on a visual selection"
  (fn []
    (set-lines ["a = 1" "long_name = 2"])
    (child.type_keys "Vj<Space>oa=<CR>")
    (eq (lines) ["a         = 1" "long_name = 2"])))

(tset T "alignment can be canceled without changing the selection text"
  (fn []
    (local original ["a = 1" "long_name = 2"])
    (set-lines original)
    (child.type_keys "Vj<Space>oa=<Esc>")
    (eq (lines) original)))

(fn move-and-undo [keys]
  "Move a line twice, check it remains selected and undo both moves together."
  (local original [:alpha :beta :gamma])
  (set-lines original)
  (child.type_keys keys)
  (eq (lines) [:beta :gamma :alpha])
  (eq (child.fn.mode) "V")
  (child.type_keys "<Esc>u")
  (eq (lines) original))

(tset T "Alt movement preserves the selection and groups moves for undo"
  #(move-and-undo "V<M-j><M-j>"))

(tset T "Space o m moves lines without Alt keys"
  (fn []
    (set-lines [:alpha :beta :gamma])
    (child.type_keys "<Space>omj")
    (eq (lines) [:beta :alpha :gamma])
    (child.type_keys "<Space>omk")
    (eq (lines) [:alpha :beta :gamma])))

(tset T "Space o m moves a selection horizontally and keeps it selected"
  (fn []
    (set-lines ["abcde"] 1)
    (child.type_keys "vl<Space>oml")
    (eq (lines) ["adbce"])
    (eq (child.fn.mode) "v")
    (child.type_keys "<Space>omh")
    (eq (lines) ["abcde"])))

(tset T "Space o m groups consecutive selection moves into one undo step"
  #(move-and-undo "V<Space>omj<Space>omj"))

(tset T "exchange swaps two text objects"
  (fn []
    (set-lines ["one two"])
    (child.type_keys "<Space>oxiw" "w" "<Space>oxiw")
    (eq (lines) ["two one"])))

(tset T "duplication composes with text objects and dot-repeat"
  (fn []
    (set-lines ["one two"])
    (child.type_keys "<Space>odiw")
    (eq (lines) ["oneone two"])
    (child.type_keys ".")
    (eq (lines) ["oneoneoneone two"])))

(tset T "the doubled duplicate operator acts on a line"
  (fn []
    (set-lines ["one" "two"])
    (child.type_keys "<Space>odd")
    (eq (lines) ["one" "one" "two"])))

(tset T "replace uses the selected register"
  (fn []
    (set-lines ["old name"])
    (child.fn.setreg "a" "new")
    (child.type_keys "\"a<Space>oriw")
    (eq (lines) ["new name"])))

(tset T "sort handles comma-separated items inside a text object"
  (fn []
    (set-lines ["(charlie, alpha, bravo)"] 3)
    (child.type_keys "<Space>osi(")
    (eq (lines) ["(alpha, bravo, charlie)"])))

(tset T "evaluate replaces a selected Lua expression with its result"
  (fn []
    (set-lines ["6 * 7"])
    (child.type_keys "v$<Space>o=")
    (eq (lines) ["42"])))

(tset T "new text operations preserve native ga, gm, gs and gx"
  (fn []
    (each [_ lhs (ipairs ["ga" "gm" "gs" "gX"])]
      (eq (child.fn.maparg lhs :n) "" lhs))
    (local desc (child.lua_func #(. (vim.fn.maparg "gx" :n false true) :desc)))
    (eq (not= nil (desc:find "Opens filepath or URI" 1 true)) true)))

(tset T "pattern highlighting matches whole markers and previews hex colors"
  (fn []
    (set-lines ["TODO TODOING MYTODO FIXME HACK NOTE #87c3ff"])
    (fn highlighters []
      "Wait for the five expected highlights and return their names."
      (local patterns (require :mini.hipatterns))
      (patterns.update)
      (vim.wait 1000 #(= (length (patterns.get_matches)) 5))
      (icollect [_ hit (ipairs (patterns.get_matches))] hit.highlighter))
    (local matches (child.lua_func highlighters))
    (table.sort matches)
    (eq matches [:fixme :hack :hex_color :note :todo])))

T
