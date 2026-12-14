;; Check that virtual notes stay anchored as text and selections change.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local R (require :config.annotate.render))
(local {: eq : neq} (dofile "tests/helpers/expect.lua"))
(local child (test.new_child_neovim))

(fn restart []
  "Give each renderer test its own ten-line scratch buffer."
  (child.restart ["-u" "init.lua"])
  (child.lua_func
    (fn []
      (set _G.R (require :config.annotate.render))
      (set _G.buf (vim.api.nvim_create_buf false true))
      (local lines [])
      (for [i 1 10]
        (tset lines i (.. "line " i)))
      (vim.api.nvim_buf_set_lines _G.buf 0 -1 false lines)
      nil))
  nil)

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))

(fn marks []
  "Read annotation marks with their display details."
  (child.lua_func
    #(vim.api.nvim_buf_get_extmarks _G.buf _G.R.ns 0 -1 {:details true})))

(deftest T "both module paths share the renderer"
  (eq (= (require :config.annotate_render) R) true))

(deftest T "standalone renderer resolves buffer zero before switching buffers"
  (child.restart ["-u" :NONE "-n"])
  (child.lua_func
    (fn []
      (local render (dofile "lua/config/annotate/render.lua"))
      (local api vim.api)
      (local first (api.nvim_get_current_buf))
      (local range {:start_row 0 :end_row 0})
      (render.place 0 {:line 1 :summary :first :detail "a"} range)
      (render.attach 0)
      (assert (and (. render.attached first) (= (length (render.notes first)) 1)))
      (api.nvim_set_current_buf (api.nvim_create_buf false true))
      (assert (= (length (render.notes 0)) 0))
      (render.place 0 {:line 1 :summary :second :detail "b"} range)
      (render.clear 0)
      (assert (= (. (render.notes first) 1 :summary) :first))
      (api.nvim_buf_delete first {:force true})
      (assert (and (= (. render.attached first) nil) (= (. render.state first) nil)))
      nil)))

(deftest T "standalone renderer clears both marks and state on reload"
  (child.restart ["-u" :NONE "-n"])
  (child.lua_func
    (fn []
      (local render (dofile "lua/config/annotate/render.lua"))
      (vim.cmd.edit "tests/test_annotate_render.lua")
      (local file (vim.api.nvim_get_current_buf))
      (render.place file {:line 1 :summary :note :detail :detail}
        {:start_row 0 :end_row 1})
      (render.attach file)
      (vim.cmd "edit!")
      (assert (and (= (. render.state file) nil) (= (. render.attached file) nil)))
      (assert (= (length (vim.api.nvim_buf_get_extmarks file render.ns 0 -1 [])) 0))
      nil)))

(set T.virt_lines (test.new_set))
(local base {:line 3 :symbol "f" :summary "S" :detail "D"})
(local compact {:expanded false :indent 4})

(deftest T.virt_lines "compact renders the summary"
  (eq (R.virt_lines base compact) [[["    ┊ S" :AnnotateNote]]]))

(deftest T.virt_lines "stale uses the stale group"
  (local note (vim.tbl_extend :force base {:stale true}))
  (eq (. (R.virt_lines note compact) 1 1 2) :AnnotateStale))

(deftest T.virt_lines "overview uses the overview group"
  (local note (vim.tbl_extend :force base {:line 0}))
  (eq (. (R.virt_lines note compact) 1 1 2) :AnnotateOverview))

(deftest T.virt_lines "expanded supplies the full indented detail to the window"
  (local detail (.. (string.rep "word " 40) :end))
  (local note (vim.tbl_extend :force base {: detail}))
  (eq (R.virt_lines note {:expanded true :indent 2})
    [[[(.. "  ┊ " detail) :AnnotateNote]]]))

(deftest T.virt_lines "collapses newlines in the summary"
  (local note (vim.tbl_extend :force base {:summary "one\ntwo\n\n  three"}))
  (eq (R.virt_lines note compact) [[["    ┊ one two three" :AnnotateNote]]]))

(deftest T.virt_lines "collapses newlines in the detail"
  (local note (vim.tbl_extend :force base {:detail "one\ntwo"}))
  (eq (R.virt_lines note {:expanded true :indent 0})
    [[["┊ one two" :AnnotateNote]]]))

(set T.anchor (test.new_set))

(deftest T.anchor "finds the symbol near the reported line"
  (eq
    (R.anchor ["x" "" "def place_order():"]
      {:line 1 :symbol :place_order :summary "" :detail ""})
    2))

(deftest T.anchor "rejects a partial-word match"
  (eq
    (R.anchor ["x" "" "def place_order():"]
      {:line 3 :symbol :order :summary "" :detail ""})
    nil))

(deftest T.anchor "returns nil past the end of the buffer"
  (eq (R.anchor ["a" "b" "c"] {:line 99 :symbol "a" :summary "" :detail ""}) nil))

(deftest T.anchor "overview anchors at row 0"
  (eq (R.anchor ["a" "b"] {:line 0 :symbol :zzz :summary "" :detail ""}) 0))

(deftest T.anchor "prefers the closest row"
  (local lines [:foo "x" "x" "x" :foo "x"])
  (eq (R.anchor lines {:line 4 :symbol :foo :summary "" :detail ""}) 4))

(deftest T.anchor "matches punctuation literally and breaks ties toward the earlier row"
  (local lines ["(async-fn one [])" "(asyncfn two [])" "(async-fn three [])"])
  (eq (R.anchor lines {:line 2 :symbol :async-fn}) 0))

(deftest T.anchor "ignores matches more than 3 rows away"
  (local lines [:foo "x" "x" "x" "x" "x"])
  (eq (R.anchor lines {:line 6 :symbol :foo :summary "" :detail ""}) nil))

(set T.place (test.new_set))

(deftest T.place "sets virt_lines_above marks"
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 3 :symbol :line :summary "A" :detail "a"}
        {:start_row 2 :end_row 3})
      (_G.R.place _G.buf {:line 6 :symbol :line :summary "B" :detail "b"}
        {:start_row 5 :end_row 6})
      nil))
  (local m (marks))
  (eq (length m) 2)
  (eq (. m 1 2) 2)
  (eq (. m 1 4 :virt_lines_above) true)
  (eq (. m 1 4 :end_row) 3)
  (eq (. m 2 4 :virt_lines_above) true))

