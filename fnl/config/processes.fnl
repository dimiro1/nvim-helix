(import-macros {: defcommand} :fnl.config.macros)

;; lsof prints one PID per socket. Keep a dual-stack listener only once.
(fn parse-pids [lines]
  (local seen {})
  (icollect [_ line (ipairs lines)]
    (let [pid (tonumber (line:match "^%s*(%d+)%s*$"))]
      (when (and pid (not (. seen pid)))
        (tset seen pid true)
        pid))))

(fn format [proc]
  (string.format "%s (PID %d)" proc.name proc.pid))

(fn processes-on-port [port]
  ((. (require :config.workflows) :listeners) port parse-pids))

;; Plain Enter declines. Only a confirmed listener can receive SIGKILL.
(fn confirm [label]
  (= 1 (vim.fn.confirm (.. "Kill " label "?") "&Yes\n&No" 2)))

(fn confirm-and-kill [proc port]
  (local label (format proc))
  (when (confirm label)
    (if (vim.uv.kill proc.pid :sigkill)
        (vim.notify (string.format "killed %s on port %d" label port))
        (vim.notify (.. "failed to kill " label) vim.log.levels.ERROR))))

(fn choose-listener [port procs]
  (case (length procs)
    0 (vim.notify (string.format "no process listening on port %d" port) vim.log.levels.WARN)
    1 (confirm-and-kill (. procs 1) port)
    _ (vim.ui.select procs {:prompt (string.format "port %d> " port)
                            :format_item format}
        (fn [choice] (when choice (confirm-and-kill choice port))))))

(fn parse-port [raw]
  (local n (tonumber raw))
  (if (and n (= 0 (% n 1)) (<= 1 n 65535))
      n
      (values nil (.. "invalid port: " (tostring raw)))))

(defcommand KillPort
  "Kill the process listening on a TCP port"
  [port {:parse parse-port :prompt "Kill port: "}]
  (local lookup (processes-on-port port))
  (lookup:on_complete
    (fn [err procs]
      (if err (vim.notify (tostring err) vim.log.levels.ERROR)
          (choose-listener port procs))))
  lookup)

{:setup KillPort.setup :kill KillPort.run
 :parse_pids parse-pids : format :processes_on_port processes-on-port : confirm}
