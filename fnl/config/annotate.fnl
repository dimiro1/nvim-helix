;; Coordinate annotation requests, cached notes and edits for each buffer.
(import-macros {: augroup : command!} :fnl.config.macros)
(local cache (require :config.annotate.cache))
(local prompts (require :config.annotate.prompt))
(local ranges (require :config.annotate.ranges))
(local render (require :config.annotate.render))
(local {: backends} (require :config.annotate.stream))
(local api vim.api)
(local nanoseconds-per-second 1000000000)

(fn backend-path []
  "Remember an explicit :AnnotateBackend! choice across sessions."
  (vim.fs.joinpath (vim.fn.stdpath :state) :annotate-backend))

(fn default-backend []
  "Prefer a configured backend, then a saved choice, then Claude."
  (local configured vim.g.annotate_backend)
  (if (. backends configured) configured
      (let [(ok lines) (pcall vim.fn.readfile (backend-path) "" 1)
            saved (when ok (. lines 1))]
        (if (and saved (. backends saved)) saved :claude))))

(local models (vim.tbl_extend :force {:claude :sonnet :codex :gpt-6-luna} (or vim.g.annotate_models {})))
(local runs {})
(local jobs {})
(local state {})
(local annotate {:backend (default-backend) : models : jobs : state})

(fn buffer [handle]
  "Resolve the current buffer before starting asynchronous work."
  (if (= handle 0) (api.nvim_get_current_buf) handle))

(fn file? [buf]
  "Limit annotations to named file buffers."
  (and (= "" (. vim.bo buf :buftype)) (not= "" (api.nvim_buf_get_name buf))))

(fn fail [message]
  "Report a command or backend failure in Neovim."
  (vim.notify (.. "Annotate: " message) vim.log.levels.ERROR))

(fn refresh [buf rendered]
  "Update the visible notes in every split showing this buffer."
  (each [_ win (ipairs (vim.fn.win_findbuf buf))]
    (render.refresh win rendered)))

(fn persist [buf]
  "Cache settled notes for saved text, retiring the previous key only after a successful write."
  (local st (. state buf))
  (when (and st (not (. runs buf)) (not (. vim.bo buf :modified)))
    (local key (cache.key buf st.backend st.model))
    (when (or st.dirty (not= key st.key))
      (local notes (render.notes buf))
      (when (or st.file_done (> (length notes) 0))
        (if (cache.write key {:version 1 :file_done st.file_done : notes})
            (do
              (when (and st.key (not= st.key key)) (cache.delete st.key))
              (set st.key key)
              (set st.dirty nil))
            (fail "could not write annotation cache"))))))

(fn cached-range [note count]
  "Reject invalid cache positions before passing them to the extmark API."
  (case note
    (where {: line : summary : detail}
           (and (= :string (type summary) (type detail))
                (= :number (type line)) (<= 0 line count) (= 0 (% line 1))))
    (let [start (math.max 0 (- line 1))
          last (or note.end_line line)]
      (when (and (= :number (type last)) (= 0 (% last 1)))
        {:start_row start :end_row (math.max start (- last 1))}))))

(fn restore [buf backend model key entry]
  "Start fresh for a backend and restore any notes matching this file and its contents."
  (render.clear buf)
  (tset state buf {: backend : model :key (and entry key) :file_done (= true (and entry entry.file_done))})
  (when entry
    (local count (api.nvim_buf_line_count buf))
    (each [_ note (ipairs entry.notes)]
      (local range (cached-range note count))
      (when range (render.place buf note range)))
    (render.attach buf)
    (refresh buf true)))

(fn live? [run]
  "Ignore callbacks from cancelled runs, including those superseded in the same buffer."
  (and (= (. runs run.buf) run) (api.nvim_buf_is_loaded run.buf)))

(fn release [run]
  "Invalidate callbacks before cancellation or process cleanup can trigger more events."
  (tset runs run.buf nil)
  (tset jobs run.buf nil)
  (run.source.release))

(fn stop [buf]
  "Cancel context gathering or the running process and roll back provisional notes."
  (local run (. runs buf))
  (when run
    (local proc (. jobs buf))
    (release run)
    (when run.cancel (run.cancel))
    (when (and proc (not (proc:is_closing))) (proc:kill :sigterm))
    (render.finish buf false)
    (refresh buf)))