(deftest T.place "uses the indent of the start row"
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 2 3 false ["    indented"])
      (_G.R.place _G.buf {:line 3 :symbol :indented :summary "A" :detail "a"}
        {:start_row 2 :end_row 2})
      nil))
  (eq (. (marks) 1 4 :virt_lines 1 1 1) "    ┊ A"))

(deftest T.place "keeps state by mark id"
  (local id
    (child.lua_func
      (fn []
        (_G.R.place _G.buf {:line 3 :symbol :line :summary "A" :detail "a"}
          {:start_row 2 :end_row 2}))))
  (eq (child.lua_func (fn [id] (. _G.R.state _G.buf :notes id :summary)) id) "A"))

(deftest T.place "notes follow edits above them"
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 3 :symbol :line :summary "A" :detail "a"}
        {:start_row 2 :end_row 3})
      (vim.api.nvim_buf_set_lines _G.buf 0 0 false [:n1 :n2])
      nil))
  (local n (child.lua_func #(_G.R.notes _G.buf)))
  (eq (. n 1 :line) 5)
  (eq (. n 1 :end_line) 6))

(deftest T.place "a file note does not replace a deep note"
  (local res
    (child.lua_func
      (fn []
        (_G.R.place _G.buf
          {:line 3 :symbol :line :summary :deep :detail "d" :scope :deep}
          {:start_row 2 :end_row 2})
        (local second
          (_G.R.place _G.buf
            {:line 3 :symbol :line :summary :file :detail "f" :scope :file}
            {:start_row 2 :end_row 2}))
        {:second (= second nil)
         :summary (. (_G.R.notes _G.buf) 1 :summary)
         :count (length (_G.R.notes _G.buf))})))
  (eq res {:second true :summary :deep :count 1}))

(deftest T.place "another note replaces an older one on the row"
  (local res
    (child.lua_func
      (fn []
        (_G.R.place _G.buf
          {:line 3 :symbol :line :summary :old :detail "d" :scope :file}
          {:start_row 2 :end_row 2})
        (_G.R.place _G.buf
          {:line 3 :symbol :line :summary :new :detail "d" :scope :deep}
          {:start_row 2 :end_row 2})
        {:summary (. (_G.R.notes _G.buf) 1 :summary)
         :count (length (_G.R.notes _G.buf))
         :marks (length (vim.api.nvim_buf_get_extmarks _G.buf _G.R.ns 0 -1 []))})))
  (eq res {:summary :new :count 1 :marks 1}))

(deftest T.place "replaces an older note whose extmark moved away from column zero"
  (local got
    (child.lua_func
      (fn []
        (local range {:start_row 2 :end_row 2})
        (local old
          (_G.R.place _G.buf
            {:line 3 :symbol :line :summary :old :detail "d" :scope :file}
            range))
        (vim.api.nvim_buf_set_text _G.buf 2 0 2 0 ["  "])
        (local col (. (vim.api.nvim_buf_get_extmark_by_id _G.buf _G.R.ns old []) 2))
        (_G.R.place _G.buf
          {:line 3 :symbol :line :summary :new :detail "d" :scope :file}
          range)
        (local notes (_G.R.notes _G.buf))
        [col (length notes) (. notes 1 :summary)])))
  (eq got [2 1 :new]))

(deftest T.place "clamps an out-of-range end_row"
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 0 -1 false ["a" "b" "c"])
      (_G.R.place _G.buf {:line 2 :symbol "b" :summary "A" :detail "a"}
        {:start_row 1 :end_row 9})
      nil))
  (eq (. (marks) 1 4 :end_row) 2))

