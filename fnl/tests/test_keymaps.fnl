;; Compare live bindings with their declarations and check key conflicts.
(import-macros {: deftest} :fnl.tests.macros)
(local (T child) (dofile "tests/helpers/editor.lua"))
(local {: eq : contains : eventually} (dofile "tests/helpers/expect.lua"))

(deftest T "the generated declarations own every global spec and its mapping options"
  (child.lua_func
    (fn []
      (local generated (assert (. package.loaded :config.keymap_specs)))
      (assert (= (. (require :config.keymaps) :specs) generated))
      (local seen [])
      (each [_ spec (ipairs generated)]
        (local mode (. spec 1))
          (local modes (if (= (type mode) :table) mode [mode]))
        (each [_ mode (ipairs modes)]
          (local key (.. mode " " (. spec 2)))
          (assert (not (. seen key)) (.. "Duplicate mapping: " key))
          (tset seen key true)
          (local info (vim.fn.maparg (. spec 2) mode false true))
          (assert (= (or info.callback info.rhs) (. spec 3)) key)
          (assert (and (= info.desc (. spec 4)) (= info.silent 1)) key)
          (assert (= info.expr (or (and spec.expr 1) 0)) key)
          (assert (= info.noremap (or (and spec.remap 0) 1)) key)
          (assert
            (= info.replace_keycodes
              (or (and spec.expr (not= spec.replace_keycodes false) 1) 0))
            key))))))

(deftest T "every spec in the keymap data is mapped"
  (local unmapped
    (child.lua_func
      (fn []
        (local out [])
        (each [_ spec (ipairs (. (require :config.keymaps) :specs))]
          (local mode (. spec 1))
          (local modes (if (= (type mode) :table) mode [mode]))
          (each [_ m (ipairs modes)]
            (when (vim.tbl_isempty (vim.fn.maparg (. spec 2) m false true))
              (table.insert out (.. m " " (. spec 2))))))
        out)))
  (eq unmapped []))

(deftest T "every mapping has a description for the infobox"
  (local missing
    (child.lua_func
      (fn []
        (local out [])
        (each [_ spec (ipairs (. (require :config.keymaps) :specs))]
          (local mode (. spec 1))
          (local modes (if (= (type mode) :table) mode [mode]))
          (each [_ m (ipairs modes)]
            (local info (vim.fn.maparg (. spec 2) m false true))
            (when (or (= info.desc nil) (= info.desc ""))
              (table.insert out (.. m " " (. spec 2))))))
        out)))
  (eq missing []))

(deftest T "neovim default gr-family is removed so gr fires instantly"
  (each [_ lhs (ipairs [:grr :grn :gri :grt :grx])]
    (eq (child.lua_func (fn [lhs] (vim.fn.maparg lhs "n")) lhs) "" lhs))
  (eq (child.fn.maparg :gra "n") "")
  (eq (child.fn.maparg :gra "x") ""))

(deftest T "nothing gr-prefixed shadows gr — in any mode, ever"
  (local leftovers
    (child.lua_func
      (fn []
        (local out [])
        (each [_ mode (ipairs ["n" "x"])]
          (each [_ map (ipairs (vim.api.nvim_get_keymap mode))]
            (when (and (vim.startswith map.lhs :gr) (> (length map.lhs) 2))
              (table.insert out (.. mode " " map.lhs)))))
        out)))
  (eq leftovers []))

(deftest T "LSP jumps are mapped"
  (each [_ lhs (ipairs [:gd :gy :gi :gr])]
    (eq
      (child.lua_func
        (fn [lhs] (vim.tbl_isempty (vim.fn.maparg lhs "n" false true)))
        lhs)
      false)))

(deftest T "gw jumps with flash labels in normal and visual mode"
  (each [_ mode (ipairs ["n" "x"])]
    (eq
      (child.lua_func (fn [mode] (. (vim.fn.maparg :gw mode false true) :desc)) mode)
      "Jump (flash)"
      mode))
  (eq (child.fn.maparg :gW "n") ""))

