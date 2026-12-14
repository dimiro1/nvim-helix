;; Check picker routing, preview lifetime and live fzf-lua searches.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))

(fn picker-ready? [header result]
  "Wait for the requested search mode and result in the child's active fzf terminal."
  (vim.wait 5000
    (fn []
      (when (and (= vim.bo.filetype :fzf) (= (vim.fn.mode) :t))
        (local screen (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
        (and (screen:find header 1 true) (not= nil (screen:find result 1 true)))))
    20))

(tset T "Space / accepts input after an empty search and Ctrl-g switches modes"
  (fn []
    (set child.o.columns 140)
    (set child.o.lines 35)
    (local root (.. (child.fn.tempname) "/test project"))
    (child.fn.mkdir (.. root "/.git") :p)
    (child.fn.mkdir (.. root "/lib") :p)
    (child.fn.writefile ["Start here"] (.. root "/TODO.md"))
    (child.fn.writefile ["first line" "function example()"] (.. root "/lib/example.txt"))
    (child.cmd (.. "edit " (child.fn.fnameescape (.. root "/TODO.md"))))
    (child.type_keys "<Space>/")
    (eq (child.lua_func picker-ready? "Fuzzy Search" "0/0") true)
    ;; Typing immediately can skip the empty-result preview callback that used to hang.
    (vim.wait 300)
    (child.type_keys "func")
    (eq (child.lua_func picker-ready? "Fuzzy Search" "example.txt") true)
    (child.type_keys "<C-g>")
    (eq (child.lua_func picker-ready? "Regex Search" "example.txt") true)
    (child.type_keys "<C-g>")
    (eq (child.lua_func picker-ready? "Fuzzy Search" "example.txt") true)
    (child.type_keys "<CR>")
    (eq (vim.wait 5000 #(and (= (child.fn.expand "%:t") "example.txt")
                             (= (child.fn.line ".") 2)) 20) true)))

(fn preview-paths [dir file]
  "Preview a file, its parent and a missing path using one scratch buffer."
  (local (preview close) ((. (require :config.pickers) :path_preview)))
  (local buf (. (preview file) :buf))
  (local lines (vim.api.nvim_buf_get_lines buf 0 -1 false))
  (local filetype (. vim.bo buf :filetype))
  (assert (= buf (. (preview dir) :buf)))
  (local entries (vim.api.nvim_buf_get_lines buf 0 -1 false))
  (assert (= "" (. vim.bo buf :filetype)))
  (assert (= nil (. (preview (.. dir "/missing")) :buf)))
  (close)
  {: lines : filetype : entries :closed (not (vim.api.nvim_buf_is_valid buf))})

(tset T "path_preview reuses its scratch buffer and disposes of it on close"
  (fn []
    (local dir (child.fn.tempname))
    (local file (.. dir "/entry.lua"))
    (child.fn.mkdir dir :p)
    (child.fn.writefile ["return true"] file)
    (eq (child.lua_func preview-paths dir file)
        {:lines ["return true"] :filetype :lua :entries ["entry.lua"] :closed true})))

(tset T "path_preview skips binary files and recovers after the scratch buffer is wiped"
  (fn []
    (child.lua_func
      (fn []
        (local file (vim.fn.tempname))
        (local (preview close) ((. (require :config.pickers) :path_preview)))
        (vim.fn.writefile ["a\nb"] file :b)
        (assert (= nil (. (preview file) :buf)))
        (vim.fn.writefile ["plain text"] file)
        (local first (. (preview file) :buf))
        (vim.api.nvim_buf_delete first {:force true})
        (local second (. (preview file) :buf))
        (assert (and (not= first second) (vim.api.nvim_buf_is_loaded second)))
        (close)
        (close)
        (assert (not (vim.api.nvim_buf_is_valid second)))))))

(fn picker-roots []
  "Record the options passed to fzf-lua before and after the focused project changes."
  (local pickers (require :config.pickers))
  (local project (require :config.project))
  (local fzf (require :fzf-lua))
  (var root "/first")
  (set project.root (fn [] root))
  (fn record [opts]
    "Return the directory and hidden-file flag instead of opening fzf."
    [opts.cwd (or opts.hidden false)])
  (set fzf.files record)
  (set fzf.live_grep record)
  (set fzf.git_status record)
  (fn open [name]
    "Invoke a picker by its registered name."
    ((. pickers name)))
  (local first (open :files))
  (set root "/second")
  [first (open :files) (open :global_search) (open :changed_files) (open :files_cwd)])

(tset T "project pickers resolve roots on each call and files_cwd follows the editor"
  (fn []
    (eq (child.lua_func picker-roots)
        [["/first" true] ["/second" true] ["/second" false] ["/second" false]
         [(child.lua_func #(vim.uv.cwd)) true]])))

;; Keep the expected public actions and their fzf-lua methods together.
(local providers
  {:files :files :files_cwd :files :buffers :buffers :jumps :jumps
   :changed_files :git_status :global_search :live_grep
   :document_symbols :lsp_document_symbols :workspace_symbols :lsp_live_workspace_symbols
   :diagnostics_buffer :diagnostics_document :diagnostics_workspace :diagnostics_workspace
   :definitions :lsp_definitions :type_definitions :lsp_typedefs
   :implementations :lsp_implementations :references :lsp_references})

(fn missing [module names]
  "Return the names of missing functions in the configured child editor."
  (local exports (require module))
  (local absent (icollect [_ name (ipairs names)]
                  (when (not= :function (type (. exports name))) name)))
  (table.sort absent)
  absent)

(tset T "the core picker set is wired"
  (fn []
    (local names (vim.list_extend (vim.tbl_keys providers) [:command_palette :resume]))
    (eq (child.lua_func missing :config.pickers names) [])))

(tset T "the module-backed pickers are re-exported through the registry"
  (fn []
    (local names [:directories :explorer_buffer_dir :zoxide :worktrees])
    (eq (child.lua_func missing :config.pickers names) [])))

(tset T "PROMPTS labels every name-driven picker with a uniform Name> standard"
  (fn []
    (local prompts (child.lua_func #(. (require :config.pickers) :PROMPTS)))
    (local names (vim.list_extend (vim.tbl_keys providers) [:command_palette :zoxide :worktrees]))
    (each [_ name (ipairs names)] (eq (type (. prompts name)) :string name))
    (each [name prompt (pairs prompts)] (eq (not= nil (prompt:match "^%u.*> $")) true name))))

(fn picker-calls [expected]
  "Capture the actual provider and prompt for each action without opening a picker."
  (local pickers (require :config.pickers))
  (local fzf (require :fzf-lua))
  (each [_ method (pairs expected)]
    (tset fzf method (fn [opts] [method opts.prompt])))
  (collect [name (pairs expected)] (values name ((. pickers name)))))

(tset T "each core picker emits its standard prompt"
  (fn []
    (local prompts (child.lua_func #(. (require :config.pickers) :PROMPTS)))
    (local calls (child.lua_func picker-calls providers))
    (each [name method (pairs providers)]
      (eq (. calls name) [method (. prompts name)] name))))

(tset T "fzf-lua provides every picker the wiring calls"
  (fn []
    (local names (vim.list_extend (vim.tbl_values providers) [:resume]))
    (eq (child.lua_func missing :fzf-lua names) [])))

T
