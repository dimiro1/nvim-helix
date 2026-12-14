;; Track source ranges so incoming notes follow edits made during a request.
(local api vim.api)
(local ns (api.nvim_create_namespace :annotate_track))

(fn snapshot [buf]
  "Remember where each source line moves while the model reads the original text."
  (local lines (api.nvim_buf_get_lines buf 0 -1 false))
  (local marks (icollect [i _ (ipairs lines)]
                 (api.nvim_buf_set_extmark buf ns (- i 1) 0 {})))
  (fn track [row]
    "Translate a zero-based snapshot row to its current buffer row."
    (local id (. marks (+ row 1)))
    (and id (. (api.nvim_buf_get_extmark_by_id buf ns id {}) 1)))
  (fn release []
    "Remove this buffer's tracking marks when its single active request ends."
    (when (api.nvim_buf_is_loaded buf)
      (api.nvim_buf_clear_namespace buf ns 0 -1)))
  {: buf : lines : track : release :changedtick (api.nvim_buf_get_changedtick buf)})

(fn node-at [buf row]
  "Locate the named node at the first nonblank column when a parser is available."
  (local parser (vim.treesitter.get_parser buf nil {:error false}))
  (when parser
    (parser:parse [row (+ row 1)])
    (local line (or (. (api.nvim_buf_get_lines buf row (+ row 1) false) 1) ""))
    (local col (- (or (line:find "%S") 1) 1))
    (parser:named_node_for_range [row col row col] {:ignore_injections true})))

(fn last-row [node]
  "Convert Tree-sitter's exclusive end position to an inclusive row."
  (local (start _col row col) (node:range))
  (if (and (= col 0) (> row start)) (- row 1) row))

(fn node-end [buf row]
  "Find the largest node starting here, excluding the root of the syntax tree."
  (var node (node-at buf row))
  (var best nil)
  (while (and node (node:parent) (= (node:start) row))
    (set best node)
    (set node (node:parent)))
  (and best (last-row best)))

(local definitions
  {:function_definition true :function_declaration true :generator_function_declaration true
   :method_definition true :method_declaration true :arrow_function true
   :function_expression true :function_item true :method true :function true})

(fn enclosing [buf row]
  "Walk up to a function definition, skipping invocations and other expressions."
  (var node (node-at buf row))
  (while (and node (not (. definitions (node:type))))
    (set node (node:parent)))
  (when node
    (local name (. (node:field :name) 1))
    {:name (if name (vim.treesitter.get_node_text name buf) :function)
     :sel_row (node:start) :end_row (last-row node)}))

(fn better? [candidate best name]
  "Prefer exact symbol names, then the wider of two equally good ranges."
  (if (not best) true
      (not= (= candidate.name name) (= best.name name)) (= candidate.name name)
      (> (- candidate.end_row candidate.start_row) (- best.end_row best.start_row))))

(fn symbol [source symbols name row]
  "Resolve a symbol in snapshot coordinates, falling back to the current syntax tree."
  (local start (source.track row))
  (when start
    (local best
      (accumulate [best nil _ s (ipairs symbols)]
        (if (and (<= s.start_row row s.sel_row) (better? s best name)) s best)))
    (local finish (or (and best (source.track best.end_row)) (node-end source.buf start) start))
    {:start_row start :end_row (math.max start finish)}))

(fn fixed [source target]
  "Follow both ends of a selected region or function across edits."
  (local start (source.track target.start_row))
  (when start
    {:start_row start :end_row (math.max start (or (source.track target.end_row) start))}))

{: snapshot : enclosing : symbol : fixed}
