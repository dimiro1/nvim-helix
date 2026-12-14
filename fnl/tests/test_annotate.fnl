;; Exercise annotation requests from command invocation to notes in the buffer.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local {: eq : contains : eventually} (dofile "tests/helpers/expect.lua"))
(local T (test.new_set))
(local child (test.new_child_neovim))

(fn boot []
  "Start an isolated editor with both annotation CLIs replaced by fixtures."
  (child.restart ["--cmd" "let $XDG_STATE_HOME = tempname()" "-u" "init.lua"])
  (child.lua_func
    (fn []
      (set _G.A (require :config.annotate))
      (set _G.R (require :config.annotate_render))
      (set _G.notices [])
      (set vim.notify
        (fn [msg level]
          (table.insert _G.notices {: msg :level (or level vim.log.levels.INFO)})
          nil))
      (local base (vim.fn.tempname))
      (set vim.env.XDG_CACHE_HOME (.. base "/cache"))
      (set _G.C (require :config.annotate_cache))
      (set _G.cache_entry
        (fn [key]
          (local id (or key (. _G.A.state _G.buf :key)))
          (local entry (assert (_G.C.read id) "Missing annotation cache entry"))
          (assert (= (type entry) :table))
          entry))
      (set _G.fixtures (.. base "/fixtures"))
      (set _G.bin (.. base "/bin"))
      (set _G.repo (.. base "/repo"))
      (each [_ dir (ipairs [(.. _G.fixtures "/notes") _G.bin _G.repo])]
        (vim.fn.mkdir dir "p"))
      (local cwd (vim.fn.getcwd))
      (vim.fn.system
        [:cp "-R" (.. cwd "/tests/fixtures/annotate/notes/.")
         (.. _G.fixtures "/notes")])
      (vim.fn.system [:cp "-R" (.. cwd "/tests/fixtures/annotate/py/.") _G.repo])
      (vim.fn.system [:git :init "-q" _G.repo])
      (each [_ backend (ipairs [:claude :codex])]
        (assert
          (vim.uv.fs_symlink (.. cwd "/tests/helpers/fake-annotate.py")
            (.. _G.bin "/" backend))))
      (set vim.env.PATH (.. _G.bin ":" vim.env.PATH))
      (set vim.env.NVIM_ANNOTATE_FIXTURES _G.fixtures)
      (set vim.env.NVIM_ANNOTATE_NOTES :service.jsonl)
      (vim.cmd.edit (.. _G.repo "/service.py"))
      (set _G.buf (vim.api.nvim_get_current_buf))
      (set _G.requests
        (fn []
          (local path (.. _G.fixtures "/requests.jsonl"))
          (if (= (vim.fn.filereadable path) 0) []
            (vim.tbl_map vim.json.decode (vim.fn.readfile path)))))
      (set _G.marks
        (fn [ns]
          (length (vim.api.nvim_buf_get_extmarks _G.buf (or ns _G.R.ns) 0 -1 []))))
      (set _G.last (fn [] (. _G.notices (length _G.notices))))
      (set _G.cached
        (fn [key]
          (and (not= key nil) (= (vim.fn.filereadable (.. (_G.C.dir) "/" key ".json")) 1))))
      (set _G.entries
        (fn [] (length (vim.fn.glob (.. (_G.C.dir) "/*.json") false true))))
      (set _G.reopen
        (fn []
          (vim.cmd (.. "bwipeout " _G.buf))
          (vim.cmd.edit (.. _G.repo "/service.py"))
          (set _G.buf (vim.api.nvim_get_current_buf))))
      (set _G.summary
        (fn []
          (vim.tbl_map
            (fn [n] [n.line n.end_line n.symbol n.scope (or n.stale false)])
            (_G.R.notes _G.buf))))
      (set _G.completions
        (fn []
          (length (vim.tbl_filter (fn [n] (not= (n.msg:find "^Annotated") nil)) _G.notices))))))
  nil)

