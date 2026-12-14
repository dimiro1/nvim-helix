;; Let :KillPort identify listeners and ask before stopping a process.
(import-macros {: async-fn : defcommand} :fnl.config.macros)
(local async (require :config.async))

(fn parse-pids [lines]
  "Return each listening PID once, even when lsof reports several sockets for it."
  (local seen {})
  (icollect [_ line (ipairs lines)]
    (let [pid (tonumber (line:match "^%s*(%d+)%s*$"))]
      (when (and pid (not (. seen pid)))
        (tset seen pid true)
        pid))))

(fn format [proc]
  "Show the executable name and PID in both the picker and the confirmation prompt."
  (string.format "%s (PID %d)" proc.name proc.pid))

(async-fn processes-on-port [port parser]
  "Resolve each listening PID once, using ? if the process exits before ps runs."
  (let [sockets (async.checked [:lsof "-nP" (.. "-iTCP:" port) "-sTCP:LISTEN" "-t"] {} 1)
        pids ((or parser parse-pids) (vim.split sockets.stdout "\n"))]
    (icollect [_ pid (ipairs pids)]
      (let [proc (async.checked [:ps "-p" (tostring pid) "-o" "comm="] {} 1)
            name (proc.stdout:gsub "%s+$" "")]
        {: pid :name (if (= name "") "?" (vim.fs.basename name))}))))

(fn confirm [label]
  "Ask before stopping a listener. Pressing Enter declines by default."
  (= 1 (vim.fn.confirm (.. "Kill " label "?") "&Yes\n&No" 2)))

(fn confirm-and-kill [proc port]
  "Stop the selected listener only after confirmation and report the outcome."
  (local label (format proc))
  (when (confirm label)
    (if (vim.uv.kill proc.pid :sigkill)
        (vim.notify (string.format "killed %s on port %d" label port))
        (vim.notify (.. "failed to kill " label) vim.log.levels.ERROR))))

(fn choose-listener [port procs]
  "Report an unused port, confirm a single listener or offer a choice of processes."
  (case (length procs)
    0 (vim.notify (string.format "no process listening on port %d" port) vim.log.levels.WARN)
    1 (confirm-and-kill (. procs 1) port)
    _ (vim.ui.select procs {:prompt (string.format "port %d> " port)
                            :format_item format}
        (fn [choice] (when choice (confirm-and-kill choice port))))))

(fn parse-port [raw]
  "Return a TCP port from 1 through 65535 or nil and a diagnostic."
  (local n (tonumber raw))
  (if (and n (= 0 (% n 1)) (<= 1 n 65535))
      n
      (values nil (.. "invalid port: " (tostring raw)))))

(local processes {:parse_pids parse-pids : format :processes_on_port processes-on-port : confirm})

(defcommand KillPort
  "Kill the process listening on a TCP port"
  [port {:parse parse-port :prompt "Kill port: "}]
  (local lookup (processes.processes_on_port port))
  (lookup:on_complete
    (fn [err procs]
      (if err (vim.notify (tostring err) vim.log.levels.ERROR)
          (choose-listener port procs))))
  lookup)

(doto processes
  (tset :setup KillPort.setup)
  (tset :kill KillPort.run))
