;; Give the shell, Worktrunk prompts and command output the same window geometry.
(fn open [buf]
  "Show a buffer in a centered floating window and return the window ID."
  (let [height (math.floor (* vim.o.lines 0.8))
        width (math.floor (* vim.o.columns 0.8))]
    (vim.api.nvim_open_win buf true
      {:relative :editor
       :row (math.max (- (math.floor (/ (- vim.o.lines height) 2)) 1) 0)
       :col (math.floor (/ (- vim.o.columns width) 2))
       : width : height :border :single})))

{: open}