(fn await-idle [timeout]
  "Wait for all annotation requests to finish."
  (eventually (fn [] (child.lua_func #(_G.A.busy))) false (or timeout 10000)))

(fn await-spawn []
  "Wait for the buffer to own a running CLI job."
  (eventually (fn [] (child.lua_func #(not= (. _G.A.jobs _G.buf) nil))) true))

(fn await-mark []
  "Wait for the first streamed note to appear."
  (eventually (fn [] (child.lua_func #(> (_G.marks) 0))) true))

(fn summary []
  "Read the visible notes in buffer order."
  (child.lua_func #(_G.summary)))

(fn requests []
  "Read the requests recorded by the fake backend."
  (child.lua_func #(_G.requests)))

(fn last-notice []
  "Read the latest notification captured by the child."
  (child.lua_func #(_G.last)))

(fn completions []
  "Count the completion notices seen by the child."
  (child.lua_func #(_G.completions)))

(set T.run (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))

(deftest T.run "an invalid selection leaves the pending request and snapshot intact"
  (child.lua_func
    (fn []
      (var cancelled false)
      (tset (require :config.annotate.context) :gather
        (fn [] (fn [] (set cancelled true))))
      (_G.A.run 0 :file)
      (local track (. (vim.api.nvim_get_namespaces) :annotate_track))
      (local count (vim.api.nvim_buf_line_count _G.buf))
      (each [_ opts
       (ipairs [[] {:range [2 1]} {:range [1 (+ count 1)]} {:range [1 2.5]}])]
        (_G.A.run 0 :region opts)
        (assert (= (. (_G.last) :msg) "Annotate: invalid line range"))
        (assert (and (_G.A.busy 0) (not cancelled) (= (_G.marks track) count))))
      (_G.A.clear 0)
      (assert (and cancelled (not (_G.A.busy)) (= (_G.marks track) 0)))
      nil)))

(deftest T.run "tracks the matching symbol across edits before releasing only its own marks"
  (child.lua_func
    (fn []
      (local ranges (require :config.annotate.ranges))
      (local source (ranges.snapshot _G.buf))
      (local symbols
        [{:name :other :start_row 0 :sel_row 0 :end_row 5}
         {:name :charge :start_row 0 :sel_row 0 :end_row 1}])
      (_G.R.place _G.buf {:line 1 :summary :note :detail :detail}
        {:start_row 0 :end_row 1})
      (vim.api.nvim_buf_set_lines _G.buf 0 0 false ["# inserted"])
      (local range (assert (ranges.symbol source symbols :charge 0)))
      (assert (and (= range.start_row 1) (= range.end_row 2)))
      (source.release)
      (assert
        (and (= (_G.marks (. (vim.api.nvim_get_namespaces) :annotate_track)) 0)
          (= (_G.marks) 1)))
      nil)))

(deftest T.run "streams notes in while the process runs"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (eq (child.lua_func #(. _G.notices 1))
    {:msg "Annotating service.py…" :level vim.log.levels.INFO})
  (await-spawn)
  (eq
    (child.lua_func
      (fn []
        (local seen (vim.wait 2000 (fn [] (> (_G.marks) 0)) 10))
        [seen (_G.A.busy) (_G.A.busy _G.buf)]))
    [true true true])
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_map (fn [n] [n.line n.end_line n.symbol n.scope]) (_G.R.notes _G.buf))))
    [[0 1 :service.py :file] [1 2 :charge :file] [5 6 :place_order :file]])
  (local notice (last-notice))
  (eq notice.level vim.log.levels.INFO)
  (eq
    (not= (notice.msg:match "^Annotated 2 symbols in %d+s, skipped 1 malformed$") nil)
    true
    notice.msg)
  (eq
    (child.lua_func #(_G.marks (. (vim.api.nvim_get_namespaces) :annotate_track)))
    0)
  (eq
    (child.lua_func
      (fn [] [(_G.A.busy) (_G.A.busy _G.buf) (= (. _G.A.jobs _G.buf) nil)]))
    [false false true]))

(deftest T.run "sends the gathered context and the numbered source"
  (child.cmd :Annotate)
  (await-idle)
  (local reqs (requests))
  (eq (length reqs) 1)
  (each [_ needle
   (ipairs ["# Context" "# Source: service.py" "    1| def charge(cart):"])]
    (eq (not= (string.find (. reqs 1 :stdin) needle 1 true) nil) true needle))
  (eq (. reqs 1 :argv 3) "--model")
  (eq (. reqs 1 :argv 4) :sonnet)
  (eq (. reqs 1 :argv 2)
    (child.lua_func #((. (require :config.annotate_context) :prompt) :file))))

(deftest T.run "keeps notes on their symbols when lines are inserted mid-stream"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 0 0 false ["# a" "# b" "# c" "# d" "# e"])
      nil))
  (await-idle)
  (local got
    (child.lua_func
      (fn []
        (local out [])
        (each [_ n (ipairs (_G.R.notes _G.buf))]
          (tset out n.symbol n.line))
        [out (vim.fn.search "^def place_order" :nw)
         (vim.fn.search "^def charge" :nw)])))
  (eq (. got 2) 10)
  (eq (. got 1 :place_order) (. got 2))
  (eq (. got 1 :charge) (. got 3)))

(deftest T.run "a re-run kills the previous process and completes once"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.5")
      (vim.cmd :Annotate)
      nil))
  (await-spawn)
  (child.lua_func
    (fn []
      (set _G.first (. _G.A.jobs _G.buf))
      (vim.cmd :Annotate)
      nil))
  (await-idle 20000)
  (eq
    (child.lua_func (fn [] [(_G.first:is_closing) (. (_G.first:wait 1000) :signal)]))
    [true 15])
  (eq (completions) 1)
  (eq (child.lua_func #(length (_G.R.notes _G.buf))) 3))

(deftest T.run "wiping the buffer mid-run cancels it without errors"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (set _G.proc (. _G.A.jobs _G.buf))
      (set vim.v.errmsg "")
      (vim.cmd (.. "bwipeout! " _G.buf))
      nil))
  (await-idle 1000)
  (child.lua_func
    (fn []
      (vim.wait 1500)
      nil))
  (eq
    (child.lua_func
      (fn []
        [vim.v.errmsg (. (_G.proc:wait 1000) :signal) (. _G.R.state _G.buf)
         (_G.completions)]))
    ["" 15 vim.NIL 0]))

(deftest T.run "without an LSP, note ranges come from treesitter"
  (child.lua_func
    (fn []
      (each [_ client (ipairs (vim.lsp.get_clients))]
        (client:stop true))
      (assert (vim.wait 5000 (fn [] (= (length (vim.lsp.get_clients)) 0)) 10))
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (local reqs (requests))
  (eq
    (not= (string.find (. reqs 1 :stdin) "(no LSP context available)" 1 true) nil)
    true)
  (eq (child.lua_func #(= (. package.loaded :config.annotate.documents) nil)) true)
  (eq
    (child.lua_func
      #(vim.tbl_map (fn [n] [n.symbol n.line n.end_line]) (_G.R.notes _G.buf)))
    [[:service.py 0 1] [:charge 1 2] [:place_order 5 6]]))

(deftest T.run "moving into a symbol expands its note"
  (child.cmd :Annotate)
  (await-idle)
  (child.type_keys "G")
  (eq
    (child.lua_func
      #(. _G.R.state _G.buf :notes (. _G.R.state _G.buf :expanded) :symbol))
    :place_order)
  (child.type_keys :gg "j")
  (eq
    (child.lua_func
      #(. _G.R.state _G.buf :notes (. _G.R.state _G.buf :expanded) :symbol))
    :charge))

(set T.deep (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))

(deftest T.deep "function scope sends one deep request for the function under the cursor"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (local reqs (requests))
  (eq (length reqs) 1)
  (eq (not= (string.find (. reqs 1 :argv 2) "exactly one" 1 true) nil) true)
  (eq
    (not= (string.find (. reqs 1 :argv 2) "`place_order` (lines 5-6)" 1 true) nil)
    true
    (. reqs 1 :argv 2))
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_map
          (fn [n]
            [n.symbol n.line n.scope (not= (n.detail:find "POST /orders" 1 true) nil)])
          (_G.R.notes _G.buf))))
    [[:place_order 5 :deep true]])
  (eq
    (child.lua_func #(and (= (. _G.A.jobs _G.buf) nil) (= (_G.A.busy) false)))
    true)
  (eq (completions) 1))

(deftest T.deep "re-running from another line of the function replaces the active run"
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 5 6 false
        ["    x = 1" "    y = 2" "    return charge(cart)"])
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (set vim.env.NVIM_ANNOTATE_DELAY "0.5")
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-spawn)
  (child.lua_func
    (fn []
      (set _G.first (. _G.A.jobs _G.buf))
      (vim.api.nvim_win_set_cursor 0 [7 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle 20000)
  (eq
    (child.lua_func (fn [] [(_G.first:is_closing) (. (_G.first:wait 1000) :signal)]))
    [true 15])
  (eq (completions) 1)
  (eq (summary) [[5 8 :place_order :deep false]]))

(deftest T.deep "without LSP symbols the treesitter ancestor is the function"
  (child.lua_func
    (fn []
      (tset (require :config.annotate_context) :enclosing (fn [] nil))
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (local reqs (requests))
  (eq (length reqs) 1)
  (eq
    (not= (string.find (. reqs 1 :argv 2) "`place_order` (lines 5-6)" 1 true) nil)
    true
    (. reqs 1 :argv 2))
  (eq
    (child.lua_func
      #(vim.tbl_map (fn [n] [n.symbol n.line n.scope]) (_G.R.notes _G.buf)))
    [[:place_order 5 :deep]]))

(deftest T.deep "without LSP symbols a top-level call is not a function"
  (each [_ example (ipairs [[:top.py "print('x')"] [:top.lua "print('x')"]])]
    (child.lua_func
      (fn [content file]
        (tset (require :config.annotate_context) :enclosing (fn [] nil))
        (set _G.notices [])
        (vim.fn.writefile [content] (.. _G.repo "/" file))
        (vim.cmd.edit (.. _G.repo "/" file))
        (vim.api.nvim_win_set_cursor 0 [1 2])
        (vim.cmd "Annotate function")
        nil)
      (. example 2)
      (. example 1))
    (await-idle)
    (eq (last-notice)
      {:msg "Annotate: no function under cursor" :level vim.log.levels.ERROR}
      (. example 1)))
  (child.lua_func
    (fn []
      (vim.wait 300)
      nil))
  (eq (requests) []))

(deftest T.deep "the deep note wins over a later file run"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :service.jsonl)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (local out [])
        (each [_ n (ipairs (_G.R.notes _G.buf))]
          (tset out n.symbol [n.scope (not= (n.detail:find "POST /orders" 1 true) nil)]))
        out))
    {:service.py [:file false] :charge [:file false] :place_order [:deep true]}))

(deftest T.deep "a deep request cancels file context gathering before the model starts"
  (child.lua_func
    (fn []
      (local context (require :config.annotate_context))
      (local gather context.gather)
      (set context.gather
        (fn [b scope row cb]
          (if (= scope :file)
            (do
              (set _G.late_context cb)
              (fn [] (set _G.cancelled true)))
            (gather b scope row cb))))
      (vim.cmd :Annotate)
      nil))
  (eq
    (child.lua_func
      (fn [] [(_G.A.busy _G.buf) (= (. _G.A.jobs _G.buf) nil) (length (_G.requests))]))
    [true true 0])
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      (_G.late_context {:root _G.repo :file :service.py :symbols [] :entries []})
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [_G.cancelled (length (_G.requests)) (_G.completions)
         (. (_G.R.notes _G.buf) 1 :scope)]))
    [true 1 1 :deep]))

(each [_ backend (ipairs [:claude :codex])]
  (deftest T.deep (.. "a selection inside setup sends only the selected lines to " backend)
    (child.lua_func
      (fn []
        (vim.fn.writefile
          ["function M.setup()" "  vim.api.nvim_create_user_command('Annotate', run)"
           "  vim.api.nvim_create_autocmd('ColorScheme', {"
           "    callback = function()" "      render.highlights()" "    end," "  })"
           "  vim.api.nvim_create_autocmd('BufUnload', cleanup)" :end]
          (.. _G.repo "/annotate.lua"))
        (vim.cmd.edit (.. _G.repo "/annotate.lua"))
        (set _G.buf (vim.api.nvim_get_current_buf))
        (vim.fn.writefile
          [(vim.json.encode
             {:line 3
              :symbol :region
              :summary "Restore annotation colors after a scheme change"
              :detail "Changing colorschemes resets highlight groups. This callback restores the annotation colors."})
           (vim.json.encode
             {:line 1
              :symbol :M.setup
              :summary "Set up all commands"
              :detail "Set up everything."})]
          (.. _G.fixtures "/notes/region.jsonl"))
        (set vim.env.NVIM_ANNOTATE_NOTES :region.jsonl)
        (local context (require :config.annotate_context))
        (local gather context.gather)
        (set context.gather
          (fn [b mode row cb]
            (if (= mode :deep)
              (do
                (cb
                  {:root _G.repo
                   :file :annotate.lua
                   :symbols [{:name :M.setup :kind 12 :start_row 0 :sel_row 0 :sel_col 11 :end_row 8}]
                   :entries [{:symbol :M.setup :line 1 :incoming [] :outgoing [] :references []}]})
                nil)
              (gather b mode row cb))))))
    (child.cmd (.. "AnnotateBackend " backend))
    (child.type_keys "3GV4j:Annotate<CR>")
    (await-idle)
    (local reqs (requests))
    (eq (length reqs) 1)
    (eq (. reqs 1 :stdin)
      (table.concat
        ["# Selected source: annotate.lua"
         "    3|   vim.api.nvim_create_autocmd('ColorScheme', {"
         "    4|     callback = function()" "    5|       render.highlights()"
         "    6|     end," "    7|   })"]
        "\n"))
    (local prompt
      (or (and (= backend :claude) (. reqs 1 :argv 2))
        (. reqs 1 :argv (length (. reqs 1 :argv)))))
    (contains prompt "selected lines 3-7")
    (eq (prompt:find :M.setup 1 true) nil)
    (eq (child.lua_func #(= (. package.loaded :config.annotate.documents) nil)) true)
    (eq (summary) [[3 7 :region :deep false]])
    (eq (child.lua_func #(. (_G.R.notes _G.buf) 1 :summary))
      "Restore annotation colors after a scheme change")))

(deftest T.deep "no function under the cursor refuses without spawning"
  (child.lua_func
    (fn []
      (vim.api.nvim_win_set_cursor 0 [3 0])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq (last-notice)
    {:msg "Annotate: no function under cursor" :level vim.log.levels.ERROR})
  (child.lua_func
    (fn []
      (vim.wait 300)
      nil))
  (eq (requests) [])
  (eq
    (child.lua_func
      (fn []
        [(_G.A.busy) (= (. _G.A.jobs _G.buf) nil)
         (_G.marks (. (vim.api.nvim_get_namespaces) :annotate_track))]))
    [false true 0]))

(set T.refuse (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))

(deftest T.refuse "buffers without a file"
  (each [_ setup (ipairs ["enew | setlocal buftype=nofile" :enew "help help"])]
    (child.lua_func
      (fn [setup]
        (set _G.notices [])
        (vim.cmd setup)
        (vim.cmd :Annotate)
        nil)
      setup)
    (eq (child.lua_func (fn [] _G.notices))
      [{:msg "Annotate: buffer has no file" :level vim.log.levels.ERROR}])
    (eq (child.lua_func #(_G.A.busy)) false))
  (child.lua_func
    (fn []
      (vim.wait 300)
      nil))
  (eq (requests) []))

(deftest T.refuse "claude missing from PATH"
  (child.lua_func
    (fn []
      (set vim.env.PATH (vim.fn.tempname))
      (vim.fn.mkdir vim.env.PATH "p")
      (vim.cmd :Annotate)
      nil))
  (eq (child.lua_func (fn [] _G.notices))
    [{:msg "Annotate: claude not found on PATH" :level vim.log.levels.ERROR}])
  (eq (child.lua_func #(_G.A.busy)) false))

(set T.errors (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))

(deftest T.errors "a Codex cleanup failure logs a warning and keeps the result"
  (child.lua_func
    (fn []
      (vim.cmd "AnnotateBackend codex")
      (set _G.notices [])
      (local rmdir vim.uv.fs_rmdir)
      (set vim.uv.fs_rmdir
        (fn [dir]
          (if (dir:find "-annotate-" 1 true)
              (values nil "not empty: private-directory" :ENOTEMPTY)
              (rmdir dir))))
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (completions) 1)
  (eq (child.lua_func #(length _G.notices)) 2)
  (local warning (. (child.fn.readfile (.. (child.fn.stdpath :log) "/annotate.log")) 2))
  (contains warning "could not remove annotation working directory")
  (contains warning "ENOTEMPTY")
  (eq (warning:find "private-directory" 1 true) nil))

(deftest T.errors "launch failure releases tracking marks and the isolated Codex directory"
  (child.lua_func
    (fn []
      (local system vim.system)
      (rawset vim :system
        (fn [argv opts callback]
          (if (not= (. argv 1) :codex) (system argv opts callback)
            (do
              (set _G.workdir opts.cwd)
              (assert (= (vim.fn.isdirectory _G.workdir) 1))
              (error "launch failed" 0)
              nil))))
      (vim.cmd "AnnotateBackend codex")
      (vim.cmd "1,2Annotate")
      (assert (vim.wait 10000 (fn [] (not (_G.A.busy))) 10))
      (assert (= (. (_G.last) :msg) "Annotate: launch failed"))
      (assert (= (vim.fn.isdirectory _G.workdir) 0))
      (assert (and (= (. _G.A.jobs _G.buf) nil) (= (_G.entries) 0)))
      (assert (= (_G.marks (. (vim.api.nvim_get_namespaces) :annotate_track)) 0))
      nil)))

(deftest T.errors "an error result is reported"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :error)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (last-notice)
    {:msg "Annotate: injected failure" :level vim.log.levels.ERROR})
  (eq (completions) 0))

(deftest T.errors "a failed exit reports the last stderr line"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :exit)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (last-notice)
    {:msg "Annotate: boom" :level vim.log.levels.ERROR})
  (eq (completions) 0))

(deftest T.errors "a process killed from outside rolls back the notes it streamed"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (: (. _G.A.jobs _G.buf) :kill 9)
      nil))
  (await-idle)
  (eq (last-notice)
    {:msg "Annotate: claude killed by signal 9" :level vim.log.levels.ERROR})
  (eq (child.lua_func #(length (_G.R.notes _G.buf))) 0)
  (eq (completions) 0))

(deftest T.errors "a run that exits cleanly without a result fails"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :truncate)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (last-notice)
    {:msg "Annotate: claude exited without a result"
     :level vim.log.levels.ERROR})
  (eq (child.lua_func #(length (_G.R.notes _G.buf))) 0)
  (eq (completions) 0))

(set T.cache (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))
(local THREE
  [[0 1 :service.py :file false] [1 2 :charge :file false]
   [5 6 :place_order :file false]])

(deftest T.cache "a finished run is written under the content key"
  (child.cmd :Annotate)
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (= (. _G.A.state _G.buf :key)
          (_G.C.key _G.buf _G.A.backend (. _G.A.models _G.A.backend)))))
    true)
  (eq (child.lua_func #(= (. _G.A.state _G.buf :dirty) nil)) true)
  (local entry (child.lua_func #(_G.C.read (. _G.A.state _G.buf :key))))
  (eq entry.version 1)
  (eq entry.file_done true)
  (eq (vim.tbl_map (fn [n] [n.line n.end_line n.symbol n.scope]) entry.notes)
    [[0 1 :service.py :file] [1 2 :charge :file] [5 6 :place_order :file]]))

(deftest T.cache "reopening an unchanged file restores the notes without a request"
  (child.cmd :Annotate)
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (vim.cmd (.. "bwipeout " _G.buf))
        (vim.fn.delete (.. _G.fixtures "/requests.jsonl"))
        (vim.cmd.edit (.. _G.repo "/service.py"))
        (set _G.buf (vim.api.nvim_get_current_buf))
        [(_G.summary) (_G.A.busy) (= (. _G.A.state _G.buf :dirty) nil)
         (vim.fn.filereadable (.. _G.fixtures "/requests.jsonl"))]))
    [THREE false true 0])
  (child.type_keys "G")
  (eq
    (child.lua_func
      #(. _G.R.state _G.buf :notes (. _G.R.state _G.buf :expanded) :symbol))
    :place_order))

(deftest T.cache "plain Annotate reuses the cache"
  (child.cmd :Annotate)
  (await-idle)
  (child.cmd :Annotate)
  (eq (child.lua_func (fn [] [(_G.A.busy) (_G.last)]))
    [false {:msg "Annotations restored from cache" :level vim.log.levels.INFO}])
  (child.lua_func
    (fn []
      (vim.wait 300)
      nil))
  (eq (length (requests)) 1)
  (eq (summary) THREE))

(deftest T.cache "a restore needs no claude on PATH"
  (child.cmd :Annotate)
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (set vim.env.PATH "")
        (_G.reopen)
        (local restored (_G.summary))
        (vim.cmd :Annotate)
        [(vim.fn.executable :claude) restored (_G.summary) (length (_G.requests))]))
    [0 THREE THREE 1])
  (eq (child.lua_func #(. (_G.last) :msg)) "Annotations restored from cache"))

(deftest T.cache "bang refreshes and rewrites the entry"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (local entry (_G.cache_entry _G.key))
      (local first (vim.tbl_get entry :notes 1))
      (_G.C.write _G.key (vim.tbl_extend :force entry {:notes [first]}))
      (vim.cmd "Annotate!")
      nil))
  (eq (child.lua_func #(_G.A.busy _G.buf)) true)
  (await-idle)
  (eq (length (requests)) 2)
  (eq
    (child.lua_func
      (fn []
        [(= (. _G.A.state _G.buf :key) _G.key)
         (length (vim.tbl_get (_G.cache_entry _G.key) :notes)) (vim.tbl_get (_G.cache_entry _G.key) :file_done)]))
    [true 3 true]))

(deftest T.cache "a refresh drops omitted file notes and keeps deep notes"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (child.lua_func
    (fn []
      (local old (vim.fn.readfile (.. _G.fixtures "/notes/service.jsonl")))
      (vim.fn.writefile [(. old 2)] (.. _G.fixtures "/notes/overview.jsonl"))
      (set vim.env.NVIM_ANNOTATE_NOTES :overview.jsonl)
      (vim.cmd "Annotate!")
      nil))
  (await-idle)
  (local expected [(. THREE 1) [5 6 :place_order :deep false]])
  (eq (summary) expected)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    expected))

(deftest T.cache "a deep-only entry does not stop a file run"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [(_G.cached (. _G.A.state _G.buf :key))
         (vim.tbl_get (_G.cache_entry) :file_done)]))
    [true false])
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :service.jsonl)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (length (requests)) 2)
  (local entry (child.lua_func #(_G.C.read (. _G.A.state _G.buf :key))))
  (eq entry.file_done true)
  (local scopes [])
  (each [_ n (ipairs entry.notes)]
    (tset scopes n.symbol n.scope))
  (eq scopes {:service.py :file :charge :file :place_order :deep}))

(deftest T.cache "a later deep run keeps the entry marked as file-annotated"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq (child.lua_func #(vim.tbl_get (_G.cache_entry) :file_done)) true)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (vim.tbl_map (fn [n] [n.symbol n.scope]) (_G.R.notes _G.buf))))
    [[:service.py :file] [:charge :file] [:place_order :deep]]))

(deftest T.cache "notes survive a save, re-keyed and stale where edited"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.old (. _G.A.state _G.buf :key))
      (vim.api.nvim_buf_set_lines _G.buf 1 2 false ["    return sum(cart)"])
      nil))
  (child.cmd :write)
  (eq
    (child.lua_func
      (fn []
        [(_G.cached _G.old) (_G.cached (. _G.A.state _G.buf :key))
         (not= (. _G.A.state _G.buf :key) _G.old)]))
    [false true true])
  (eq
    (child.lua_func
      (fn []
        (= (. _G.A.state _G.buf :key)
          (_G.C.key _G.buf _G.A.backend (. _G.A.models _G.A.backend)))))
    true)
  (eq (child.lua_func #(_G.entries)) 1)
  (eq (child.lua_func #(vim.tbl_get (_G.cache_entry) :file_done)) true)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    [[0 1 :service.py :file false] [1 2 :charge :file true]
     [5 6 :place_order :file false]])
  (eq (length (requests)) 1))

(deftest T.cache "saved anchors follow inserted lines"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 2 2 false ["# a" "# b"])
      nil))
  (child.cmd :write)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (vim.tbl_map (fn [n] [n.symbol n.line (or n.stale false)]) (_G.R.notes _G.buf))))
    [[:service.py 0 false] [:charge 1 false] [:place_order 7 false]]))

(deftest T.cache "a run that ends on unsaved edits is written by the next save"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf -1 -1 false ["# tail"])
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [(_G.entries) (= (. _G.A.state _G.buf :key) nil)
         (. _G.A.state _G.buf :dirty)]))
    [0 true true])
  (child.cmd :write)
  (eq
    (child.lua_func (fn [] [(_G.entries) (_G.cached (. _G.A.state _G.buf :key))]))
    [1 true])
  (eq
    (length (child.lua_func #(vim.tbl_get (_G.cache_entry) :notes)))
    3))

(deftest T.cache "a save while a run is in flight writes nothing"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.cmd :write)
  (eq (child.lua_func (fn [] [(_G.A.busy _G.buf) (_G.entries)])) [true 0])
  (await-idle)
  (eq (child.lua_func #(_G.entries)) 1))

(deftest T.cache "an edit before a streamed note arrives makes that note stale on reopen"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.4")
      (vim.cmd :Annotate)
      nil))
  (await-spawn)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 5 6 false ["    return charge(cart) + 1"])
      (vim.cmd :write)
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (. (_G.summary) 3)))
    [5 6 :place_order :file true]))

(deftest T.cache "identical source in a second file does not restore the first file notes"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (vim.fn.writefile (vim.fn.readfile (.. _G.repo "/service.py"))
        (.. _G.repo "/copy.py"))
      (vim.cmd.edit (.. _G.repo "/copy.py"))
      nil))
  (eq (child.lua_func #(length (_G.R.notes (vim.api.nvim_get_current_buf)))) 0)
  (eq (summary) THREE))

(deftest T.cache "clear removes the notes and the entry"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (vim.cmd "Annotate clear")
      nil))
  (eq
    (child.lua_func
      (fn [] [(_G.marks) (_G.cached _G.key) (_G.entries) (= (. _G.A.state _G.buf) nil)]))
    [0 false 0 true])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        [(length (_G.R.notes _G.buf)) (_G.A.busy)]))
    [0 false]))

(deftest T.cache "clear cancels runs in flight"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.3")
      (vim.cmd :Annotate)
      nil))
  (await-spawn)
  (child.lua_func
    (fn []
      (set _G.proc (. _G.A.jobs _G.buf))
      (vim.cmd "Annotate clear")
      nil))
  (eq (child.lua_func (fn [] [(_G.A.busy) (. (_G.proc:wait 1000) :signal)]))
    [false 15])
  (child.lua_func
    (fn []
      (vim.wait 1000)
      nil))
  (eq (child.lua_func (fn [] [(_G.marks) (_G.entries) (_G.completions)])) [0 0 0]))

(deftest T.cache "a failed run is not cached"
  (each [_ mode (ipairs [:exit :error :truncate :late])]
    (child.lua_func
      (fn [mode]
        (set vim.env.NVIM_ANNOTATE_FAIL mode)
        (vim.cmd :Annotate)
        nil)
      mode)
    (await-idle)
    (child.cmd :write)
    (eq
      (child.lua_func
        (fn [] [(_G.entries) (= (. _G.A.state _G.buf :key) nil) (. (_G.last) :level)]))
      [0 true vim.log.levels.ERROR]
      mode)))

(deftest T.cache "wiping the buffer keeps the entry"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (set _G.old _G.buf)
      (vim.cmd (.. "bwipeout " _G.buf))
      nil))
  (eq
    (child.lua_func
      (fn []
        [(_G.cached _G.key) (= (. _G.A.state _G.old) nil)
         (= (. _G.R.state _G.old) nil)]))
    [true true true]))

