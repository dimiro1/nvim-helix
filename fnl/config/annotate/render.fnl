;; Display notes as virtual lines and flag those affected by edits.
(local api vim.api)
(local ns (api.nvim_create_namespace :annotate))
(local state {})
(local attached {})
(local anchor-radius 3)

(fn highlights []
  "Supply default links for annotation groups a colorscheme leaves undefined."
  (each [name link (pairs {:AnnotateNote :Comment :AnnotateStale :NonText :AnnotateOverview :Special})]
    (api.nvim_set_hl 0 name {: link :default true})))

(highlights)

(fn virt-lines [note {: expanded : indent}]
  "Format a single virtual line, falling back to the summary when the detail is blank."
  (local group (if note.stale :AnnotateStale (= note.line 0) :AnnotateOverview :AnnotateNote))
  (local text (if (and expanded (note.detail:find "%S")) note.detail note.summary))
  [[[(.. (string.rep " " indent) "┊ " (text:gsub "%s+" " ")) group]]])

(fn symbol-pattern [symbol]
  "Match punctuation literally and require a word boundary at each identifier edge."
  (.. (if (symbol:find "^[%w_]") "%f[%w_]" "")
      (vim.pesc symbol)
      (if (symbol:find "[%w_]$") "%f[^%w_]" "")))

(fn anchor [lines {: line : symbol}]
  "Find the closest matching source row, preferring the earlier row when distances tie."
  (if (= line 0) 0
      (> line (length lines)) nil
      (let [pattern (symbol-pattern symbol)]
        (fn match-row [i]
          "Convert a matching one-based source line to a zero-based extmark row."
          (local text (. lines i))
          (when (and text (text:find pattern)) (- i 1)))
        (var row (match-row line))
        (for [d 1 anchor-radius :until row]
          (set row (or (match-row (- line d)) (match-row (+ line d)))))
        row)))

(fn row-marks [buf row]
  "Include marks pushed away from column zero by edits to the start of the line."
  (api.nvim_buf_get_extmarks buf ns [row 0] [row -1] {:details true}))

(fn range-end [start details]
  "Treat a mark without an end position as a single-row annotation."
  (or (and details details.end_row) start))

