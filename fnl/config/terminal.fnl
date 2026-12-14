;; One reusable terminal buffer in a centered floating window.
(import-macros {: augroup} :fnl.config.macros)
(local state {})

(fn keys [buf]
  "Forward Ctrl-o to the terminal program in this buffer and resume terminal input."
  (vim.keymap.set :n "<C-o>"
    (fn []
      (vim.api.nvim_chan_send (. vim.bo buf :channel) "\015")
      (vim.cmd.startinsert))
    {:buffer buf :desc "Send Ctrl-o to the terminal"}))

(fn setup []
  "Install terminal-local mappings whenever a terminal buffer opens."
  (augroup :config.terminal
    (autocmd :TermOpen {} [ev] (keys ev.buf))))

(fn open [buf]
  "Show a buffer in a centered floating window and return the window ID."
  (let [height (math.floor (* vim.o.lines 0.8))
        width (math.floor (* vim.o.columns 0.8))]
    (vim.api.nvim_open_win buf true
      {:relative :editor
       :row (math.max (- (math.floor (/ (- vim.o.lines height) 2)) 1) 0)
       :col (math.floor (/ (- vim.o.columns width) 2))
       : width : height :border :single})))

(fn toggle []
  "Hide or reopen the floating shell, reusing its buffer while it exists."
  (if (and state.win (vim.api.nvim_win_is_valid state.win))
      (do
        (vim.api.nvim_win_close state.win true)
        (set state.win nil))
      (do
        (when (or (not state.buf) (not (vim.api.nvim_buf_is_valid state.buf)))
          (set state.buf (vim.api.nvim_create_buf false true)))
        (set state.win (open state.buf))
        (when (not= (. vim.bo state.buf :buftype) :terminal)
          (vim.fn.jobstart vim.o.shell {:term true}))
        (vim.cmd.startinsert)))
  nil)

{: setup : toggle : open : keys : state}