(deftest T.cache "deleting the buffer mid-run cancels it and keeps the entry"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (set vim.env.NVIM_ANNOTATE_DELAY "0.5")
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-spawn)
  (child.lua_func
    (fn []
      (set _G.proc (. _G.A.jobs _G.buf))
      (set vim.v.errmsg "")
      (vim.cmd (.. "bdelete " _G.buf))
      nil))
  (eq
    (child.lua_func
      (fn []
        [(_G.A.busy) (. (_G.proc:wait 1000) :signal) (= (. _G.A.state _G.buf) nil)
         (= (. _G.R.state _G.buf) nil)]))
    [false 15 true true])
  (child.lua_func
    (fn []
      (vim.wait 1500)
      nil))
  (eq
    (child.lua_func
      (fn [] [vim.v.errmsg (_G.cached _G.key) (_G.entries) (_G.completions)]))
    ["" true 1 1])
  (eq
    (child.lua_func
      (fn []
        (vim.cmd.edit (.. _G.repo "/service.py"))
        (_G.summary)))
    THREE))

(deftest T.cache "a file changed outside the editor restores nothing"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (vim.fn.writefile ["def charge(cart):" "    return 0"] (.. _G.repo "/service.py"))
      (vim.cmd "edit!")
      nil))
  (eq
    (child.lua_func
      (fn [] [(length (_G.R.notes _G.buf)) (_G.marks) (_G.A.busy) (_G.entries)]))
    [0 0 false 1])
  (child.lua_func
    (fn []
      (vim.wait 300)
      nil))
  (eq (length (requests)) 1))

