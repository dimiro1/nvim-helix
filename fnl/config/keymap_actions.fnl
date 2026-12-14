;; Actions that depend on the editor state at the time of the keypress.
(fn move-text [direction]
  (fn []
    (local move (require :mini.move))
    (if (= (vim.fn.mode) :n)
        (move.move_line direction)
        (move.move_selection direction))))

;; Keep Vim's stock i/a objects. For the two custom pairs, forward the
;; count and any forced motion type typed after the operator (v, V, Ctrl-v).
(fn pair-textobject [kind id]
  (fn []
    (local opts {:n_times vim.v.count1})
    (local mode (vim.fn.mode 1))
    (when (= (mode:sub 1 2) :no)
      (local forced (mode:sub 3))
      (set opts.operator_pending true)
      (set opts.vis_mode (if (= forced "") :v forced)))
    ((. (require :mini.ai) :select_textobject) kind id opts)))

;; Treat < and > as arrows for the separator. Growing the rightmost window
;; moves its left border, so the resize direction reverses there.
(fn width-resize-cmd [key has-right count]
  (local grow (= (= key ">") has-right))
  (string.format "vertical resize %s%d" (if grow "+" "-") count))

(fn resize-width [key]
  (fn []
    (local has-right (not= (vim.fn.winnr :l) (vim.fn.winnr)))
    (vim.cmd (width-resize-cmd key has-right vim.v.count1))))

(fn before? [a b]
  (local [row-a col-a] (vim.api.nvim_win_get_position a))
  (local [row-b col-b] (vim.api.nvim_win_get_position b))
  (if (= row-a row-b) (< col-a col-b) (< row-a row-b)))

;; Recompute reading order in the current tab each time. Ignore floats.
(fn window-number [index]
  (fn []
    (local windows (icollect [_ win (ipairs (vim.api.nvim_tabpage_list_wins 0))]
                     (when (= "" (. (vim.api.nvim_win_get_config win) :relative)) win)))
    (table.sort windows before?)
    (when (. windows index) (vim.api.nvim_set_current_win (. windows index)))))

;; Only Tab opts into the first suggestion when nothing is highlighted.
(fn selected [] (. (vim.fn.complete_info [:selected]) :selected))

(fn tab []
  (if (= 1 (vim.fn.pumvisible))
      (if (= -1 (selected)) "<C-n><C-y>" "<C-y>")
      (vim.snippet.active {:direction 1}) "<Cmd>lua vim.snippet.jump(1)<CR>"
      "<Tab>"))

(fn enter []
  (if (and (= 1 (vim.fn.pumvisible)) (>= (selected) 0))
      (vim.keycode "<C-y>")
      ((. (require :mini.pairs) :cr))))

;; Ctrl-z invokes wildcharm inside a mapping. For history and cursor
;; movement, dismiss the completion menu with Ctrl-e first.
(fn cmdline-keys [menu plain]
  (fn [] (if (= 1 (vim.fn.wildmenumode)) menu plain)))

(fn delete-to-end []
  (vim.fn.setcmdline (string.sub (vim.fn.getcmdline) 1 (- (vim.fn.getcmdpos) 1)))
  "")

{:move_text move-text :pair_textobject pair-textobject
 :width_resize_cmd width-resize-cmd :resize_width resize-width :window_number window-number
 : tab : enter :cmdline_keys cmdline-keys :delete_to_end delete-to-end}
