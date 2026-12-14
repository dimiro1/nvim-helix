;; Global mappings. Buffer-local keys live with their feature or ftplugin.
(import-macros {: defkeys : lazy-call} :fnl.config.macros)
(local actions (require :config.keymap_actions))

(fn pick [name]
  "Load the picker module and call the named picker only when the mapping runs."
  (fn [] ((. (require :config.pickers) name))))

(defkeys
  {:bindings
   [;; Files, pickers and workspaces
    [:n "<Leader>f" (pick :files) "Open file picker (workspace root)"]
    [:n "<Leader>F" (pick :files_cwd) "Open file picker (current dir)"]
    [:n "<Leader>b" (pick :buffers) "Open buffer picker"]
    [:n "<Leader>q" (lazy-call :mini.bufremove :delete) "Close buffer (keep splits)"]
    [:n "<Leader>j" (pick :jumps) "Open jumplist picker"]
    [:n "<Leader>s" (pick :document_symbols) "Open symbol picker"]
    [:n "<Leader>S" (pick :workspace_symbols) "Open workspace symbol picker"]
    [:n "<Leader>d" (pick :diagnostics_buffer) "Open diagnostic picker (buffer)"]
    [:n "<Leader>D" (pick :diagnostics_workspace) "Open diagnostic picker (workspace)"]
    [:n "<Leader>/" (pick :global_search) "Global search in workspace"]
    [:n "<Leader>?" (pick :command_palette) "Open command palette"]
    [:n "<Leader>'" (pick :resume) "Open last picker"]
    [:n "<Leader>e" (pick :directories) "Search directories in workspace"]
    [:n "<Leader>E" (lazy-call :config.explorer :browse_workspace) "Browse workspace directory"]
    [:n "<Leader>z" (pick :zoxide) "Open recent directory picker (zoxide)"]
    [:n "<Leader>W" (pick :worktrees) "Open worktree picker (switch workspace)"]
    [:n "<Leader>." (pick :explorer_buffer_dir) "Open file explorer (buffer's directory)"]

    ;; Git
    [:n "<Leader>g" (pick :changed_files) "Open changed file picker"]
    [:n "<Leader>G" (lazy-call :mini.diff :toggle_overlay 0) "Toggle git diff overlay"]
    [[:n :x] "<Leader>l" (lazy-call :config.permalink :copy) "Copy git permalink"]
    [[:n :x] "<Leader>L" (lazy-call :config.permalink :open) "Open git permalink in browser"]

    ;; Language navigation and edits
    [:n "gd" (pick :definitions) "Goto definition"]
    [:n "gy" (pick :type_definitions) "Goto type definition"]
    [:n "gi" (pick :implementations) "Goto implementation"]
    [:n "gr" (pick :references) "Goto references"]
    [:n "<Leader>k" (lazy-call :config.lsp :hover) "Show docs under cursor"]
    [:n "<Leader>r" vim.lsp.buf.rename "Rename symbol"]
    [[:n :x] "<Leader>a" vim.lsp.buf.code_action "Apply code action"]

    ;; Clipboard, comments and movement
    [[:n :x] "<Leader>y" "\"+y" "Yank to clipboard"]
    [:n "<Leader>Y" "\"+yy" "Yank line to clipboard"]
    [[:n :x] "<Leader>p" "\"+p" "Paste clipboard after"]
    [:n "<Leader>P" "\"+P" "Paste clipboard before"]
    [:x "<Leader>R" "\"+p" "Replace selection with clipboard"]
    [:n "<Leader>c" "gcc" "Toggle comment" {:remap true}]
    [:x "<Leader>c" "gc" "Toggle comment" {:remap true}]
    [[:n :x] "<Leader>omh" (actions.move_text :left) "Move text left"]
    [[:n :x] "<Leader>omj" (actions.move_text :down) "Move text down"]
    [[:n :x] "<Leader>omk" (actions.move_text :up) "Move text up"]
    [[:n :x] "<Leader>oml" (actions.move_text :right) "Move text right"]

    ;; Search and text objects. gw shadows Vim's format operator, gq remains.
    [:n "<Esc><Esc>" "<Cmd>nohlsearch<CR>" "Clear search highlights"]
    [[:n :x] "gw" (lazy-call :flash :jump) "Jump (flash)"]
    [[:x :o] "iq" (actions.pair_textobject :i :q) "Quotes (inner)"]
    [[:x :o] "aq" (actions.pair_textobject :a :q) "Quotes (around)"]
    [[:x :o] "im" (actions.pair_textobject :i :m) "Surrounding pair (inner)"]
    [[:x :o] "am" (actions.pair_textobject :a :m) "Surrounding pair (around)"]

    ;; Open the window infobox directly. A bare Ctrl-w remap can time out
    ;; while which-key suspends its triggers for a fast Space w.
    [:n "<Leader>w" (lazy-call :which-key :show {:keys "<C-w>"}) "Window mode"]
    [:n "<C-w><" (actions.resize_width "<") "Move vertical separator left"]
    [:n "<C-w>>" (actions.resize_width ">") "Move vertical separator right"]
    [:n "<C-w>1" (actions.window_number 1) "Go to window 1"]
    [:n "<C-w>2" (actions.window_number 2) "Go to window 2"]
    [:n "<C-w>3" (actions.window_number 3) "Go to window 3"]
    [:n "<C-w>4" (actions.window_number 4) "Go to window 4"]
    [[:n :i :t] "<C-1>" (actions.window_number 1) "Go to window 1"]
    [[:n :i :t] "<C-2>" (actions.window_number 2) "Go to window 2"]
    [[:n :i :t] "<C-3>" (actions.window_number 3) "Go to window 3"]
    [[:n :i :t] "<C-4>" (actions.window_number 4) "Go to window 4"]
    [:n "<C-w>m" (lazy-call :config.zoom :toggle) "Zoom window (toggle)"]
    [[:n :t] "<C-\\>" (lazy-call :config.terminal :toggle) "Toggle floating terminal"]
    [:t "<Esc><Esc>" "<C-\\><C-n>" "Leave terminal mode"]

    ;; Insert completion. mini.pairs already returns encoded keys.
    [:i "<Tab>" actions.tab "Accept completion, jump to next snippet field, or indent" {:expr true}]
    [:i "<CR>" actions.enter "Accept highlighted completion or start a new line"
     {:expr true :replace_keycodes false}]

    ;; Ctrl-z triggers wildcharm inside a mapping. Ctrl-e dismisses the
    ;; menu before history or cursor movement.
    [:c "<C-n>" (actions.cmdline_keys "<C-z>" "<C-n>") "Next cmdline completion, else newer history" {:expr true}]
    [:c "<Up>" (actions.cmdline_keys "<C-e><S-Up>" "<S-Up>") "Older cmdline history" {:expr true}]
    [:c "<Down>" (actions.cmdline_keys "<C-e><S-Down>" "<S-Down>") "Newer cmdline history" {:expr true}]
    [:c "<C-k>" actions.delete_to_end "Delete cmdline from cursor to end" {:expr true}]
    [:c "<C-a>" (actions.cmdline_keys "<C-e><Home>" "<Home>") "Cursor to start of cmdline" {:expr true}]
    [:c "<C-e>" (actions.cmdline_keys "<C-e><End>" "<End>") "Cursor to end of cmdline" {:expr true}]]

   ;; Each row defines both inner and around selections.
   :textobjects
   [[:f :function  "Function"]
    [:c :class     "Type"]
    [:a :parameter "Argument"]]

   ;; The motion key and capture can differ from the selection above.
   :motions
   [[:f "@function.outer"  "function"]
    [:t "@class.outer"     "type"]
    [:a "@parameter.inner" "argument"]]})