(deftest T "gw searches and jumps to a visible match"
  (set child.o.lines 20)
  (set child.o.columns 80)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines 0 0 -1 false [:start "" "  needle here" "" :end])
      (vim.api.nvim_win_set_cursor 0 [1 0])
      nil))
  (child.type_keys 25 :gw :needle "<CR>")
  (eventually child.is_blocked false 2000)
  (eq (child.api.nvim_win_get_cursor 0) [3 2])
  (eq
    (child.lua_func #(string.find (vim.fn.execute :messages) "Flash error" 1 true))
    vim.NIL))

(deftest T "flash leaves the f/t/F/T and / search grammar stock"
  (each [_ mode (ipairs ["n" "x" "o"])]
    (each [_ lhs (ipairs ["f" "t" "F" "T" ";" ","])]
      (eq (child.lua_func (fn [lhs mode] (vim.fn.maparg lhs mode)) lhs mode) ""
        (.. mode " " lhs)))))

(deftest T "space-w opens the window infobox, not a remap to a bare <C-w>"
  (eq
    (child.lua_func
      (fn []
        (local map (vim.fn.maparg "<Leader>w" "n" false true))
        {:rhs map.rhs :callback (type map.callback) :remap (= map.noremap 0)}))
    {:callback :function :remap false})
  (eq (child.lua_func #(. (vim.fn.maparg "<Leader>w" "n" false true) :desc))
    "Window mode"))

(deftest T "space-w shows the window infobox even when typed quickly"
  (child.lua_func
    (fn []
      (vim.defer_fn
        (fn []
          (local text [])
          (each [_ win (ipairs (vim.api.nvim_list_wins))]
            (local buf (vim.api.nvim_win_get_buf win))
            (when (= (. vim.bo buf :filetype) :wk)
              (vim.list_extend text (vim.api.nvim_buf_get_lines buf 0 -1 false))))
          (set _G.infobox_text (table.concat text "\n"))
          (vim.api.nvim_input "<Esc>")
          nil)
        600)
      nil))
  (child.type_keys "<Space>w")
  (eventually
    (fn [] (and (not (child.is_blocked)) (child.lua_func #(not= _G.infobox_text nil))))
    true 2000)
  (local text (child.lua_func (fn [] _G.infobox_text)))
  (contains text "Zoom window")
  (contains text "Move vertical separator left"))

(deftest T "space-w runs native window commands"
  (child.cmd "edit init.lua")
  (child.type_keys "<Space>w" "v")
  (eq (length (child.api.nvim_tabpage_list_wins 0)) 2)
  (child.type_keys "<Space>w" "o")
  (eq (length (child.api.nvim_tabpage_list_wins 0)) 1))

(deftest T "width resize command follows the key as a separator arrow"
  (local cmd
    (fn [key has-right count]
      (child.lua_func
        (fn [key has-right count]
          ((. (require :config.keymaps) :width_resize_cmd) key has-right count))
        key
        has-right
        count)))
  (eq (cmd ">" true 1) "vertical resize +1")
  (eq (cmd "<" true 1) "vertical resize -1")
  (eq (cmd ">" false 1) "vertical resize -1")
  (eq (cmd "<" false 1) "vertical resize +1")
  (eq (cmd "<" false 7) "vertical resize +7"))

(deftest T "width resize keys replace the native grow/shrink"
  (eq (child.lua_func #(. (vim.fn.maparg "<C-w><" "n" false true) :desc))
    "Move vertical separator left")
  (eq (child.lua_func #(. (vim.fn.maparg "<C-w>>" "n" false true) :desc))
    "Move vertical separator right"))

(deftest T "number keys select windows in screen order through either prefix"
  (each [_ layout
   (ipairs
     ["vsplit | split | wincmd h | split" "split | vsplit | wincmd k | vsplit"])]
    (child.cmd :only)
    (child.cmd layout)
    (local corners
      (child.lua_func
        (fn []
          (local wins (vim.api.nvim_tabpage_list_wins 0))
          (table.sort wins
            (fn [a b]
              (local x (vim.api.nvim_win_get_position a))
              (local y (vim.api.nvim_win_get_position b))
              (if (= (. x 1) (. y 1)) (< (. x 2) (. y 2)) (< (. x 1) (. y 1)))))
          wins)))
    (each [_ prefix (ipairs ["<C-w>" "<Space>w"])]
      (each [_ index (ipairs [4 1 3 2])]
        (child.type_keys prefix (tostring index))
        (eq (child.api.nvim_get_current_win) (. corners index))))))

(deftest T "number keys stop at four so higher digits stay native counts"
  (for [index 1 4]
    (eq
      (child.lua_func
        (fn [index] (. (vim.fn.maparg (.. "<C-w>" index) "n" false true) :desc))
        index)
      (.. "Go to window " index)))
  (for [index 5 9]
    (eq (child.fn.maparg (.. "<C-w>" index) "n") ""))
  (child.cmd :split)
  (local height (child.api.nvim_win_get_height 0))
  (child.type_keys "<C-w>" "5" "-")
  (eq (child.api.nvim_win_get_height 0) (- height 5)))

(deftest T "ctrl-digit selects windows in normal, insert, and terminal mode"
  (for [index 1 4]
    (each [_ mode (ipairs ["n" "i" "t"])]
      (eq
        (child.lua_func
          (fn [index mode] (. (vim.fn.maparg (.. "<C-" index ">") mode false true) :desc))
          index
          mode)
        (.. "Go to window " index))))
  (for [index 5 9]
    (eq (child.fn.maparg (.. "<C-" index ">") "n") ""))
  (local left (child.api.nvim_get_current_win))
  (child.cmd :vsplit)
  (local right (child.api.nvim_get_current_win))
  (each [index win (ipairs [left right right right])]
    (child.type_keys (.. "<C-" index ">"))
    (eq (child.api.nvim_get_current_win) win))
  (child.type_keys "<C-1>" "i" "<C-2>")
  (eq (child.api.nvim_get_current_win) right)
  (eq (child.fn.mode) "i")
  (child.type_keys "<Esc>")
  (child.api.nvim_set_current_win left)
  (child.cmd :terminal)
  (child.cmd :startinsert)
  (eq (child.fn.mode) "t")
  (child.type_keys "<C-2>")
  (eq (child.api.nvim_get_current_win) right))

(deftest T "number keys handle a single window and spanning windows"
  (local top (child.api.nvim_get_current_win))
  (for [index 1 4]
    (child.type_keys "<C-w>" (tostring index))
    (eq (child.api.nvim_get_current_win) top))
  (child.cmd :split)
  (local left (child.api.nvim_get_current_win))
  (child.cmd :vsplit)
  (local right (child.api.nvim_get_current_win))
  (each [index win (ipairs [top left right right])]
    (child.type_keys "<C-w>" (tostring index))
    (eq (child.api.nvim_get_current_win) win)))

(deftest T "number keys read across before wrapping in uneven layouts"
  (set child.o.lines 40)
  (local top-left (child.api.nvim_get_current_win))
  (child.cmd :vsplit)
  (local top-right (child.api.nvim_get_current_win))
  (child.cmd :split)
  (local bottom-right (child.api.nvim_get_current_win))
  (child.api.nvim_set_current_win top-left)
  (child.cmd :split)
  (local bottom-left (child.api.nvim_get_current_win))
  (child.cmd "resize 8")
  (each [_ prefix (ipairs ["<C-w>" "<Space>w"])]
    (each [index win (ipairs [top-left top-right bottom-right bottom-left])]
      (child.type_keys prefix (tostring index))
      (eq (child.api.nvim_get_current_win) win))))

(deftest T "number keys ignore floats and windows in other tabs"
  (local left (child.api.nvim_get_current_win))
  (child.cmd :vsplit)
  (local right (child.api.nvim_get_current_win))
  (child.cmd "tabnew | tabprevious")
  (child.lua_func
    (fn []
      (vim.api.nvim_open_win (vim.api.nvim_create_buf false true) true
        {:relative :editor :row 0 :col 0 :width 10 :height 3})
      nil))
  (each [_ prefix (ipairs ["<C-w>" "<Space>w"])]
    (each [index win (ipairs [left right right right])]
      (child.type_keys prefix (tostring index))
      (eq (child.api.nvim_get_current_win) win))))

(fn split-side-by-side []
  "Open two columns with enough room to resize them."
  (set child.o.columns 101)
  (child.lua_func
    (fn []
      (vim.cmd :vsplit)
      (vim.cmd "1wincmd w")
      (vim.cmd "vertical resize 50")
      nil))
  nil)

(fn left-width []
  "Read the width of the left window."
  (child.lua_func #(vim.api.nvim_win_get_width (vim.fn.win_getid 1))))

(deftest T "in the left window the separator follows the key"
  (split-side-by-side)
  (eq (child.fn.winnr) 1)
  (child.type_keys "<C-w>" ">")
  (eq (left-width) 51)
  (child.type_keys "<C-w>" "<")
  (child.type_keys "<C-w>" "<")
  (eq (left-width) 49))

(deftest T "in the rightmost window the separator still follows the key"
  (split-side-by-side)
  (child.cmd "wincmd l")
  (eq (child.fn.winnr) 2)
  (child.type_keys "<C-w>" ">")
  (eq (left-width) 51)
  (child.type_keys "<C-w>" "<")
  (child.type_keys "<C-w>" "<")
  (eq (left-width) 49)
  (eq (child.fn.winnr) 2))

(deftest T "in a middle window the right separator follows the key"
  (set child.o.columns 152)
  (child.lua_func
    (fn []
      (vim.cmd "vsplit | vsplit")
      (vim.cmd "wincmd =")
      (vim.cmd "2wincmd w")
      nil))
  (local right-edge
    (fn []
      (child.lua_func
        #(+ (. (vim.fn.win_screenpos 0) 2) (vim.api.nvim_win_get_width 0)))))
  (local before (right-edge))
  (local left-before (left-width))
  (child.type_keys "<C-w>" ">")
  (eq (right-edge) (+ before 1))
  (child.type_keys "<C-w>" "<")
  (eq (right-edge) before)
  (eq (left-width) left-before))

(deftest T "width resize honors a count"
  (split-side-by-side)
  (child.cmd "wincmd l")
  (child.type_keys "5" "<C-w>" "<")
  (eq (left-width) 45))

(deftest T "width resize is a no-op without a vertical split"
  (local cols child.o.columns)
  (child.type_keys "<C-w>" "<")
  (child.type_keys "<C-w>" ">")
  (eq (child.api.nvim_win_get_width 0) cols))

(deftest T "space-w resizes through the same separator-arrow mapping"
  (split-side-by-side)
  (child.cmd "wincmd l")
  (child.type_keys "<Space>" "w" "<")
  (eq (left-width) 49))

(deftest T "space-w passes a count through"
  (split-side-by-side)
  (child.cmd "wincmd l")
  (child.type_keys "5" "<Space>w" "<")
  (eq (left-width) 45))

(fn open-completion []
  "Trigger completion in the child and wait for its menu."
  (child.api.nvim_buf_set_lines 0 0 -1 false ["alphabet alphanumeric" ""])
  (child.type_keys :Gi :alph)
  (eventually child.fn.pumvisible 1 1000)
  (local info (child.fn.complete_info [:selected :items]))
  (eq info.selected -1)
  info.items)

(deftest T "Tab accepts the first suggestion without a selection"
  (local items (open-completion))
  (child.type_keys "<Tab>")
  (eq (child.api.nvim_get_current_line) (. items 1 :word))
  (eq (child.fn.pumvisible) 0))

(each [_ key (ipairs ["<Tab>" "<CR>"])]
  (deftest T (.. key " accepts the highlighted suggestion without inserting extra text")
    (local items (open-completion))
    (child.type_keys "<Down>" "<Down>")
    (eq (. (child.fn.complete_info [:selected]) :selected) 1)
    (child.type_keys key)
    (eq (child.api.nvim_buf_get_lines 0 1 -1 false) [(. items 2 :word)])
    (eq (child.fn.pumvisible) 0)))

(deftest T "Enter starts a new line when the menu has no selection"
  (open-completion)
  (child.type_keys "<CR>")
  (eq (child.api.nvim_buf_get_lines 0 1 -1 false) [:alph ""]))

(deftest T "Enter still splits paired brackets"
  (child.type_keys "i(" "<CR>")
  (eq (child.api.nvim_buf_get_lines 0 0 -1 false) ["(" "" ")"]))

(deftest T "Tab still indents and jumps between snippet fields without a menu"
  (child.type_keys "i" "<Tab>")
  (eq (child.api.nvim_get_current_line) "\t")
  (child.lua_func
    (fn []
      (vim.snippet.expand "$1 + $2")
      nil))
  (eq (child.api.nvim_win_get_cursor 0) [1 1])
  (child.type_keys "<Tab>")
  (eq (child.api.nvim_win_get_cursor 0) [1 4]))

(deftest T "cmdline Ctrl-N and Ctrl-P select from the auto-opened menu"
  (child.type_keys ":" :ech)
  (eq (child.fn.wildmenumode) 1)
  (eq (child.lua_func #(. (vim.fn.cmdcomplete_info) :selected)) -1)
  (child.type_keys "<C-n>")
  (local first (child.lua_func #(. (vim.fn.cmdcomplete_info) :selected)))
  (eq (>= first 0) true)
  (eq (child.fn.wildmenumode) 1)
  (child.type_keys "<C-n>")
  (eq (not= (child.lua_func #(. (vim.fn.cmdcomplete_info) :selected)) first) true)
  (child.type_keys "<C-p>")
  (eq (child.lua_func #(. (vim.fn.cmdcomplete_info) :selected)) first)
  (child.type_keys "<Esc>"))

(deftest T "cmdline Ctrl-P can select backward from an unselected menu"
  (child.type_keys ":" :ech)
  (eq (child.lua_func #(. (vim.fn.cmdcomplete_info) :selected)) -1)
  (child.type_keys "<C-p>")
  (eq (child.lua_func #(>= (. (vim.fn.cmdcomplete_info) :selected) 0)) true)
  (eq (child.fn.wildmenumode) 1)
  (child.type_keys "<Esc>"))

(deftest T "cmdline arrows recall full history past the completion menu"
  (child.type_keys ":" "echo 42" "<CR>")
  (eq (child.fn.histget ":" -1) "echo 42")
  (child.type_keys ":" :ech)
  (eq (child.fn.wildmenumode) 1)
  (child.type_keys "<Up>")
  (eq (child.fn.getcmdline) "echo 42")
  (child.type_keys "<Down>")
  (eq (child.fn.getcmdline) :ech)
  (child.type_keys "<Esc>"))

(deftest T "cmdline Ctrl-K deletes from the cursor through the right edge"
  (child.type_keys ":" "echo abc" "<C-a>" "<Right><Right><Right><Right>")
  (eq (child.fn.getcmdpos) 5)
  (child.type_keys "<C-k>")
  (eq (child.fn.getcmdline) :echo)
  (child.type_keys "<Esc>"))

(deftest T "cmdline ctrl-a/ctrl-e jump to start and end"
  (child.type_keys ":" :echo)
  (child.type_keys "<C-a>")
  (eq (child.fn.getcmdpos) 1)
  (child.type_keys "<C-e>")
  (eq (child.fn.getcmdpos) 5)
  (eq (child.fn.getcmdline) :echo)
  (child.type_keys "<Esc>"))

(deftest T "double Esc clears search highlights"
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines 0 0 -1 false ["foo bar foo" :baz])
      (set vim.o.hlsearch true)))
  (child.type_keys "/foo<CR>")
  (eq child.v.hlsearch 1)
  (child.type_keys "<Esc><Esc>")
  (eq child.v.hlsearch 0))

(deftest T "marks survive: m is not remapped"
  (eq (child.fn.maparg "m" "n") ""))

(deftest T "vim grammar survives: ge and native brackets stay stock"
  (eq (child.fn.maparg :ge "n") "")
  (eq (child.lua_func #(not= (vim.fn.maparg "]b" "n") "")) true)
  (eq (child.lua_func #(not= (vim.fn.maparg "[b" "n") "")) true))

(deftest T "Space Space is unmapped and Space b opens the buffer picker"
  (eq (child.fn.maparg "<Leader><Space>" "n") "")
  (eq (child.lua_func #(. (vim.fn.maparg "<Leader>b" "n" false true) :desc))
    "Open buffer picker"))

T
