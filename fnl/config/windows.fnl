;; Navigate and resize ordinary splits using the current tab's layout.
(fn width-resize-cmd [key has-right count]
  "Build a resize command that moves the separator left for < or right for >."
  ;; Growing the rightmost window moves its left border, reversing the direction.
  (local grow (= (= key ">") has-right))
  (string.format "vertical resize %s%d" (if grow "+" "-") count))

(fn resize-width [key count]
  "Move the nearest vertical separator left or right by the given count or the current Vim count."
  (local has-right (not= (vim.fn.winnr :l) (vim.fn.winnr)))
  (vim.cmd (width-resize-cmd key has-right (or count vim.v.count1))))

(fn before? [a b]
  "Compare windows top to bottom, then left to right within a row."
  (local [row-a col-a] (vim.api.nvim_win_get_position a))
  (local [row-b col-b] (vim.api.nvim_win_get_position b))
  (if (= row-a row-b) (< col-a col-b) (< row-a row-b)))

(fn focus [index]
  "Focus a split in screen order in the current tab, skipping floats and missing positions."
  (local windows (icollect [_ win (ipairs (vim.api.nvim_tabpage_list_wins 0))]
                   (when (= "" (. (vim.api.nvim_win_get_config win) :relative)) win)))
  (table.sort windows before?)
  (when (. windows index) (vim.api.nvim_set_current_win (. windows index))))

{: focus :resize_width resize-width :width_resize_cmd width-resize-cmd}
