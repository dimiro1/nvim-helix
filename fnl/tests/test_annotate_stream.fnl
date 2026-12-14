;; Check how partial CLI output becomes notes, errors and completion events.
(local test (require :mini.test))
(local stream (require :config.annotate.stream))
(local T (test.new_set))
(local eq test.expect.equality)

(tset T "the original Lua path resolves to the same module"
  (fn []
    (eq (= (require :config.annotate_stream) stream) true)))

(set T.splitter (test.new_set))

(tset T.splitter "returns complete lines and keeps the remainder"
  (fn []
    (local split (stream.splitter))
    (eq (split "{\"a\"") [])
    (eq (split ":1}\n{\"b\"") ["{\"a\":1}"])
    (eq (split ":2}\n") ["{\"b\":2}"])))

(tset T.splitter "returns several lines from one chunk"
  (fn []
    (local split (stream.splitter))
    (eq (split "a\nb\nc") ["a" "b"])
    (eq (split "\n") ["c"])))

(tset T.splitter "keeps separate byte fragments per stream and preserves blank lines"
  (fn []
    (local first (stream.splitter))
    (local second (stream.splitter))
    (local text "λ 🦊")
    (eq (second "pending") [])
    (for [i 1 (length text)]
      (eq (first (text:sub i i)) []))
    (eq (first "") [])
    (eq (first "\n\nlast") [text ""])
    (eq (second " work\n") ["pending work"])
    (eq (first "\n") ["last"])))

(set T.parse_note (test.new_set))

(tset T.parse_note "reads a valid note"
  (fn []
    (eq (stream.parse_note "{\"line\":12,\"symbol\":\"place_order\",\"summary\":\"s\",\"detail\":\"d\"}")
        {:line 12 :symbol :place_order :summary :s :detail :d})))

(tset T.parse_note "accepts line 0 for the overview"
  (fn []
    (local note (stream.parse_note (vim.json.encode {:line 0 :symbol :file :summary :s :detail :d})))
    (eq (and note note.line) 0)))

(tset T.parse_note "skips fences and blank lines"
  (fn []
    (each [_ line (ipairs ["```json" "```" "" "   "])]
      (eq [(stream.parse_note line)] [nil :skip] line))))

(tset T.parse_note "rejects malformed input"
  (fn []
    (fn reject [line]
      "Check both return values and identify the offending input on failure."
      (eq [(stream.parse_note line)] [nil :malformed] line))
    (reject "Here are the notes:")
    (each [_ row (ipairs [{:line -1 :symbol :x :summary :s :detail :d}
                          {:line 1.5 :symbol :x :summary :s :detail :d}
                          {:line 1 :summary :s :detail :d}
                          {:line 1 :symbol :x :detail :d}
                          {:line 1 :symbol :x :summary :s}
                          {:line "1" :symbol :x :summary :s :detail :d}
                          {:line 1 :symbol 5 :summary :s :detail :d}
                          {:line 1 :symbol :x :summary vim.NIL :detail :d}
                          {:line 1 :symbol :x :summary :s :detail false}
                          [1 2] 42])]
      (reject (vim.json.encode row)))))

(tset T.parse_note "trims and truncates the summary to 80 characters"
  (fn []
    (fn summary-of [summary]
      "Parse a note with just the summary varied."
      (local line (vim.json.encode {:line 1 :symbol :x : summary :detail :d}))
      (. (assert (stream.parse_note line)) :summary))
    (local long (summary-of (string.rep "a" 100)))
    (eq (vim.fn.strchars long) 80)
    (eq long (.. (string.rep "a" 79) "…"))
    (eq (summary-of "  hi  ") "hi")
    (eq (summary-of (string.rep "a" 80)) (string.rep "a" 80))
    (eq (summary-of (string.rep "λ" 81)) (.. (string.rep "λ" 79) "…"))))

(local claude-tests (test.new_set))
(tset T "backends.claude" claude-tests)
(local claude stream.backends.claude)

(tset claude-tests "builds the argv"
  (fn []
    (eq (claude.argv :sonnet "P")
        ["claude" "-p" "P" "--model" "sonnet" "--tools" "" "--strict-mcp-config"
         "--setting-sources" "" "--no-session-persistence" "--output-format" "stream-json"
         "--verbose" "--include-partial-messages"])))

(tset claude-tests "parses recorded event shapes"
  (fn []
    (fn event [payload]
      "Feed one recorded event to the Claude stream parser as JSON."
      (claude.parse (vim.json.encode payload)))
    (eq (event {:type :stream_event
                :event {:type :content_block_delta :index 0
                        :delta {:type :text_delta :text "{\"line\":1"}}})
        {:text "{\"line\":1"})
    (eq (event {:type :result :subtype :success :is_error false :result :x}) {:done true})
    (local message "There's an issue with the selected model")
    (eq (event {:type :result :subtype :success :is_error true :result message}) {:error message})
    (eq (event {:type :assistant :message (vim.empty_dict)}) nil)
    (eq (event {:type :stream_event :event {:type :content_block_start}}) nil)
    (eq (event {:type :stream_event :event {:type :content_block_delta :delta {:type :input_json_delta}}}) nil)
    (eq (event {:type :stream_event :event {:type :content_block_delta :delta vim.NIL}}) nil)
    (eq (event {:type :result :is_error "false"}) nil)
    (eq (claude.parse "not json") nil)
    (eq (claude.parse "") nil)))

(local codex-tests (test.new_set))
(tset T "backends.codex" codex-tests)
(local codex stream.backends.codex)

(tset codex-tests "runs in an isolated directory and keeps the prompt in a single argument"
  (fn []
    (eq codex.isolated true)
    (eq (codex.argv :model "first\nsecond")
        ["codex" "exec" "--json" "--ephemeral" "--ignore-user-config" "--ignore-rules"
         "--skip-git-repo-check" "--sandbox" "read-only" "--color" "never"
         "--disable" "shell_tool" "--disable" "plugins" "--disable" "multi_agent" "--disable" "multi_agent_v2"
         "-c" "approval_policy=\"never\"" "-c" "web_search=\"disabled\""
         "-c" "project_doc_max_bytes=0" "-c" "model_reasoning_effort=\"low\""
         "--model" "model" "Use only the supplied context and source. Do not use tools.\n\nfirst\nsecond"])))

(tset codex-tests "parses final messages and terminal events"
  (fn []
    (fn event [payload]
      "Feed one recorded event to the Codex stream parser as JSON."
      (codex.parse (vim.json.encode payload)))
    (eq (event {:type :item.completed :item {:type :agent_message :phase :final_answer :text "a\nb"}})
        {:text "a\nb\n"})
    (eq (event {:type :item.completed :item {:type :agent_message :text "old CLI"}}) {:text "old CLI\n"})
    (eq (event {:type :turn.completed :usage (vim.empty_dict)}) {:done true})
    (eq (event {:type :turn.failed :error {:message :failed}}) {:error :failed})
    (eq (event {:type :turn.failed :error vim.NIL}) {:error "codex turn failed"})
    (eq (event {:type :turn.failed :error {:message false}}) {:error "codex turn failed"})
    (eq (event {:type :item.completed :item false}) nil)
    (eq (event {:type :error :message "no credentials"}) {:error "no credentials"})
    (eq (event {:type :item.completed :item {:type :agent_message :phase :commentary :text :working}}) nil)
    (eq (event {:type :item.completed :item {:type :reasoning :text :thinking}}) nil)
    (eq (event {:type :item.updated :item {:type :agent_message :text :partial}}) nil)
    (eq (codex.parse "not json") nil)))

T