(deftest T.cache "reloading unchanged content restores the entry"
  (child.cmd :Annotate)
  (await-idle)
  (child.cmd "edit!")
  (eq (summary) THREE))

(deftest T.cache "an entry whose notes are not a list is ignored"
  (child.lua_func
    (fn []
      (_G.C.write (_G.C.key _G.buf _G.A.backend (. _G.A.models _G.A.backend))
        {:version 1 :file_done true :notes "x"})
      (_G.reopen)
      nil))
  (eq (child.lua_func #(length (_G.R.notes _G.buf))) 0))

(deftest T.cache "notes past the end of the file or malformed are skipped on restore"
  (child.lua_func
    (fn []
      (_G.C.write (_G.C.key _G.buf _G.A.backend (. _G.A.models _G.A.backend))
        {:version 1
         :file_done true
         :notes [{:line 1 :end_line 2 :symbol :charge :summary "s" :detail "d" :scope :file}
          {:line 40 :end_line 41 :symbol :gone :summary "s" :detail "d" :scope :file}
          {:line 5
           :end_line 6
           :symbol :place_order
           :summary 5
           :detail "d"
           :scope :file}
          {:line -1 :summary :negative :detail "d"}
          {:line 1.5 :summary :fractional :detail "d"}
          {:line 2 :end_line 3.5 :summary "fractional end" :detail "d"} :junk]})
      (_G.reopen)
      nil))
  (eq (summary) [[1 2 :charge :file false]]))

(deftest T.cache "a deep request replaces a streaming file run and caches only its own notes"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.5")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (set _G.first (. _G.A.jobs _G.buf))
      (set vim.env.NVIM_ANNOTATE_DELAY "0")
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [(. (_G.first:wait 1000) :signal) (_G.completions) (_G.entries)
         (vim.tbl_get (_G.cache_entry) :file_done)]))
    [15 1 1 false])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    [[5 6 :place_order :deep false]]))

