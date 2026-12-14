;; Actions that depend on the editor state at the time of the keypress.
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
  "Build a resize command that moves the separator left for < or right for >."
  ;; Growing the rightmost window moves its left border, reversing the direction.
  (local grow (= (= key ">") has-right))
  (string.format "vertical resize %s%d" (if grow "+" "-") count))

(fn resize-width [key]
  "Build a mapping that moves the nearest vertical separator by the current count."
  (fn []
    (local has-right (not= (vim.fn.winnr :l) (vim.fn.winnr)))
    (vim.cmd (width-resize-cmd key has-right vim.v.count1))))

(fn before? [a b]
  "Compare windows top to bottom, then left to right within a row."
  (local [row-a col-a] (vim.api.nvim_win_get_position a))
  (local [row-b col-b] (vim.api.nvim_win_get_position b))
  (if (= row-a row-b) (< col-a col-b) (< row-a row-b)))

(fn window-number [index]
  "Build a mapping that focuses a numbered split in the current layout, ignoring floats."
  (fn []
    (local windows (icollect [_ win (ipairs (vim.api.nvim_tabpage_list_wins 0))]
                     (when (= "" (. (vim.api.nvim_win_get_config win) :relative)) win)))
    (table.sort windows before?)
    (when (. windows index) (vim.api.nvim_set_current_win (. windows index)))))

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
