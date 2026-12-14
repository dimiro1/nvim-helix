(import-macros {: augroup} :fnl.config.macros)

(fn statusline [line paint update-branch zoomed-tabs]
  "Update cached branch, progress and zoom state and redraw when those values change."
  (augroup :config.statusline.modes
    (autocmd :ColorScheme {} [] (paint)))
  (augroup :config.statusline
    (autocmd [:BufEnter :FocusGained :DirChanged] {} [ev]
      (update-branch ev.buf)))
  (augroup :config.statusline.redraw
    (autocmd :LspProgress {} [ev]
      (line.track_progress ev.data)
      (vim.cmd.redrawstatus))
    (autocmd :LspDetach {} [ev]
      (line.forget_client ev.data.client_id)
      (vim.cmd.redrawstatus))
    (autocmd :User {:pattern :MiniDiffUpdated :command :redrawstatus})
    (autocmd :User {:pattern :WindowZoom} [ev]
      (tset zoomed-tabs ev.data.tab (or ev.data.zoomed nil))
      (vim.cmd.redrawstatus))))

{: statusline}