(deftest T.cache "a failed refresh leaves the complete entry untouched"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (set _G.before (vim.fn.readfile (.. (_G.C.dir) "/" _G.key ".json")))
      (set _G.notices [])))
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :late)
      (vim.cmd "Annotate!")
      nil))
  (await-idle)
  (eq (child.lua_func #(. (_G.last) :msg)) "Annotate: lost connection")
  (eq (summary) THREE)
  (child.cmd :write)
  (eq
    (child.lua_func
      (fn []
        [(_G.entries)
         (vim.deep_equal (vim.fn.readfile (.. (_G.C.dir) "/" _G.key ".json")) _G.before)]))
    [1 true])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    THREE))

(deftest T.cache "new deep work can update a complete entry after a failed refresh"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :late)
      (vim.cmd "Annotate!")
      nil))
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL "")
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    [(. THREE 1) (. THREE 2) [5 6 :place_order :deep false]]))

(deftest T.cache "a failed file run does not block a later deep run or rekey on save"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :late)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq (child.lua_func (fn [] [(length (_G.R.notes _G.buf)) (_G.entries)])) [0 0])
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL "")
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq (child.lua_func (fn [] [(_G.completions) (_G.entries)])) [1 1])
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 5 6 false ["    return charge(cart) + 1"])
      (vim.cmd :write)
      nil))
  (eq
    (child.lua_func
      (fn [] [(_G.entries) (vim.tbl_get (_G.cache_entry) :file_done)]))
    [1 false])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    [[5 6 :place_order :deep true]]))