(deftest T.place "overview and a row-0 symbol note coexist"
  (local res
    (child.lua_func
      (fn []
        (fn count []
          "Count annotation marks in the test buffer."
          (length (vim.api.nvim_buf_get_extmarks _G.buf _G.R.ns 0 -1 [])))
        (_G.R.place _G.buf {:line 1 :symbol :line :summary :sym :detail "d"}
          {:start_row 0 :end_row 0})
        (_G.R.place _G.buf {:line 0 :symbol "" :summary :ov1 :detail "d"}
          {:start_row 0 :end_row 0})
        (local c1 (count))
        (_G.R.place _G.buf {:line 0 :symbol "" :summary :ov2 :detail "d"}
          {:start_row 0 :end_row 0})
        (local sums (vim.tbl_map (fn [x] x.summary) (_G.R.notes _G.buf)))
        (table.sort sums)
        {: c1 :c2 (count) : sums})))
  (eq res {:c1 2 :c2 2 :sums [:ov2 :sym]}))

(deftest T.virt_lines "expanded falls back to the summary when the detail is blank"
  (local out
    (R.virt_lines {:line 3 :symbol "f" :summary :Sum :detail "  \n "}
      {:expanded true :indent 0}))
  (eq (length out) 1)
  (eq (. out 1 1 1) "┊ Sum"))

(set T.finish (test.new_set))

