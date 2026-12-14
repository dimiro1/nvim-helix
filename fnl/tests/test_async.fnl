;; Exercise real subprocess output, failure and cancellation on the main loop.
(local test (require :mini.test))
(local async (require :config.async))
(local T (test.new_set))
(local eq test.expect.equality)

(tset T "system yields and resumes on the main loop with both output streams"
  (fn []
    (local task
      (vim.async.run
        (fn []
          (local out (assert (async.system [:sh "-c" "printf result; printf warning >&2; exit 7"])))
          [out.code out.stdout out.stderr (vim.in_fast_event)])))
    (eq (task:completed) false)
    (eq (task:wait 5000) [7 "result" "warning" false])))

(tset T "launch failures are distinct from nonzero exit codes"
  (fn []
    (local (out err) (: (vim.async.run async.system [(vim.fn.tempname)]) :wait 5000))
    (eq out nil)
    (eq (type err) :string)
    (local wt (require :config.worktrunk))
    (local (available wt-err) (: (vim.async.run #(wt.check (vim.fn.tempname))) :wait 5000))
    (eq available nil)
    (eq (vim.startswith wt-err "cannot start Worktrunk:") true)))

(tset T "checked commands report stderr or fall back to exit status"
  (fn []
    (fn failure [script]
      "Return the diagnostic from a failed shell command."
      (local (ok err) (: (vim.async.run async.checked [:sh "-c" script]) :pwait 5000))
      (eq ok false)
      err)
    (eq (failure "echo unavailable >&2; exit 1") "sh: unavailable")
    (eq (failure "exit 2") "sh: exit status 2")))

(tset T "an accepted empty result still exposes the exit code and both streams"
  (fn []
    (fn lookup []
      "Treat exit code 1 as an empty lookup and return the process details."
      (local result (async.checked [:sh "-c" "printf note >&2; exit 1"] {} 1))
      [result.code result.stdout result.stderr])
    (eq (: (vim.async.run lookup) :wait 5000) [1 "" "note"])))

(tset T "command trims text in the requested directory without changing the editor cwd"
  (fn []
    (local cwd (vim.uv.cwd))
    (local dir (.. (vim.fn.tempname) " with spaces"))
    (vim.fn.mkdir dir :p)
    (local task (vim.async.run #(async.command [:pwd "-P"] dir)))
    (eq (task:wait 5000) (vim.uv.fs_realpath dir))
    (eq (vim.uv.cwd) cwd)))

(tset T "closing the task interrupts its pending process"
  (fn []
    (local task (vim.async.run async.system [:sleep "10"]))
    (task:close)
    (local (ok err) (task:pwait 5000))
    (eq ok false)
    (eq err :closed)))

T
