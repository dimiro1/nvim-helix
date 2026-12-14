;; Actions that depend on the editor state at the time of the keypress.
(import-macros {: lazy-call} :fnl.config.macros)

(fn move-text [direction]
  "Build a mapping that moves the current line or visual selection in the given direction."
  (fn []
    (local move (require :mini.move))
    (if (= (vim.fn.mode) :n)
        (move.move_line direction)
        (move.move_selection direction))))

(fn pair-textobject [kind id]
  "Select a custom pair, preserving the operator count and any forced motion type."
  (fn []
    (local opts {:n_times vim.v.count1})
    (local mode (vim.fn.mode 1))
    (when (= (mode:sub 1 2) :no)
      (local forced (mode:sub 3))
      (set opts.operator_pending true)
      (set opts.vis_mode (if (= forced "") :v forced)))
    ((. (require :mini.ai) :select_textobject) kind id opts)))

(fn width-resize-cmd [key has-right count]
  "Keep the original Lua entry point for callers that inspect the resize command."
  ((. (require :config.windows) :width_resize_cmd) key has-right count))

(fn resize-width [key]
  "Read the count and window layout only when the resize key is pressed."
  (lazy-call :config.windows :resize_width key))

(fn window-number [index]
  "Resolve a numbered split in the active tab at keypress time."
  (lazy-call :config.windows :focus index))

(fn selected []
  "Return the selected completion index or -1 when nothing is highlighted."
  (. (vim.fn.complete_info [:selected]) :selected))

(fn tab []
  "Accept the selected or first suggestion, jump to a snippet field or insert a tab."
  (if (= 1 (vim.fn.pumvisible))
      (if (= -1 (selected)) "<C-n><C-y>" "<C-y>")
      (vim.snippet.active {:direction 1}) "<Cmd>lua vim.snippet.jump(1)<CR>"
      "<Tab>"))

(fn enter []
  "Accept an explicitly selected completion or delegate the newline to mini.pairs."
  (if (and (= 1 (vim.fn.pumvisible)) (>= (selected) 0))
      (vim.keycode "<C-y>")
      ((. (require :mini.pairs) :cr))))

(fn cmdline-keys [menu plain]
  "Choose the mapping sequence at keypress time based on whether the completion menu is open."
  (fn [] (if (= 1 (vim.fn.wildmenumode)) menu plain)))

(fn delete-to-end []
  "Delete the command line from the cursor onward and return no additional keys."
  (vim.fn.setcmdline (string.sub (vim.fn.getcmdline) 1 (- (vim.fn.getcmdpos) 1)))
  "")

{:move_text move-text :pair_textobject pair-textobject
 :width_resize_cmd width-resize-cmd :resize_width resize-width :window_number window-number
 : tab : enter :cmdline_keys cmdline-keys :delete_to_end delete-to-end}
