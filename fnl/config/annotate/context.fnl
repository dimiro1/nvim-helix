;; Gather nearby symbols and call relationships within an LSP time budget.
(local {: canonical} (require :config.annotate.path))
(local prompts (require :config.annotate.prompt))
(local kind vim.lsp.protocol.SymbolKind)

(local limits
  {:file {:depth_in 3 :depth_out 1 :callers 5 :callees 10 :symbols 40 :budget_ms 1500}
   :deep {:depth_in 5 :depth_out 1 :callers 5 :callees 10 :symbols 1 :budget_ms 3000}})

(fn callable? [k]
  "Recognize the symbol kinds that may have callers and callees."
  (or (= k kind.Method) (= k kind.Constructor) (= k kind.Function)))

(fn flatten [result]
  "Collect nested classes and callables plus top-level values, preserving zero-based positions."
  (local out [])
  (fn walk [items top?]
    "Visit a document symbol before descending into its children."
    (each [_ s (ipairs (or items []))]
      (when (or (callable? s.kind) (= s.kind kind.Class)
                (and top? (or (= s.kind kind.Variable) (= s.kind kind.Constant))))
        (table.insert out {:name s.name :kind s.kind
                           :start_row s.range.start.line :end_row s.range.end.line
                           :sel_row s.selectionRange.start.line
                           :sel_col s.selectionRange.start.character}))
      (when s.children (walk s.children false))))
  (walk result true)
  out)

(fn enclosing [symbols row]
  "Return the smallest callable containing a zero-based buffer row."
  (accumulate [best nil _ s (ipairs symbols)]
    (if (and (callable? s.kind) (<= s.start_row row s.end_row)
             (or (not best) (<= (- s.end_row s.start_row) (- best.end_row best.start_row))))
        s best)))

(fn symbol-client [buf]
  "Find a language server that can enumerate the document's symbols."
  (. (vim.lsp.get_clients {:bufnr buf :method :textDocument/documentSymbol}) 1))

(fn symbols [buf callback]
  "List document symbols or return an empty list if no server can answer."
  (local client (symbol-client buf))
  (if (not client) (callback [])
      (let [params {:textDocument (vim.lsp.util.make_text_document_params buf)}
            answer (fn [err result] (callback (if err [] (flatten result))))]
        (when (not (client:request :textDocument/documentSymbol params answer buf))
          (callback [])))))