(deftest T.finish "rolls back successive replacements to the original mark after an edit"
  (child.lua_func
    (fn []
      (local range {:start_row 2 :end_row 4})
      (fn place [text provisional]
        "Place a note with the requested text and provisional state."
        (_G.R.place _G.buf {:line 3 :summary text :detail "d" :scope :file} range
          provisional))
      (set _G.original (place :saved))
      (_G.R.attach _G.buf)
      (place :draft true)
      (place :later true)
      (assert
        (and (= (length (_G.R.notes _G.buf)) 1)
          (= (. (_G.R.notes _G.buf) 1 :summary) :later)))
      (vim.api.nvim_buf_set_lines _G.buf 0 0 false [:inserted])
      (_G.R.finish _G.buf false)
      nil))
  (local m (marks))
  (eq (length m) 1)
  (eq (. m 1 1) (child.lua_func (fn [] _G.original)))
  (eq (. m 1 4 :virt_lines 1 1 1) "┊ saved")
  (local note (child.lua_func #(. (_G.R.notes _G.buf) 1)))
  (eq [note.line note.end_line] [4 6]))

(deftest T.finish "a complete file run drops omitted file notes and keeps deep notes"
  (child.lua_func
    (fn []
      (fn place [row scope text provisional]
        "Place a note with the requested text and provisional state."
        (_G.R.place _G.buf {:line (+ row 1) : scope :summary text :detail "d"}
          {:start_row row :end_row row}
          provisional)
        nil)
      (place 1 :file :omitted)
      (place 2 :file :old)
      (place 3 :deep :deep)
      (place 2 :file :new true)
      (_G.R.finish _G.buf true true)
      (_G.R.finish _G.buf false)
      nil))
  (eq (length (marks)) 2)
  (eq (child.lua_func #(vim.tbl_map (fn [n] n.summary) (_G.R.notes _G.buf)))
    [:new :deep]))

(set T.refresh (test.new_set))

(fn setup-win [nlines]
  "Fill the current window with numbered lines."
  (set child.o.lines 40)
  (set child.o.columns 80)
  (child.lua_func
    (fn [line-count]
      (local lines [])
      (for [i 1 line-count]
        (tset lines i (.. "line " i)))
      (vim.api.nvim_buf_set_lines _G.buf 0 -1 false lines)
      (vim.api.nvim_set_current_buf _G.buf)
      nil)
    (or nlines 30))
  nil)

(local LONG (string.rep "detail words " 15))

(fn place-nested []
  "Place two overlapping notes and return their IDs."
  (child.lua_func
    (fn [detail]
      (local o
        (_G.R.place _G.buf {:line 3 :symbol :line :summary :outer :detail detail}
          {:start_row 2 :end_row 20}))
      (local i
        (_G.R.place _G.buf {:line 6 :symbol :line :summary :inner :detail detail}
          {:start_row 5 :end_row 8}))
      [o i])
    LONG))

(fn vcount [row]
  "Count virtual lines attached to the requested row."
  (child.lua_func
    (fn [row]
      (.
        (vim.api.nvim_win_text_height 0 {:start_row row :end_row row :end_vcol 0})
        :fill))
    row))

(fn cursor-refresh [row]
  "Move the cursor and redraw the visible annotations."
  (child.lua_func
    (fn [row]
      (vim.api.nvim_win_set_cursor 0 [row 0])
      (_G.R.refresh 0)
      nil)
    row)
  nil)

(deftest T.refresh "expands the innermost note under the cursor"
  (setup-win)
  (local ids (place-nested))
  (cursor-refresh 6)
  (eq (> (vcount 5) 1) true)
  (eq (vcount 2) 1)
  (eq (child.lua_func #(. _G.R.state _G.buf :expanded)) (. ids 2)))

(deftest T.refresh "moving to the outer range swaps the expansion"
  (setup-win)
  (place-nested)
  (cursor-refresh 6)
  (cursor-refresh 15)
  (eq (> (vcount 2) 1) true)
  (eq (vcount 5) 1))

(deftest T.refresh "outside every note collapses all"
  (setup-win)
  (place-nested)
  (cursor-refresh 6)
  (cursor-refresh 25)
  (eq (vcount 2) 1)
  (eq (vcount 5) 1)
  (eq (child.lua_func #(. _G.R.state _G.buf :expanded)) vim.NIL))

(deftest T.refresh "wraps a note above line 1 to each split width even with nowrap"
  (setup-win)
  (local counts
    (child.lua_func
      (fn []
        (local wide (vim.api.nvim_get_current_win))
        (vim.cmd.vsplit)
        (local narrow (vim.api.nvim_get_current_win))
        (vim.cmd "vertical resize 18")
        (tset (. vim.wo narrow) :wrap false)
        (_G.R.place _G.buf
          {:line 1 :symbol :line :summary "S" :detail (string.rep "word " 28)}
          {:start_row 0 :end_row 9})
        (local result [])
        (each [_ win (ipairs [wide narrow])]
          (_G.R.refresh win)
          (local height
            (. (vim.api.nvim_win_text_height win {:start_row 0 :end_row 0 :end_vcol 0}) :fill))
          (table.insert result
            [height (. (vim.api.nvim_win_call win vim.fn.winsaveview) :topfill)]))
        result)))
  (eq (> (. counts 1 1) 1) true)
  (eq (> (. counts 2 1) (. counts 1 1)) true)
  (eq (. counts 1 2) (. counts 1 1))
  (eq (. counts 2 2) (. counts 2 1)))

(deftest T.refresh "shows a long multibyte word across the screen rows above line 1"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf
        {:line 1 :symbol :line :summary "S" :detail (.. (string.rep "日" 85) :end)}
        {:start_row 0 :end_row 9})
      nil))
  (cursor-refresh 1)
  (local height (vcount 0))
  (eq (> height 2) true)
  (local rows (. (child.get_screenshot) :text))
  (var count 0)
  (for [i 1 height]
    (local (_ characters) (string.gsub (table.concat (. rows i)) "日" ""))
    (set count (+ count characters)))
  (eq count 85)
  (eq (not= (string.find (table.concat (. rows height)) :end 1 true) nil) true)
  (eq
    (not= (string.find (table.concat (. rows (+ height 1))) "line 1" 1 true) nil)
    true))

(deftest T.refresh "reveals the overview then the symbol note above line 1"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf
        {:line 0 :symbol "" :summary :OV :detail "OVERVIEW detail"}
        {:start_row 0 :end_row 0})
      (_G.R.place _G.buf {:line 1 :symbol :line :summary :SYMBOL :detail :sd}
        {:start_row 0 :end_row 10})
      (vim.cmd "normal! gg")
      (_G.R.refresh 0)
      nil))
  (local rows (. (child.get_screenshot) :text))
  (eq (not= (string.find (table.concat (. rows 1)) :OVERVIEW 1 true) nil) true)
  (eq (not= (string.find (table.concat (. rows 2)) :SYMBOL 1 true) nil) true)
  (eq (not= (string.find (table.concat (. rows 3)) "line 1" 1 true) nil) true))

(deftest T.refresh "keeps the overview on top when the symbol note was placed first"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 1 :symbol :line :summary :SYMBOL :detail :sd}
        {:start_row 0 :end_row 10})
      (_G.R.place _G.buf {:line 0 :symbol "" :summary :OVERVIEW :detail :od}
        {:start_row 0 :end_row 0})
      (vim.cmd "normal! gg")
      (vim.api.nvim_win_set_cursor 0 [5 0])
      (_G.R.refresh 0)
      nil))
  (local rows (. (child.get_screenshot) :text))
  (eq (not= (string.find (table.concat (. rows 1)) :OVERVIEW 1 true) nil) true)
  (eq
    (or (not= (string.find (table.concat (. rows 2)) :SYMBOL 1 true) nil)
      (not= (string.find (table.concat (. rows 2)) :sd 1 true) nil))
    true))

