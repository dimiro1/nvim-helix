;; Translate Claude and Codex streams into a common format for notes.
(local summary-max 80)

(fn splitter []
  "Return a per-stream line reader. Keep unfinished bytes until a later chunk supplies a newline."
  (var fragments [])
  (fn [chunk]
    (var start 1)
    (local lines [])
    (each [nl (chunk:gmatch "()\n")]
      (table.insert fragments (chunk:sub start (- nl 1)))
      (table.insert lines (table.concat fragments))
      (set fragments [])
      (set start (+ nl 1)))
    (when (<= start (length chunk))
      (table.insert fragments (chunk:sub start)))
    lines))

(fn decode [line]
  "Decode a JSON record. An empty table matches none of the note or event shapes."
  (local (ok record) (pcall vim.json.decode line))
  (if (and ok (= :table (type record))) record {}))

(fn clamp [summary]
  "Trim a summary and fit it into 80 characters including the ellipsis."
  (local text (vim.trim summary))
  (if (<= (vim.fn.strchars text) summary-max) text
      (.. (vim.fn.strcharpart text 0 (- summary-max 1)) "…")))

(fn parse-note [line]
  "Read one annotation. Distinguish blank lines and Markdown fences from malformed notes."
  (local text (vim.trim line))
  (if (or (= text "") (vim.startswith text "```")) (values nil :skip)
      (case (decode text)
        (where {:line n : symbol : summary : detail}
               (and (= :number (type n)) (>= n 0) (= (% n 1) 0)
                    (= :string (type symbol) (type summary) (type detail))))
        {:line n : symbol :summary (clamp summary) : detail}
        _ (values nil :malformed))))

(fn claude-argv [model prompt]
  "Request streamed text deltas from Claude without tools or session persistence."
  [:claude "-p" prompt "--model" model "--tools" "" "--strict-mcp-config"
   "--setting-sources" "" "--no-session-persistence" "--output-format" :stream-json
   "--verbose" "--include-partial-messages"])

(fn parse-claude [line]
  "Read text deltas and the terminal result, ignoring unrelated Claude events."
  (local event (decode line))
  (case event
    (where {:type :stream_event
            :event {:type :content_block_delta :delta {:type :text_delta : text}}}
           (= :string (type text)))
    {: text}
    {:type :result :is_error true} {:error (tostring event.result)}
    {:type :result :is_error false} {:done true}))

(fn codex-argv [model prompt]
  "Run Codex in read-only mode with only the supplied context and source."
  [:codex :exec "--json" "--ephemeral" "--ignore-user-config" "--ignore-rules"
   "--skip-git-repo-check" "--sandbox" :read-only "--color" :never
   "--disable" :shell_tool "--disable" :plugins "--disable" :multi_agent "--disable" :multi_agent_v2
   "-c" "approval_policy=\"never\"" "-c" "web_search=\"disabled\""
   "-c" "project_doc_max_bytes=0" "-c" "model_reasoning_effort=\"low\""
   "--model" model (.. "Use only the supplied context and source. Do not use tools.\n\n" prompt)])

(fn parse-codex [line]
  "Read final messages and turn outcomes. Older Codex versions omit the phase field."
  (local event (decode line))
  (case event
    (where {:type :item.completed :item {:type :agent_message : text}}
           (and (= :string (type text))
                (or (= nil event.item.phase) (= :final_answer event.item.phase))))
    {:text (.. text "\n")}
    {:type :turn.completed} {:done true}
    (where {:type :turn.failed :error {: message}} (= :string (type message))) {:error message}
    {:type :turn.failed} {:error "codex turn failed"}
    (where {:type :error : message} (= :string (type message))) {:error message}))

{: splitter :parse_note parse-note
 :backends {:claude {:argv claude-argv :parse parse-claude}
            :codex {:isolated true :argv codex-argv :parse parse-codex}}}