(fn requests [client buf budget complete]
  "Track one run's nested requests and finish once on completion, timeout or cancellation."
  (local active {})
  (var pending 0)
  (var done? false)
  (var timer nil)
  (fn finish [reason]
    "Cancel outstanding work and identify the symbols whose responses are still missing."
    (when (not done?)
      (set done? true)
      (when (and timer (not (timer:is_closing))) (timer:close))
      (local incomplete {})
      (each [id owner (pairs active)]
        (when (not= owner true) (tset incomplete owner true))
        (client:cancel_request id))
      (complete reason incomplete)))
  (fn request [owner method params handler]
    "Keep the parent pending while its handler issues any child requests."
    (when (not done?)
      (var id nil)
      (var answered? false)
      (set pending (+ pending 1))
      (fn answer [err result]
        "Ignore late replies and finish only when every started request has settled."
        (when (not (or done? answered?))
          (set answered? true)
          (when id (tset active id nil))
          (when (not err) (handler (or result [])))
          (set pending (- pending 1))
          (when (= pending 0) (finish nil))))
      (local (ok request-id) (client:request method params answer buf))
      (when (not answered?)
        (if (and ok request-id)
            (do (set id request-id) (tset active id (or owner true)))
            (answer :rejected nil)))))
  (set timer (vim.defer_fn #(finish :timeout) budget))
  (values request #(finish :cancel)))

(fn caller-path [leaf]
  "Follow the parent chain from the outermost caller back to the annotated symbol."
  (local path [])
  (var node leaf)
  (while node
    (table.insert path 1 node.ref)
    (set node node.parent))
  path)

(fn entry [state incomplete]
  "Assemble one symbol's paths in discovery order and flag incomplete results."
  {:symbol state.symbol.name :line (+ state.symbol.sel_row 1)
   :incoming (icollect [_ node (ipairs state.callers)] (when node.leaf (caller-path node)))
   :outgoing state.outgoing :references state.references :incomplete (. incomplete state)})

(fn gather-calls [client buf ctx mode target-row callback]
  "Build call paths within a time budget and fall back to references without a call hierarchy."
  (local documents (require :config.annotate.documents))
  (local settings (. limits mode))
  (local states [])
  (local docs (documents.for_run client ctx.root))
  (local hierarchy? (client:supports_method :textDocument/prepareCallHierarchy buf))
  (local document (vim.lsp.util.make_text_document_params buf))

  (fn complete [reason incomplete]
    "Release temporary documents even when cancellation suppresses the result."
    (docs.close)
    (when (not= reason :cancel)
      (when (= reason :timeout) (set ctx.incomplete true))
      (set ctx.entries (icollect [_ state (ipairs states)] (entry state incomplete)))
      (callback ctx)))
  (local (request cancel) (requests client buf settings.budget_ms complete))

  (fn references [state uri position cap name into]
    "Append a bounded set of reference locations with single-line excerpts."
    (docs.ensure_open uri)
    (request state :textDocument/references
      {:textDocument {: uri} : position :context {:includeDeclaration false}}
      (fn [locations]
        (each [i loc (ipairs locations) :until (> i cap)]
          (local row loc.range.start.line)
          (table.insert into {: name :file (docs.relative loc.uri) :line (+ row 1)
                              :text (docs.slice loc.uri row row) :text_line (+ row 1)})))))

  (fn root-context [state item ref]
    "Show the caller's surrounding lines and share references across paths to the same root."
    (local position item.selectionRange.start)
    (local row position.line)
    (local key (.. item.uri ":" row))
    (set ref.text_line (math.max 1 (- row 2)))
    (set ref.text (docs.slice item.uri (- row 3) (+ row 1)))
    (when (not (. state.roots key))
      (tset state.roots key [])
      (references state item.uri position 3 item.name (. state.roots key)))
    (set ref.references (. state.roots key)))

  (fn incoming [state item parent level counts]
    "Walk toward callers with a shared limit for each depth of this symbol's tree."
    (request state :callHierarchy/incomingCalls {: item}
      (fn [calls]
        (if (= (length calls) 0) (when parent (root-context state item parent.ref))
            (<= level settings.depth_in)
            (each [_ {: from} (ipairs calls) :until (>= (or (. counts level) 0) settings.callers)]
              (tset counts level (+ (or (. counts level) 0) 1))
              (local ref {:name from.name :file (docs.relative from.uri)
                          :line (+ from.selectionRange.start.line 1)})
              (local node {: parent :leaf true : ref})
              (when parent (set parent.leaf false))
              (table.insert state.callers node)
              (incoming state from node (+ level 1) counts))))))

  (fn outgoing [state item]
    "Count only workspace files against the callee limit."
    (request state :callHierarchy/outgoingCalls {: item}
      (fn [calls]
        (each [_ {: to} (ipairs calls) :until (>= (length state.outgoing) settings.callees)]
          (local file (docs.inside to.uri))
          (when file
            (table.insert state.outgoing {:name to.name : file :line (+ to.selectionRange.start.line 1)}))))))

  (fn gather-symbol [symbol]
    "Start the lookups for one symbol while retaining its position in the final output."
    (local state {: symbol :outgoing [] :references [] :callers [] :roots {}})
    (table.insert states state)
    (local position {:line symbol.sel_row :character symbol.sel_col})
    (if hierarchy?
        (request state :textDocument/prepareCallHierarchy {:textDocument document : position}
          (fn [[item]]
            (when item
              (incoming state item nil 1 {})
              (outgoing state item))))
        (references state document.uri position 10 symbol.name state.references)))

  (request nil :textDocument/documentSymbol {:textDocument document}
    (fn [result]
      (set ctx.symbols (flatten result))
      (if (= mode :deep)
          (let [symbol (and target-row (enclosing ctx.symbols target-row))]
            (when symbol (gather-symbol symbol)))
          (each [_ symbol (ipairs ctx.symbols) :until (>= (length states) settings.symbols)]
            (when (callable? symbol.kind) (gather-symbol symbol))))))
  cancel)

(fn gather [handle mode target-row callback]
  "Gather context for a file or function. Regions bypass LSP and include only selected source."
  (local buf (if (= handle 0) (vim.api.nvim_get_current_buf) handle))
  (local client (and (not= mode :region) (symbol-client buf)))
  (local root (canonical (or (vim.fs.root buf ".git") (and client client.root_dir) (vim.fn.getcwd))))
  (local path (canonical (vim.api.nvim_buf_get_name buf)))
  (local ctx {: root :file (or (vim.fs.relpath root path) path) :symbols [] :entries []})
  (if client (gather-calls client buf ctx mode target-row callback)
      (do
        (var cancelled? false)
        (vim.schedule (fn [] (when (not cancelled?) (callback ctx))))
        (fn [] (set cancelled? true)))))

{: limits : flatten : enclosing : symbols : gather
 :render prompts.render :numbered prompts.numbered :prompt prompts.prompt :input prompts.input}