(deftest T.cache "a failed deep run preserves the cached note it replaced on screen"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :late)
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-idle)
  (eq (summary) THREE)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines _G.buf 5 6 false ["    return charge(cart) + 1"])
      (vim.wait 100 (fn [] (. (_G.R.notes _G.buf) 3 :stale)) 5)
      (vim.cmd :write)
      nil))
  (eq
    (child.lua_func
      (fn [] [(_G.entries) (vim.tbl_get (_G.cache_entry) :file_done)]))
    [1 true])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    [(. THREE 1) (. THREE 2) [5 6 :place_order :file true]]))

(deftest T.cache "a file request rolls back a superseded deep run and caches the file notes"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_NOTES :deep.jsonl)
      (set vim.env.NVIM_ANNOTATE_DELAY "1")
      (vim.api.nvim_win_set_cursor 0 [6 4])
      (vim.cmd "Annotate function")
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (set _G.first (. _G.A.jobs _G.buf))
      (set vim.env.NVIM_ANNOTATE_NOTES :service.jsonl)
      (set vim.env.NVIM_ANNOTATE_DELAY "0")
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [(. (_G.first:wait 1000) :signal) (_G.completions)
         (vim.tbl_get (_G.cache_entry) :file_done)]))
    [15 1 true])
  (eq
    (child.lua_func
      (fn []
        (_G.reopen)
        (_G.summary)))
    THREE))

