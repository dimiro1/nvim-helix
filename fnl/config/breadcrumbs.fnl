;; Use Tree-sitter to show the cursor's enclosing scopes in the statusline.
(local api vim.api)
(local ts vim.treesitter)
(local crumbs {:separator " › "})
(local markers [:function :method :class :struct :interface :type :impl :module])

(fn is-scope? [kind]
  "Recognize declaration nodes across parsers while excluding calls such as Lua function_call."
  (if (kind:find :call 1 true) false
      (or (= kind :fn_form) (= kind :lambda_form) (= kind :macro_form)) true
      (accumulate [found false _ marker (ipairs markers) :until found]
        (not= nil (kind:find marker 1 true)))))

(fn build [names]
  "Join outer-to-inner scope names with the same separator the statusline uses after the file."
  (table.concat names crumbs.separator))

(fn declaration [node buf]
  "Read the name from a Fennel macro invocation that Tree-sitter represents as a list."
  (local call (. (node:field :call) 1))
  (local head (and call (ts.get_node_text call buf)))
  (when (or (= head :async-fn) (= head :defcommand) (= head :command!))
    (local name (. (node:field :item) 1))
    (when name
      (if (= head :command!) (. (name:field :content) 1)
          (= (name:type) :symbol) name))))

(fn ancestors [buf row col]
  "Walk the named ancestors at a zero-based byte position, skipping anonymous scopes."
  (local parser (ts.get_parser buf))
  (when parser
    (parser:parse)
    (local fennel? (= (parser:lang) :fennel))
    (var node (parser:named_node_for_range [row col row col]))
    (local names [])
    (while node
      (local kind (node:type))
      (local name (if (and fennel? (= kind :list)) (declaration node buf)
                      (is-scope? kind) (. (node:field :name) 1)))
      (when name (table.insert names 1 (ts.get_node_text name buf)))
      (set node (node:parent)))
    names))

(var last nil)

(fn lookup []
  "Reuse one successful cursor lookup across redraws. Retry if the parser was unavailable."
  (local buf (api.nvim_get_current_buf))
  (local tick (api.nvim_buf_get_changedtick buf))
  (local [line col] (api.nvim_win_get_cursor 0))
  (local ft (. vim.bo buf :filetype))
  (when (or (not last) (not= buf last.buf) (not= tick last.tick) (not= ft last.ft)
            (not= line last.line) (not= col last.col))
    (local (ok names) (pcall ancestors buf (- line 1) col))
    (set last (when (and ok names) {: buf : tick : ft : line : col : names})))
  (and last last.names))

(fn scope-names []
  "Return a fresh list so callers can edit it without changing the displayed trail."
  (local names (lookup))
  (if names (vim.list_slice names) []))

(fn trail []
  "Escape literal percent signs before Neovim interprets the trail as statusline items."
  (local names (lookup))
  (local text (if names (string.gsub (build names) "%%" "%%%%") ""))
  text)

(doto crumbs
  (tset :is_scope is-scope?)
  (tset :build build)
  (tset :scope_names scope-names)
  (tset :trail trail))
