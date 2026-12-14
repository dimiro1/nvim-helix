;; Check which terminal background sequences Neovim sends as UIs and themes change.
(local termbg (require :config.termbg))
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))

(tset T "osc_set renders an OSC 11 set-background sequence"
  (fn []
    (eq (termbg.osc_set 0x292522) "\27]11;#292522\27\\")))

(tset T "osc_set zero-pads to six hex digits"
  (fn []
    (eq (termbg.osc_set 0x000001) "\27]11;#000001\27\\")))

(tset T "osc_set is nil without a color"
  (fn []
    (eq (termbg.osc_set nil) nil)))

(tset T "osc_reset is OSC 111"
  (fn []
    (eq termbg.osc_reset "\27]111\27\\")))

(tset T "the active colorscheme defines a background to report"
  (fn []
    (eq (child.lua_func #(not= ((. (require :config.termbg) :background)) nil)) true)))

(tset T "background reads Normal guibg"
  (fn []
    (eq (child.lua_func #((. (require :config.termbg) :background)))
        (. (child.api.nvim_get_hl 0 {:name :Normal :link false}) :bg))))

(tset T "autocmds report on attach/scheme change/resume, reset on leave/suspend"
  (fn []
    (local events
      (collect [_ au (ipairs (child.api.nvim_get_autocmds {:group :config.termbg}))]
        au.event true))
    (eq events {:UIEnter true :ColorScheme true :VimResume true :UILeave true :VimSuspend true})))

(fn capture [attached action]
  "Intercept writes in the child so OSC sequences cannot reach MiniTest's RPC channel."
  (child.lua_func
    (fn [tty]
      (local captured [])
      (local uis vim.api.nvim_list_uis)
      (local stdout io.stdout)
      (fn detach []
        "Restore the embedded child's empty list of UIs."
        (set vim.api.nvim_list_uis uis))
      (fn finish []
        "Restore stdout and return the recorded writes."
        (detach)
        (set io.stdout stdout)
        captured)
      (when tty (set vim.api.nvim_list_uis (fn [] [{:stdout_tty true}])))
      (set io.stdout {:write (fn [_ seq] (table.insert captured seq))})
      (set _G.tty {: captured : detach : finish :bg (require :config.termbg)}))
    attached)
  (local (ok result) (pcall child.lua_func action))
  (local captured (child.lua_func #(_G.tty.finish)))
  (assert ok result)
  (values result captured))

(tset T ":TermBackgroundToggle restores the terminal and re-enables sync immediately"
  (fn []
    (local (result captured)
      (capture true
        (fn []
          (local {: bg : captured} _G.tty)
          (local expected (bg.osc_set (bg.background)))
          (bg.sync)
          (vim.cmd.TermBackgroundToggle)
          (local off (and (not (bg.enabled)) (= (vim.fn.exists "#config.termbg") 0)))
          (bg.disable)
          (bg.setup)
          (bg.sync)
          (local stayed-off (and (not (bg.enabled)) (= (length captured) 2)))
          (vim.cmd.TermBackgroundToggle)
          (bg.enable)
          (local count (length (vim.api.nvim_get_autocmds {:group :config.termbg})))
          (vim.api.nvim_exec_autocmds :ColorScheme {:group :config.termbg})
          (bg.disable)
          {: off : stayed-off : count : expected})))
    (eq [result.off result.stayed-off result.count] [true true 5])
    (eq captured [result.expected termbg.osc_reset result.expected result.expected termbg.osc_reset])))

(tset T "toggling without a tty never writes to the RPC channel"
  (fn []
    (local (enabled writes)
      (capture false
        (fn []
          (vim.cmd.TermBackgroundToggle)
          (vim.cmd.TermBackgroundToggle)
          (_G.tty.bg.enabled))))
    (eq [enabled (length writes)] [true 0])))

(tset T "sync and reset are no-ops without a tty UI"
  (fn []
    (child.lua_func
      (fn []
        (local bg (require :config.termbg))
        (assert (= (bg.sync) nil))
        (assert (= (bg.reset) nil))))))

(tset T "sync writes the scheme background once a tty UI is attached"
  (fn []
    (local (result captured)
      (capture true
        (fn []
          (local bg _G.tty.bg)
          {:returned (bg.sync) :expected (bg.osc_set (bg.background))})))
    (eq result.returned result.expected)
    (eq captured [result.expected])))

(tset T "sync falls back to OSC 111 when the scheme has no background"
  (fn []
    (local (result captured)
      (capture true
        (fn []
          (vim.api.nvim_set_hl 0 :Normal {})
          (local returned (_G.tty.bg.sync))
          {: returned :settled (= (_G.tty.bg.reset) nil)})))
    (eq result.returned termbg.osc_reset)
    (eq captured [termbg.osc_reset])
    (eq result.settled true)))

(tset T "reset still writes OSC 111 on exit, after the UI is gone"
  (fn []
    (local (result captured)
      (capture true
        (fn []
          (local bg _G.tty.bg)
          (bg.sync)
          (_G.tty.detach)
          (local returned (bg.reset))
          {: returned :settled (= (bg.reset) nil)})))
    (eq result.returned termbg.osc_reset)
    (eq (. captured 2) termbg.osc_reset)
    (eq result.settled true)))

(tset T "a colorscheme switch re-reports the new background"
  (fn []
    (local (expected captured)
      (capture true
        (fn []
          (vim.cmd.colorscheme "rose-pine")
          (_G.tty.bg.osc_set (_G.tty.bg.background)))))
    (eq (>= (length captured) 1) true)
    (eq (. captured (length captured)) expected)))

T
