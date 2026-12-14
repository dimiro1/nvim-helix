;; Mirror Normal's background to terminal chrome. OSC 111 restores the
;; terminal default on suspend, exit, disable or a transparent colorscheme.
(import-macros {: augroup} :fnl.config.macros)
(local osc-reset "\027]111\027\\")
(var applied false)

(fn osc-set [bg]
  "Encode an RGB background as an OSC 11 sequence, or return nil for transparency."
  (when bg (string.format "\027]11;#%06x\027\\" bg)))

(fn background []
  "Read the resolved Normal background color from the current colorscheme."
  (. (vim.api.nvim_get_hl 0 {:name :Normal :link false}) :bg))

(fn tui-attached? []
  "Check whether an attached terminal UI owns stdout."
  ;; Under --embed stdout carries RPC. Headless runs can also inherit a
  ;; terminal without receiving UILeave, so only write for a real TUI.
  (accumulate [attached false _ ui (ipairs (vim.api.nvim_list_uis))]
    (or attached ui.stdout_tty)))

(fn write [seq]
  "Send a control sequence to the terminal without returning a file handle."
  (io.stdout:write seq)
  nil)

(fn report []
  "Apply the current background to the terminal and remember whether it needs restoring."
  (when (tui-attached?)
    (local seq (or (osc-set (background)) osc-reset))
    (write seq)
    (set applied (not= seq osc-reset))
    seq))

(fn reset []
  "Restore the terminal default once if a background was previously applied."
  ;; UILeave fires after detachment, when tui-attached? is already false.
  (when applied
    (set applied false)
    (write osc-reset)
    osc-reset))

(var active nil)
(fn enabled []
  "Return whether background synchronization is enabled."
  (= active true))
(fn sync []
  "Update the terminal background only while synchronization is enabled."
  (when active (report)))

(fn enable []
  "Follow colorscheme and UI changes and sync immediately if startup has finished."
  (when (not active)
    (augroup :config.termbg
      (autocmd [:UIEnter :ColorScheme :VimResume] {} [] (report))
      (autocmd [:UILeave :VimSuspend] {} [] (reset)))
    (set active true)
    ;; UIEnter handles startup even if the TUI is already listed in init.lua.
    (when (= vim.v.vim_did_enter 1) (report))))

(fn disable []
  "Remove the synchronization hooks and restore the terminal default."
  (when active
    (vim.api.nvim_del_augroup_by_name :config.termbg)
    (reset))
  (set active false))

(fn toggle []
  "Switch terminal background synchronization on or off."
  (if active (disable) (enable)))

(fn setup []
  "Register the toggle and enable synchronization unless the user already chose a setting."
  (vim.api.nvim_create_user_command :TermBackgroundToggle toggle
    {:desc "Toggle terminal background sync with the colorscheme"})
  (when (= active nil) (enable)))

{:osc_set osc-set :osc_reset osc-reset : background : write : sync : reset
 : setup : enabled : enable : disable : toggle}