(fn complete [run problem skipped]
  "Settle an active request once, then persist any completed work for the saved file."
  (local buf run.buf)
  (local file (= run.scope :file))
  (release run)
  (render.finish buf (not problem) (and (not problem) file))
  (refresh buf)
  (when (not problem)
    (local st (. state buf))
    (set st.file_done (or st.file_done file))
    (set st.dirty true))
  (persist buf)
  (if problem (fail problem)
      (let [count run.placed
            seconds (math.floor (+ (/ (- (vim.uv.hrtime) run.started) nanoseconds-per-second) 0.5))
            suffix (if (> skipped 0) (string.format ", skipped %d malformed" skipped) "")]
        (vim.notify (string.format "Annotated %d symbol%s in %ds%s"
                                   count (if (= count 1) "" "s") seconds suffix)
                    vim.log.levels.INFO))))

(fn locate [run symbols note]
  "Accept a single region note, pin function notes, and anchor file notes by symbol."
  (if (= run.scope :region)
      (when (and (= run.placed 0) (= note.symbol :region) (= note.line (+ run.fixed.start_row 1)))
        (ranges.fixed run.source run.fixed))
      run.fixed (ranges.fixed run.source run.fixed)
      (= note.line 0) {:start_row 0 :end_row 0}
      (let [row (render.anchor run.source.lines note)]
        (and row (ranges.symbol run.source symbols note.symbol row)))))

(fn receive [run symbols note]
  "Place an accepted note provisionally and flag edits made since the original snapshot."
  (local range (locate run symbols note))
  (when range
    (set note.scope (if (= run.scope :file) :file :deep))
    (when (or run.fixed (not= note.line 0)) (set note.line (+ range.start_row 1)))
    (when (not= (api.nvim_buf_get_changedtick run.buf) run.source.changedtick)
      (set note.stale true))
    (when (and (render.place run.buf note range true) (not= note.line 0))
      (set run.placed (+ run.placed 1)))
    (render.attach run.buf)
    (refresh run.buf true)
    true))

(fn spawn [run ctx target]
  "Use the buffer's backend and model even if the session default has changed."
  (local process (require :config.annotate.process))
  (local {: backend : model} (. state run.buf))
  (local request {: backend : model :root ctx.root :prompt (prompts.prompt run.scope target)
                  :input (prompts.input ctx run.source.lines (and (= run.scope :region) run.fixed))})
  (local (proc err)
    (process.start request
      (fn [note] (when (live? run) (receive run ctx.symbols note)))
      (fn [problem skipped] (when (live? run) (complete run problem skipped)))))
  (if proc (tset jobs run.buf proc)
      (complete run err)))

(fn prepare [run ctx row]
  "Choose the requested function from LSP symbols or Tree-sitter before launching the CLI."
  (if (= run.scope :deep)
      (let [context (require :config.annotate.context)
            symbol (or (context.enclosing ctx.symbols row) (ranges.enclosing run.buf row))]
        (if symbol
            (do
              (set run.fixed {:start_row symbol.sel_row :end_row symbol.end_row})
              (spawn run ctx {:symbol symbol.name :line (+ symbol.sel_row 1) :end_line (+ symbol.end_row 1)}))
            (complete run "no function under cursor")))
      (= run.scope :region)
      (spawn run ctx {:line (+ run.fixed.start_row 1) :end_line (+ run.fixed.end_row 1)})
      (spawn run ctx)))

(fn cursor-row [buf]
  "Read the zero-based cursor row in the window showing this buffer."
  (local win (vim.fn.bufwinid buf))
  (- (. (api.nvim_win_get_cursor (if (= win -1) 0 win)) 1) 1))

(fn begin [buf scope opts]
  "Take one snapshot per run and keep it through context gathering and streaming."
  (local context (require :config.annotate.context))
  (local row (and (= scope :deep) (or opts.row (cursor-row buf))))
  (local run {: buf : scope :source (ranges.snapshot buf) :started (vim.uv.hrtime) :placed 0})
  (when (= scope :region)
    (local [first last] opts.range)
    (set run.fixed {:start_row (- first 1) :end_row (- last 1)}))
  (tset runs buf run)
  (vim.notify (.. "Annotating " (vim.fn.fnamemodify (api.nvim_buf_get_name buf) ":t") "…")
              vim.log.levels.INFO)
  (set run.cancel (context.gather buf scope row (fn [ctx] (when (live? run) (prepare run ctx row))))))

(fn valid-selection? [buf selection]
  "Check the inclusive one-based selection before replacing an active request."
  (case selection
    [first last] (and (= :number (type first) (type last))
                      (= 0 (% first 1) (% last 1))
                      (<= 1 first last (api.nvim_buf_line_count buf)))))