(fn settle [buf st row]
  "Redraw the overview first, followed by visible notes from outermost to innermost."
  ;; Updating an extmark reinserts it, so redraw its neighbors in order too.
  (local visible
    (icollect [_ [id start _col details] (ipairs (row-marks buf row))]
      (let [note (. st.notes id)]
        (when (and (= start row) note (not (. st.hidden id)))
          {: id : note :end_row (range-end start details)}))))
  (table.sort visible
    (fn [a b]
      (if (not= (= a.note.line 0) (= b.note.line 0)) (= a.note.line 0)
          (not= a.end_row b.end_row) (> a.end_row b.end_row)
          (< a.id b.id))))
  (when (> (length visible) 0)
    (local indent (api.nvim_buf_call buf #(vim.fn.indent (+ row 1))))
    (each [_ {: id : note : end_row} (ipairs visible)]
      (local expanded (= id st.expanded))
      (api.nvim_buf_set_extmark buf ns row 0
        {: id : end_row :virt_lines_above true
         :virt_lines (virt-lines note {: expanded : indent})
         :virt_lines_overflow (if expanded :wrap :trunc)}))))

(fn redraw [buf st ids]
  "Resolve the current rows of the given marks and redraw each visible row once."
  (local rows {})
  (each [id (pairs ids)]
    (when (and (. st.notes id) (not (. st.hidden id)))
      (local [row] (api.nvim_buf_get_extmark_by_id buf ns id {}))
      (when row (tset rows row true))))
  (each [row (pairs rows)] (settle buf st row)))

(fn remove [buf st id]
  "Remove an extmark and all of its bookkeeping."
  (api.nvim_buf_del_extmark buf ns id)
  (tset st.notes id nil)
  (tset st.provisional id nil)
  (tset st.hidden id nil)
  (when (= st.expanded id) (set st.expanded nil)))

(fn replace [buf st row note provisional]
  "Reserve the row for this note unless a deep annotation takes precedence."
  (local matching [])
  (var blocked? false)
  (each [_ [id _start _col details] (ipairs (row-marks buf row)) :until blocked?]
    (local old (. st.notes id))
    (when (and old (= (= old.line 0) (= note.line 0)))
      (set blocked? (and (= old.scope :deep) (= note.scope :file)))
      (table.insert matching {: id :end_row (range-end row details)})))
  (when (not blocked?)
    (each [_ {: id : end_row} (ipairs matching)]
      ;; Keep the previous range anchored while a streamed replacement is provisional.
      (if (and provisional (not (. st.provisional id)))
          (when (not (. st.hidden id))
            (api.nvim_buf_set_extmark buf ns row 0 {: id : end_row})
            (tset st.hidden id true))
          (remove buf st id)))
    true))

(fn place [buf note range provisional]
  "Anchor a note and return its mark ID, or nil if a deep note already owns this row."
  (local st (or (. state buf) {:notes {} :hidden {} :provisional {}}))
  (tset state buf st)
  (local row range.start_row)
  (when (replace buf st row note provisional)
    (local last (math.max row (math.min range.end_row (- (api.nvim_buf_line_count buf) 1))))
    (local id (api.nvim_buf_set_extmark buf ns row 0 {:end_row last}))
    (tset st.notes id note)
    (when provisional (tset st.provisional id true))
    (settle buf st row)
    id))

(fn finish [buf success replace-file]
  "Commit streamed notes on success or restore displaced notes at their current positions."
  (local st (. state buf))
  (when (and st (api.nvim_buf_is_loaded buf))
    (local restored {})
    (each [id note (pairs st.notes)]
      (if (. st.provisional id)
          (if success (tset st.provisional id nil) (remove buf st id))
          (and success (or (. st.hidden id) (and replace-file (= note.scope :file))))
          (remove buf st id)
          (. st.hidden id)
          (do (tset st.hidden id nil) (tset restored id true))))
    (redraw buf st restored)))

(fn reveal [win buf force]
  "Reveal notes above line one when returning to the top, respecting deliberate scrolling."
  (local view (api.nvim_win_call win vim.fn.winsaveview))
  (local row (- view.lnum 1))
  (local marks (api.nvim_buf_get_extmarks buf ns [0 0] [0 -1] {:type :virt_lines :limit 1}))
  (local sum (if (= 0 (length marks)) 0
                 (. (api.nvim_win_text_height win {:start_row 0 :end_row 0 :end_vcol 0}) :fill)))
  (local prev (. vim.w win :annotate_view))
  ;; Ctrl-E can reduce topfill before topline changes. Restoring it then traps the scroll.
  (when (and (= view.topline 1) (< view.topfill sum)
             (or force (not prev) (not= prev.buf buf) (> prev.topline 1)
                 (and (= row 0) (not= prev.row 0))
                 (and (>= prev.topfill prev.sum) (>= view.topfill prev.topfill))))
    (api.nvim_win_call win #(vim.fn.winrestview {:topfill sum}))
    (set view.topfill sum))
  (tset vim.w win :annotate_view {: buf :topline view.topline :topfill view.topfill : row : sum}))

(fn innermost [buf st row]
  "Choose the smallest visible range covering the cursor, breaking ties by latest start."
  (local hits (api.nvim_buf_get_extmarks buf ns [row 0] [row 0] {:overlap true :details true}))
  (var best nil)
  (each [_ [id start _col details] (ipairs hits)]
    (when (and (. st.notes id) (not (. st.hidden id)))
      (local span (- (range-end start details) start))
      (when (or (not best) (< span best.span) (and (= span best.span) (> start best.start)))
        (set best {: id : span : start}))))
  (and best best.id))

(fn refresh [handle rendered]
  "Expand the note under this window's cursor and update the space above the first line."
  (local win (if (= handle 0) (api.nvim_get_current_win) handle))
  (local buf (api.nvim_win_get_buf win))
  (local st (. state buf))
  (when st
    (local row (- (. (api.nvim_win_get_cursor win) 1) 1))
    (local target (innermost buf st row))
    (when (not= st.expanded target)
      (local changed {})
      (when st.expanded (tset changed st.expanded true))
      (when target (tset changed target true))
      (set st.expanded target)
      (redraw buf st changed))
    (reveal win buf (= rendered true))))

(fn mark-stale [buf first last]
  "Flag overlapping notes before a save and defer drawing until after the edit callback."
  (local st (. state buf))
  (when (and st (api.nvim_buf_is_loaded buf))
    (local changed {})
    (local end-row (math.max first last))
    (each [_ [id row _col details] (ipairs (api.nvim_buf_get_extmarks buf ns 0 -1 {:details true}))]
      (local note (. st.notes id))
      (when (and note (<= row end-row) (>= (range-end row details) first))
        (set note.stale true)
        (tset changed id true)))
    (when (next changed)
      (vim.schedule
        (fn []
          (when (and (= (. state buf) st) (api.nvim_buf_is_loaded buf))
            (redraw buf st changed)))))))

(fn notes [buf]
  "Copy visible notes in source order using their current one-based extmark positions."
  (local st (. state buf))
  (local out [])
  (when st
    (each [_ [id row _col details] (ipairs (api.nvim_buf_get_extmarks buf ns 0 -1 {:details true}))]
      (local note (. st.notes id))
      (when (and note (not (. st.hidden id)))
        (local copy (vim.deepcopy note))
        (when (not= note.line 0) (set copy.line (+ row 1)))
        (set copy.end_line (+ (range-end row details) 1))
        (table.insert out copy))))
  (table.sort out #(< $1.line $2.line))
  out)

(fn clear [buf]
  "Remove all rendered and provisional notes from the buffer."
  (when (api.nvim_buf_is_loaded buf)
    (api.nvim_buf_clear_namespace buf ns 0 -1))
  (tset state buf nil))

(fn for-buffer [action]
  "Resolve buffer zero before storing state or scheduling a callback."
  (fn [buf ...] (action (if (= buf 0) (api.nvim_get_current_buf) buf) ...)))

(local render {: ns : state : attached : highlights : anchor : refresh :virt_lines virt-lines
               :place (for-buffer place) :finish (for-buffer finish) :clear (for-buffer clear)
               :notes (for-buffer notes) :mark_stale (for-buffer mark-stale)})

(fn attach [buf]
  "Track edits once per buffer and drop the listener when its notes are gone."
  (when (not (. attached buf))
    (local ok
      (api.nvim_buf_attach buf false
        {:on_lines (fn [_event target _tick first _old last]
                     (if (not (. state target))
                         (do (tset attached target nil) true)
                         (do (render.mark_stale target first (math.max first (- last 1))) nil)))
         :on_detach (fn [_event target]
                      (tset attached target nil)
                      ;; :edit! can retain extmarks after detaching the listener.
                      (clear target))}))
    (when ok (tset attached buf true))))

(doto render (tset :attach (for-buffer attach)))