(deftest T.cache "a successful file run clears a failure"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL :late)
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_FAIL "")
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (eq
    (child.lua_func (fn [] [(= (. _G.A.state _G.buf :dirty) nil) (_G.entries)]))
    [true 1])
  (eq (child.lua_func #(vim.tbl_get (_G.cache_entry) :file_done)) true))

(deftest T.cache "runs in different buffers finish independently"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.5")
      (vim.cmd :Annotate)
      nil))
  (await-mark)
  (child.lua_func
    (fn []
      (set _G.first (. _G.A.jobs _G.buf))
      (vim.fn.writefile (vim.fn.readfile (.. _G.repo "/service.py"))
        (.. _G.repo "/copy.py"))
      (vim.cmd.edit (.. _G.repo "/copy.py"))
      (set _G.copy (vim.api.nvim_get_current_buf))
      (set vim.env.NVIM_ANNOTATE_DELAY "0")
      (vim.cmd :Annotate)
      nil))
  (await-idle 20000)
  (eq
    (child.lua_func
      (fn []
        [(. (_G.first:wait 1000) :signal) (_G.completions) (_G.entries)
         (not= (. _G.A.state _G.buf :key) (. _G.A.state _G.copy :key))]))
    [0 2 2 true]))

(set T.command (test.new_set {:hooks {:pre_case boot :post_once child.stop}}))

(deftest T.command "standalone setup owns its hooks and restores notes without a backend"
  (child.restart ["-u" :NONE "-n"])
  (child.lua_func
    (fn []
      (vim.opt.runtimepath:prepend ".")
      (set vim.env.XDG_CACHE_HOME (vim.fn.tempname))
      (set vim.env.PATH (vim.fn.tempname))
      (set vim.g.annotate_backend :codex)
      (set vim.g.annotate_models {:codex :local-test})
      (local annotate (require :config.annotate))
      (annotate.setup)
      (annotate.setup)
      (assert (= (length (vim.api.nvim_get_autocmds {:group :config.annotate})) 7))
      (local cache (require :config.annotate.cache))
      (local render (require :config.annotate.render))
      (vim.cmd.edit "tests/test_annotate.lua")
      (local key (cache.key 0 :codex :local-test))
      (assert
        (cache.write key
          {:version 1
           :file_done true
           :notes [{:line 1 :summary :cached :detail :detail}]}))
      (vim.cmd "edit!")
      (assert (= (. (render.notes 0) 1 :summary) :cached))
      (vim.cmd :Annotate)
      (assert (= (. (render.notes 0) 1 :summary) :cached))
      (vim.cmd "Annotate clear")
      (assert (and (= (length (render.notes 0)) 0) (not (cache.read key))))
      (each [_ module (ipairs [:context :documents :process])]
        (assert (not (. package.loaded (.. "config.annotate." module))) module))
      (each [name (pairs package.loaded)]
        (when (name:match "^config%.")
          (assert (or (= name :config.annotate) (name:match "^config%.annotate%.")) name))))))

(deftest T.command "dispatches scopes from the arguments and the range"
  (child.lua_func
    (fn []
      (set _G.annotation_calls [])
      (set _G.A.run
        (fn [bufnr scope opts]
          (table.insert _G.annotation_calls [bufnr scope opts])
          nil))
      (set _G.A.clear
        (fn [bufnr]
          (table.insert _G.annotation_calls [bufnr :clear])
          nil))
      (vim.cmd :Annotate)
      (vim.cmd "Annotate!")
      (vim.cmd "Annotate function")
      (vim.cmd "2,3Annotate")
      (vim.cmd "Annotate clear")
      (vim.cmd "Annotate nonsense")
      nil))
  (local buf (child.lua_func (fn [] _G.buf)))
  (eq (child.lua_func (fn [] _G.annotation_calls))
    [[buf :file {:force false}] [buf :file {:force true}]
     [buf :function {:force false}] [buf :region {:force false :range [2 3]}]
     [buf :clear]])
  (eq (last-notice)
    {:msg "Annotate: unknown argument nonsense" :level vim.log.levels.ERROR}))

