;; Give one split a temporary tab and restore its view in the original layout.
(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)

(fn announce [tab zoomed]
  "Publish the tab ID and its new zoom state to WindowZoom listeners."
  (api.nvim_exec_autocmds :User {:pattern :WindowZoom :modeline false
                               :data {: tab : zoomed}}))

(fn tiled? [win]
  "Check whether a window belongs to the split layout."
  (= "" (. (api.nvim_win_get_config win) :relative)))

(fn zoom? [tab]
  "Check whether the given tab or the current one holds a zoomed window."
  (not= nil (. vim.t (or tab 0) :zoom_origin)))

(fn restore-view [win origin]
  "Carry the zoomed buffer, cursor and scroll position back to its original window."
  (local view (api.nvim_win_call win vim.fn.winsaveview))
  (api.nvim_win_set_buf origin (api.nvim_win_get_buf win))
  (api.nvim_win_call origin (fn [] (vim.fn.winrestview view))))

(fn unzoom [tab]
  "Leave the zoom tab and restore its view if the original window still exists."
  (local origin (. vim.t tab :zoom_origin))
  (local win (api.nvim_tabpage_get_win tab))
  (local alive (api.nvim_win_is_valid origin))
  (when (and alive (tiled? win)) (restore-view win origin))
  (if (= 1 (length (api.nvim_list_tabpages)))
      ;; The original layout was closed. Keep the last tab as a normal tab.
      (tset vim.t tab :zoom_origin nil)
      (do
        (when (and alive (= tab (api.nvim_get_current_tabpage)))
          (api.nvim_set_current_win origin))
        (vim.cmd.tabclose (api.nvim_tabpage_get_number tab))))
  ;; The statusline uses the tab ID even after the tab has closed.
  (announce tab false))

(fn toggle []
  "Zoom a split in its own tab or return to its original layout."
  (if (zoom?)
      (unzoom (api.nvim_get_current_tabpage))
      (let [win (api.nvim_get_current_win)]
        (when (and (tiled? win)
                   (> (length (vim.tbl_filter tiled? (api.nvim_tabpage_list_wins 0))) 1))
          (vim.cmd "tab split")
          (set vim.t.zoom_origin win)
          (announce (api.nvim_get_current_tabpage) true)))))

(fn unzoom-all []
  "Restore all zoomed layouts before writing a workspace session."
  (each [_ tab (ipairs (api.nvim_list_tabpages))]
    (when (and (api.nvim_tabpage_is_valid tab) (zoom? tab))
      (unzoom tab))))

(fn setup []
  "Register :Zoom and its workspace save hook."
  (api.nvim_create_user_command :Zoom toggle {:desc "Zoom window (toggle)"})
  ;; A session would restore a zoom as an extra tab without its origin.
  (augroup :config.zoom
    (autocmd :User {:pattern :WorkspaceSave} [] (unzoom-all))))

{: setup : toggle :is_zoom zoom? :unzoom_all unzoom-all}
