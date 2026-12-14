;; Check effective editor defaults and completion behavior after startup.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))

(fn options [description expected]
  "Register a separate case that checks each option in a freshly configured editor."
  (tset T description
    (fn []
      (each [name value (pairs expected)]
        (eq (. child.o name) value name)))))

(tset T "leader is space" #(eq child.g.mapleader " "))

(tset T "neovide pads the grid on every side"
  (fn []
    (each [_ side (ipairs [:top :bottom :left :right])]
      (eq (. child.g (.. "neovide_padding_" side)) 15 side))))

(tset T "both macOS Option keys send Meta in Neovide"
  #(eq child.g.neovide_input_macos_option_key_is_meta :both))

(options "line numbers are relative with absolute cursor line" {:number true :relativenumber true})
(options "soft wrap is on" {:wrap true :linebreak true :breakindent true})
(options "floats get single borders" {:winborder :single})
;; Filetype plugins own expandtab so Go keeps real tabs.
(options "tabs are four columns wide" {:tabstop 4 :shiftwidth 4 :expandtab false})
(options "sessions restore the layout without terminal jobs"
         {:sessionoptions "blank,buffers,curdir,folds,help,tabpages,winsize"})
(options "native as-you-type completion is on" {:autocomplete true :complete "o^10,.^5,w^5,b^5"})

(tset T "completion uses a fuzzy menu without preselection"
  (fn []
    (local flags (vim.split child.o.completeopt ","))
    (each [_ flag (ipairs [:menuone :noselect :fuzzy :popup])]
      (eq (vim.tbl_contains flags flag) true flag))))

(fn prompts []
  "Read the patterns owned by the command-line completion group."
  (child.lua_func
    (fn []
      (local hooks (vim.api.nvim_get_autocmds {:group :config.cmdlinecomplete :event :CmdlineChanged}))
      (icollect [_ hook (ipairs hooks)] hook.pattern))))

(tset T "cmdline completes as you type (cmdline autocompletion)"
  (fn []
    (eq child.o.wildmode "noselect:lastused,full")
    (eq child.o.wildcharm 26)
    (eq (vim.tbl_contains (vim.split child.o.wildoptions ",") :fuzzy) true)
    (eq (> (length (prompts)) 0) true)))

(tset T "typing a command pops the completion menu unselected"
  (fn []
    (child.type_keys ":" "ech")
    (eq (child.fn.wildmenumode) 1)
    (eq (child.fn.getcmdline) "ech")
    (child.type_keys "<Esc>")))

(tset T "reloading options preserves one completion hook per prompt and unique flags"
  (fn []
    (set child.o.wildoptions "pum,fuzzy")
    (child.cmd "luafile lua/config/options.lua")
    (eq child.o.wildoptions "pum,fuzzy")
    (local patterns (prompts))
    (table.sort patterns)
    (eq patterns ["/" ":" "\\?"])
    (each [_ flag (ipairs ["c" "S"])]
      (local (_ count) (string.gsub child.o.shortmess flag ""))
      (eq count 1 flag))))

(tset T "typing a search pattern pops buffer-word completion"
  (fn []
    (child.api.nvim_buf_set_lines 0 0 -1 false ["alpha" "alpine"])
    (child.type_keys "/" "alp")
    (eq (child.fn.wildmenumode) 1)
    (child.type_keys "<Esc>")))

(tset T "experimental ui2 message layer activates with a UI"
  (fn []
    ;; Headless startup leaves ui2 disabled until a UI attaches.
    (fn count-hooks []
      "Count UI hooks inside the child so callbacks never cross the RPC boundary."
      (length (vim.api.nvim_get_autocmds {:group :nvim.ui2})))
    (eq (child.lua_func count-hooks) 0)
    (child.api.nvim_ui_attach 80 24 {})
    (child.lua_func #((. (require :config.options) :enable_ui2)))
    (eq (> (child.lua_func count-hooks) 0) true)))

(options "search is smart-case" {:ignorecase true :smartcase true})
(options "splits open right and below" {:splitright true :splitbelow true})
(options "the built-in mode message is off (the statusline badge replaces it)" {:showmode false})

(tset T "the tab bar never shows, even with several buffers and tab pages"
  (fn []
    (eq child.o.showtabline 0)
    (child.cmd "edit a.txt | edit b.txt | tabnew")
    (eq child.o.showtabline 0)
    (eq (length (child.api.nvim_list_tabpages)) 2)))

(tset T "the built-in search count is off (the statusline renders it)"
  #(eq (not= nil (string.find child.o.shortmess "S" 1 true)) true))

(tset T "diagnostics: eol text off the cursor line, expanded on it"
  (fn []
    (local config
      (child.lua_func
        (fn []
          (local d (assert (vim.diagnostic.config)))
          [d.severity_sort d.signs d.virtual_text.current_line d.virtual_lines.current_line])))
    (eq config [true true false true])))

(options "gutter is always visible" {:signcolumn :yes})
(options "cursorhold is snappy for document highlight" {:updatetime 250})

T