(deftest T.refresh "scrolling down from the top moves the view, and returning reveals again"
  (setup-win 100)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 0 :symbol "" :summary :OV :detail :od}
        {:start_row 0 :end_row 0})
      (_G.R.place _G.buf {:line 1 :symbol :line :summary :SYM :detail :sd}
        {:start_row 0 :end_row 3})
      (vim.api.nvim_win_set_cursor 0 [1 0])
      (_G.R.refresh 0)
      nil))
  (fn view []
    "Read the current editor state for comparison."
    (child.lua_func
      (fn []
        (local v (vim.fn.winsaveview))
        [v.topline v.topfill])))
  (eq (view) [1 2])
  (local seen [])
  (for [_ 1 3]
    (child.type_keys "<C-e>")
    (table.insert seen (view)))
  (eq seen [[1 1] [1 0] [2 0]])
  (child.type_keys "<C-y>")
  (eq (view) [1 2])
  (child.type_keys "<C-e>" "<C-e>" "<C-e>" "20j" :gg)
  (eq (view) [1 2])
  (child.type_keys "<C-e>" "10j" "10k")
  (eq (view) [1 2]))

(deftest T.refresh "does not touch topfill when scrolled past line 1"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 0 :symbol "" :summary :OV :detail :od}
        {:start_row 0 :end_row 0})
      (vim.api.nvim_win_set_cursor 0 [15 0])
      (vim.fn.winrestview {:topline 10})
      (_G.R.refresh 0)
      nil))
  (eq (child.lua_func #(. (vim.fn.winsaveview) :topfill)) 0)
  (eq (child.lua_func #(. (vim.fn.winsaveview) :topline)) 10))

(set T.mark_stale (test.new_set))

(deftest T.mark_stale "flags only notes intersecting an edit"
  (setup-win)
  (local ids
    (child.lua_func
      (fn []
        (local a
          (_G.R.place _G.buf {:line 6 :symbol :line :summary "A" :detail "a"}
            {:start_row 5 :end_row 8}))
        (local b
          (_G.R.place _G.buf {:line 13 :symbol :line :summary "B" :detail "b"}
            {:start_row 12 :end_row 14}))
        (_G.R.attach _G.buf)
        (_G.R.attach _G.buf)
        (vim.api.nvim_buf_set_lines _G.buf 6 7 false [:changed])
        (vim.wait 1000 (fn [] (= (. _G.R.state _G.buf :notes a :stale) true)))
        [a b])))
  (local st
    (child.lua_func
      (fn [first second]
        {:a (. _G.R.state _G.buf :notes first :stale)
         :b (. _G.R.state _G.buf :notes second :stale)})
      (. ids 1)
      (. ids 2)))
  (eq st.a true)
  (eq (or (= st.b nil) (= st.b vim.NIL) (= st.b false)) true)
  (fn hl [id]
    "Read the effective highlight attributes in the child."
    (child.lua_func
      (fn [id]
        (.
          (.
            (.
              (.
                (. (vim.api.nvim_buf_get_extmark_by_id _G.buf _G.R.ns id {:details true}) 3)
                :virt_lines)
              1)
            1)
          2))
      id))
  (eq (hl (. ids 1)) :AnnotateStale)
  (eq (hl (. ids 2)) :AnnotateNote))

(deftest T.mark_stale "edit variants against a note on rows 5-8"
  (setup-win)
  (fn stale-after [start finish lines]
    "Apply a line edit and check whether it invalidates the note."
    (child.lua_func
      (fn [start finish lines]
        (_G.R.clear _G.buf)
        (vim.api.nvim_buf_set_lines _G.buf 0 -1 false
          (vim.fn.map (vim.fn.range 1 30) "\"line \" . v:val"))
        (local id
          (_G.R.place _G.buf {:line 6 :symbol :line :summary "A" :detail "a"}
            {:start_row 5 :end_row 8}))
        (_G.R.attach _G.buf)
        (vim.api.nvim_buf_set_lines _G.buf start finish false lines)
        (vim.wait 100)
        (= (. _G.R.state _G.buf :notes id :stale) true))
      start
      finish
      lines))
  (eq (stale-after 4 5 ["edited above"]) false)
  (eq (stale-after 5 5 ["x"]) false)
  (eq (stale-after 6 7 []) true)
  (eq (stale-after 6 6 [:inside]) true))

(deftest T.mark_stale "attach registers a single on_lines callback"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 6 :symbol :line :summary "A" :detail "a"}
        {:start_row 5 :end_row 8})
      (_G.R.attach _G.buf)
      (_G.R.attach _G.buf)
      (set _G.calls 0)
      (local orig _G.R.mark_stale)
      (set _G.R.mark_stale
        (fn [...]
          (set _G.calls (+ _G.calls 1))
          (orig ...)))
      (vim.api.nvim_buf_set_lines _G.buf 6 7 false ["x"])
      (vim.wait 500 (fn [] (> _G.calls 0)))
      (vim.wait 100)
      nil))
  (eq (child.lua_func (fn [] _G.calls)) 1))

