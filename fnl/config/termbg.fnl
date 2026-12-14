;; Mirror Normal's background to terminal chrome. OSC 111 restores the
;; terminal default on suspend, exit, disable or a transparent colorscheme.
(import-macros {: augroup} :fnl.config.macros)
(local osc-reset "\027]111\027\\")
(var applied false)

(fn osc-set [bg]
  (when bg (string.format "\027]11;#%06x\027\\" bg)))

(fn background []
  (. (vim.api.nvim_get_hl 0 {:name :Normal :link false}) :bg))

;; Under --embed stdout carries RPC. Headless runs can also inherit a
;; terminal without receiving UILeave, so only write for a real TUI.
(fn tui-attached? []
  (accumulate [attached false _ ui (ipairs (vim.api.nvim_list_uis))]
    (or attached ui.stdout_tty)))

(fn write [seq]
  (io.stdout:write seq)
  nil)

(fn report []
  (when (tui-attached?)
    (local seq (or (osc-set (background)) osc-reset))
    (write seq)
    (set applied (not= seq osc-reset))
    seq))

;; UILeave fires after detachment. Undo only a sync we actually wrote.
(fn reset []
  (when applied
    (set applied false)
    (write osc-reset)
    osc-reset))

(var active nil)
(fn enabled [] (= active true))
(fn sync [] (when active (report)))

(fn enable []
  (when (not active)
    (augroup :config.termbg
      (autocmd [:UIEnter :ColorScheme :VimResume] {} [] (report))
      (autocmd [:UILeave :VimSuspend] {} [] (reset)))
    (set active true)
    ;; UIEnter handles startup even if the TUI is already listed in init.lua.
    (when (= vim.v.vim_did_enter 1) (report))))

(fn disable []
  (when active
    (vim.api.nvim_del_augroup_by_name :config.termbg)
    (reset))
  (set active false))

(fn toggle [] (if active (disable) (enable)))

(fn setup []
  (vim.api.nvim_create_user_command :TermBackgroundToggle toggle
    {:desc "Toggle terminal background sync with the colorscheme"})
  (when (= active nil) (enable)))

{:osc_set osc-set :osc_reset osc-reset : background : write : sync : reset
 : setup : enabled : enable : disable : toggle}