(fn run [handle scope options]
  "Restore a completed file request unless forced, or start a fresh request for this buffer."
  (local buf (buffer handle))
  (local opts (or options {}))
  (if (not (file? buf)) (fail "buffer has no file")
      (and (= scope :region) (not (valid-selection? buf opts.range))) (fail "invalid line range")
      (let [backend annotate.backend
            model (. annotate.models backend)
            key (cache.key buf backend model)
            entry (cache.read key)
            st (. state buf)]
        (if (and (= scope :file) (not opts.force) entry (= true entry.file_done))
            (do
              (stop buf)
              (restore buf backend model key entry)
              (vim.notify "Annotations restored from cache" vim.log.levels.INFO))
            (= 0 (vim.fn.executable backend)) (fail (.. backend " not found on PATH"))
            (do
              (stop buf)
              (when (or (not st) (not= st.backend backend) (not= st.model model))
                (restore buf backend model key entry))
              (begin buf (if (= scope :function) :deep scope) opts))))))

(fn busy [handle]
  "Check one buffer, or all buffers when called without an argument."
  (if (= handle nil) (not= (next runs) nil) (not= (. runs (buffer handle)) nil)))

(fn unload [buf]
  "Forget in-memory state when a buffer is deleted or reread, retaining its saved notes."
  (stop buf)
  (when (. render.state buf) (render.clear buf))
  (tset state buf nil))

(fn clear [handle]
  "Cancel the request and delete both visible and saved annotations."
  (local buf (buffer handle))
  (local st (. state buf))
  (unload buf)
  (when (and st st.key) (cache.delete st.key)))

(fn reread [buf]
  "Discard previous marks and check the cache against the newly read text."
  (unload buf)
  (when (file? buf)
    (local backend annotate.backend)
    (local model (. annotate.models backend))
    (local key (cache.key buf backend model))
    (local entry (cache.read key))
    (when entry (restore buf backend model key entry))))

(fn dispatch [{: args : bang : range : line1 : line2}]
  "Translate Neovim command arguments and line ranges into annotation requests."
  (local buf (api.nvim_get_current_buf))
  (if (= args :clear) (annotate.clear buf)
      (and (not= args "") (not= args :function)) (fail (.. "unknown argument " args))
      (> range 0) (annotate.run buf :region {:force bang :range [line1 line2]})
      (annotate.run buf (if (= args "") :file :function) {:force bang})))

(fn save-backend [backend]
  "Save an explicit default without changing the session on failure."
  (local path (backend-path))
  (vim.fs.mkdir (vim.fs.dirname path) {:parents true})
  (vim.fn.writefile [backend] path))

(fn select-backend [{: args : bang}]
  "Show, switch or persist the backend used by future requests."
  (local backend (if (= args "") annotate.backend args))
  (if (not (. backends backend)) (fail (.. "unknown backend " backend))
      (let [(ok result) (if bang (pcall save-backend backend) (values true 0))]
        (if (or (not ok) (not= result 0)) (fail "could not save the default backend")
            (do
              (set annotate.backend backend)
              (vim.notify (string.format "%s: %s (%s)" (if bang "Saved annotation backend" "Annotation backend")
                                         backend (. annotate.models backend)) vim.log.levels.INFO))))))

(fn completions [choices]
  "Filter command arguments by their typed prefix, preserving declaration order."
  (fn [lead] (icollect [_ choice (ipairs choices)] (when (vim.startswith choice lead) choice))))

(fn setup []
  "Register annotation commands and replace only this feature's event handlers."
  (command! :Annotate "Annotate the file, the function under the cursor or a range" dispatch
            {:nargs "?" :bang true :range true :complete (completions [:function :clear])})
  (command! :AnnotateBackend "Show, select, or save the annotation backend" select-backend
            {:nargs "?" :bang true :complete (completions (vim.fn.sort (vim.tbl_keys backends)))})
  (augroup :config.annotate
    (autocmd :CursorMoved {} [ev]
      (when (. render.state ev.buf) (render.refresh 0)))
    (autocmd :WinScrolled {} [ev]
      (when (and (not= ev.win 0) (api.nvim_win_is_valid ev.win)
                 (. render.state (api.nvim_win_get_buf ev.win)))
        (render.refresh ev.win)))
    (autocmd :ColorScheme {} [] (render.highlights))
    (autocmd [:BufUnload :BufWipeout] {} [ev] (unload ev.buf))
    (autocmd :BufReadPost {} [ev] (reread ev.buf))
    (autocmd :BufWritePost {} [ev] (persist ev.buf))))

(doto annotate
  (tset :setup setup)
  (tset :run run)
  (tset :busy busy)
  (tset :clear clear))