(deftest T.mark_stale "callback detaches once state is gone"
  (setup-win)
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 6 :symbol :line :summary "A" :detail "a"}
        {:start_row 5 :end_row 8})
      (_G.R.attach _G.buf)
      (_G.R.clear _G.buf)
      (vim.api.nvim_buf_set_lines _G.buf 6 7 false ["x"])
      (vim.wait 100)
      nil))
  (eq (child.lua_func #(= (. _G.R.state _G.buf) nil)) true)
  (eq (child.lua_func #(= (. _G.R.attached _G.buf) nil)) true))

(set T.notes (test.new_set))

(deftest T.notes "sorts by line and keeps the overview at 0"
  (local n
    (child.lua_func
      (fn []
        (_G.R.place _G.buf {:line 6 :symbol :line :summary "B" :detail "b"}
          {:start_row 5 :end_row 5})
        (_G.R.place _G.buf {:line 0 :symbol "" :summary "O" :detail "o"}
          {:start_row 0 :end_row 0})
        (_G.R.place _G.buf {:line 3 :symbol :line :summary "A" :detail "a"}
          {:start_row 2 :end_row 2})
        (vim.tbl_map (fn [x] (.. x.summary x.line)) (_G.R.notes _G.buf)))))
  (eq n [:O0 :A3 :B6]))

(deftest T.notes "returns an empty list for an unknown buffer"
  (eq (child.lua_func #(_G.R.notes _G.buf)) []))

(set T.clear (test.new_set))

(deftest T.clear "removes marks and state"
  (child.lua_func
    (fn []
      (_G.R.place _G.buf {:line 3 :symbol :line :summary "A" :detail "a"}
        {:start_row 2 :end_row 2})
      (_G.R.clear _G.buf)
      nil))
  (eq (length (marks)) 0)
  (eq (child.lua_func #(= (. _G.R.state _G.buf) nil)) true))

(set T.highlights (test.new_set))

(deftest T.highlights "every group is defined after boot"
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_map (fn [name] (not= (next (vim.api.nvim_get_hl 0 {: name})) nil))
          [:AnnotateNote :AnnotateStale :AnnotateOverview])))
    [true true true]))

(deftest T.highlights "default links come back after a colorscheme that leaves them out"
  (child.cmd "colorscheme redshift")
  (child.cmd "colorscheme modus-vivendi")
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_map
          (fn [name] (. (vim.api.nvim_get_hl 0 {: name :link true}) :link))
          [:AnnotateNote :AnnotateStale :AnnotateOverview])))
    [:Comment :NonText :Special]))

(deftest T.highlights "a colorscheme that sets them keeps its own colors"
  (child.cmd "colorscheme modus-vivendi")
  (child.cmd "colorscheme redshift")
  (local got
    (child.lua_func
      (fn []
        {:note (. (vim.api.nvim_get_hl 0 {:name :AnnotateNote :link false}) :fg)
         :comment (. (vim.api.nvim_get_hl 0 {:name :Comment :link false}) :fg)
         :palette (. (require :config.redshift) :palette :note)})))
  (eq (string.format "#%06x" got.note) got.palette)
  (eq got.palette "#c0af59")
  (neq got.note got.comment))

T