(deftest T.command "switches the backend and restores each backend cache independently"
  (child.cmd :Annotate)
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.claude_key (. _G.A.state _G.buf :key))
      (vim.cmd "AnnotateBackend codex")
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (local request (child.lua_func #(. (_G.requests) 2)))
  (eq request.backend :codex)
  (eq (. request.argv (- (length request.argv) 1)) :gpt-6-luna)
  (eq
    (not=
      (string.find (. request.argv (length request.argv)) "Prompt version" 1 true)
      nil)
    true)
  (contains request.stdin "# Source: service.py")
  (eq (child.fn.isdirectory request.cwd) 0)
  (eq (summary) THREE)
  (eq
    (child.lua_func #(string.match (. (_G.last) :msg) "skipped %d+ malformed$"))
    "skipped 1 malformed")
  (eq
    (child.lua_func
      (fn []
        [(. _G.A.state _G.buf :backend)
         (not= (. _G.A.state _G.buf :key) _G.claude_key) (_G.entries)]))
    [:codex true 2])
  (child.lua_func
    (fn []
      (set _G.codex_key (. _G.A.state _G.buf :key))
      (vim.cmd "AnnotateBackend claude")
      (vim.cmd :Annotate)
      nil))
  (eq
    (child.lua_func
      (fn []
        [(length (_G.requests)) (= (. _G.A.state _G.buf :key) _G.claude_key)
         (_G.summary)]))
    [2 true THREE])
  (child.lua_func
    (fn []
      (vim.cmd "AnnotateBackend codex")
      (vim.cmd :Annotate)
      nil))
  (eq
    (child.lua_func
      (fn []
        [(length (_G.requests)) (= (. _G.A.state _G.buf :key) _G.codex_key)
         (_G.summary)]))
    [2 true THREE]))

(deftest T.command "a backend switch leaves an active run on its original backend"
  (child.lua_func
    (fn []
      (set vim.env.NVIM_ANNOTATE_DELAY "0.2")
      (vim.cmd :Annotate)
      nil))
  (await-spawn)
  (child.cmd "AnnotateBackend codex")
  (await-idle)
  (eq
    (child.lua_func
      (fn []
        [_G.A.backend (. _G.A.state _G.buf :backend) (. (_G.requests) 1 :backend)
         (_G.summary)]))
    [:codex :claude :claude THREE]))

(deftest T.command "a saved backend survives startup while a plain switch stays in the session"
  (local state (vim.fn.tempname))
  (child.lua_func
    (fn [...]
      (set vim.env.XDG_STATE_HOME ...)
      (vim.cmd "AnnotateBackend codex")
      (vim.cmd "AnnotateBackend!")
      nil)
    state)
  (eq (child.lua_func #(. (_G.last) :msg))
    "Saved annotation backend: codex (gpt-6-luna)")
  (eq (child.lua_func (fn [] _G.A.backend)) :codex)
  (child.lua_func
    (fn []
      (vim.cmd "AnnotateBackend! unknown")
      (vim.cmd "AnnotateBackend claude")
      nil))
  (eq (child.lua_func (fn [] _G.A.backend)) :claude)
  (eq (vim.fn.readfile (.. state "/nvim/annotate-backend")) [:codex])
  (local startup (.. "let $XDG_STATE_HOME = " (vim.fn.string state)))
  (child.restart ["--cmd" startup "-u" "init.lua"])
  (eq (child.lua_func #(. (require :config.annotate) :backend)) :codex)
  (child.restart
    ["--cmd" startup "--cmd" "let g:annotate_backend = 'claude'" "-u" "init.lua"])
  (eq (child.lua_func #(. (require :config.annotate) :backend)) :claude))

(deftest T.command "a failed or empty Codex refresh preserves the displayed notes and cache"
  (child.lua_func
    (fn []
      (vim.cmd "AnnotateBackend codex")
      (vim.cmd :Annotate)
      nil))
  (await-idle)
  (child.lua_func
    (fn []
      (set _G.key (. _G.A.state _G.buf :key))
      (set _G.entry (_G.C.read _G.key))))
  (each [mode notice
   (pairs
     {:error "injected failure"
      :empty "codex returned no valid annotations"
      :truncate "codex exited without a result"})]
    (child.lua_func
      (fn [mode]
        (set vim.env.NVIM_ANNOTATE_FAIL mode)
        (vim.cmd "Annotate!")
        nil)
      mode)
    (await-idle)
    (eq
      (child.lua_func
        (fn []
          [(. (_G.last) :msg) (_G.summary)
           (vim.deep_equal (_G.C.read _G.key) _G.entry)]))
      [(.. "Annotate: " notice) THREE true])))

(deftest T.command "config: the command and its autocmds"
  (eq
    (child.lua_func
      (fn []
        (local cmd (. (vim.api.nvim_get_commands []) :Annotate))
        [cmd.nargs cmd.bang cmd.range]))
    ["?" true "."])
  (eq (child.fn.getcompletion "Annotate " :cmdline) [:function :clear])
  (eq (child.fn.getcompletion "Annotate cl" :cmdline) [:clear])
  (eq (child.fn.getcompletion "Annotate f" :cmdline) [:function])
  (eq (child.fn.getcompletion "AnnotateBackend " :cmdline) [:claude :codex])
  (eq (child.fn.getcompletion "AnnotateBackend co" :cmdline) [:codex])
  (child.cmd :AnnotateBackend)
  (eq (child.lua_func #(. (_G.last) :msg)) "Annotation backend: claude (sonnet)")
  (child.cmd "AnnotateBackend unknown")
  (eq (child.lua_func #(. (_G.last) :msg)) "Annotate: unknown backend unknown")
  (local events
    (child.lua_func
      (fn []
        (local out [])
        (each [_ au (ipairs (vim.api.nvim_get_autocmds {:group :config.annotate}))]
          (tset out au.event true))
        out)))
  (eq events
    {:CursorMoved true
     :WinScrolled true
     :ColorScheme true
     :BufUnload true
     :BufWipeout true
     :BufReadPost true
     :BufWritePost true})
  (eq (child.lua_func (fn [] [_G.A.models.claude _G.A.backend])) [:sonnet :claude])
  (eq
    (child.lua_func
      #(not= (. (require :config.annotate_stream) :backends _G.A.backend) nil))
    true))

T
