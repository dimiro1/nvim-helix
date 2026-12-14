;; Run cancellable subprocesses from Neovim tasks without blocking the editor.
(fn system [argv opts]
  "Yield until the process exits, preserving both output streams. Launch errors return nil and a message."
  (var result nil)
  (local (ok err)
    (vim.async.pawait
      (fn [done]
        ;; Return the process for cancellation and resume the task on Neovim's main loop.
        (vim.system argv opts (fn [out] (set result out) (vim.schedule done))))))
  (if ok result (values nil (tostring err))))

(fn checked [argv opts empty-status]
  "Return the process result or raise a diagnostic. Optionally accept a status for empty results."
  (local (out launch-err) (system argv opts))
  (when (not out) (error launch-err 0))
  (when (or (not= out.signal 0) (and (not= out.code 0) (not= out.code empty-status)))
    (local err (vim.trim (or out.stderr "")))
    (local detail (if (not= err "") err
                      (not= out.signal 0) (.. "signal " out.signal)
                      (.. "exit status " out.code)))
    (error (.. (. argv 1) ": " detail) 0))
  out)

(fn command [argv cwd]
  "Run a checked text command inside the current task and return trimmed stdout."
  (local out (checked argv {: cwd :text true}))
  (vim.trim (or out.stdout "")))

{: system : checked : command}
