;; Verify that :KillPort identifies the right listener and respects confirmation.
(local test (require :mini.test))
(local T (test.new_set))
(local eq test.expect.equality)
(local processes (require :config.processes))
(local parse (test.new_set))
(set T.parse_pids parse)

(tset parse "reads pids, skipping blanks and noise"
  (fn []
    (eq (processes.parse_pids ["123" "" "  456 " "lsof: warning" "78a"]) [123 456])))

(tset parse "dedups a process listening on several sockets"
  (fn []
    (eq (processes.parse_pids ["321" "321" "99"]) [321 99])))

(tset parse "handles empty input"
  (fn []
    (eq (processes.parse_pids []) [])))

(local labels (test.new_set))
(set T.format labels)

(tset labels "labels a process by name and pid"
  (fn []
    (eq (processes.format {:pid 4242 :name :node}) "node (PID 4242)")))

(local (live child) (dofile "tests/helpers/editor.lua"))
(tset T "in a live instance" live)

(fn free-port []
  "Ask the OS for an unused loopback port and release the probe."
  (local probe (assert (vim.uv.new_tcp)))
  (probe:bind "127.0.0.1" 0)
  (local port (. (probe:getsockname) :port))
  (probe:close)
  port)

(fn start-listener [port]
  "Start a disposable Neovim listener and allow signals only to that job."
  (local api (require :config.processes))
  (local job (vim.fn.jobstart [vim.v.progpath "--clean" "--headless" "--listen"
                               (.. "127.0.0.1:" port)]))
  (assert (> job 0))
  (local pid (vim.fn.jobpid job))
  (local lookup api.processes_on_port)
  (fn listeners []
    "Read actual listeners even when a test replaces the public lookup."
    (: (lookup port) :wait 5000))
  (fn ready? []
    "Require the test job to be the only listener on this port."
    (local procs (listeners))
    (and (= (length procs) 1) (= (. procs 1 :pid) pid)))
  (when (not (vim.wait 10000 ready? 100))
    (vim.fn.jobstop job)
    (error "Test listener did not start"))
  (local signal vim.uv.kill)
  (set vim.uv.kill
    (fn [target sig]
      (assert (and (= target pid) (= (. (vim.fn.jobwait [job] 0) 1) -1)))
      (signal target sig)))
  (local notices [])
  (set vim.notify (fn [msg] (table.insert notices msg)))
  (fn gone? []
    "Wait for the listener to disappear after confirmation."
    (vim.wait 10000 #(= (length (listeners)) 0) 100))
  (fn stop []
    "Restore the child and clean up the listener even after a declined prompt."
    (set vim.uv.kill signal)
    (set api.processes_on_port lookup)
    (vim.fn.jobstop job))
  (set _G.listener {: api : job : port : pid : listeners : notices :gone gone? : stop}))

(fn with-listener [action]
  "Run one confirmation scenario with a fresh listener."
  (child.lua_func start-listener (child.lua_func free-port))
  (local (ok result) (pcall child.lua_func action))
  (child.lua_func #(_G.listener.stop))
  (assert ok result)
  result)

(tset live ":KillPort command is registered"
  (fn []
    (local command
      (child.lua_func
        (fn []
          ((. (require :config.processes) :setup))
          (local cmd (. (vim.api.nvim_get_commands {}) :KillPort))
          (assert cmd)
          {:nargs cmd.nargs :desc cmd.desc})))
    (eq command {:nargs "?" :desc "Kill the process listening on a TCP port"})))

(tset live "typed, prompted and Lua arguments share validation"
  (fn []
    (local result
      (child.lua_func
        (fn []
          (local api (require :config.processes))
          (local notices [])
          (local ports [])
          (set vim.notify
            (fn [msg level]
              (assert (= level vim.log.levels.ERROR))
              (table.insert notices msg)))
          (local task {:on_complete (fn [] nil)})
          (set api.processes_on_port (fn [port] (table.insert ports port) task))
          (var reply nil)
          (set vim.ui.input (fn [_ callback] (set reply callback)))
          (vim.cmd "KillPort 1")
          (vim.cmd "KillPort 65536")
          (assert (= reply nil))
          (each [_ value (ipairs ["65535" "-1" "" false])]
            (set reply nil)
            (vim.cmd.KillPort)
            ((assert reply "KillPort did not prompt") (or value nil)))
          (assert (= (api.kill "1234") task))
          (api.kill "bad")
          [ports notices])))
    (eq result [[1 65535 1234] ["invalid port: 65536" "invalid port: -1" "invalid port: bad"]])))

(tset live "kills the listener after confirmation"
  (fn []
    (local result
      (with-listener
        (fn []
          (local {: api : port : listeners : notices : gone} _G.listener)
          (local proc (. (listeners) 1))
          (local confirmed [])
          (set vim.fn.confirm
            (fn [prompt choices default]
              (table.insert confirmed [prompt choices default])
              1))
          (: (api.kill port) :wait 5000)
          {: proc : port : confirmed : notices :gone (gone)})))
    (eq result.proc.name :nvim)
    (local label (string.format "nvim (PID %d)" result.proc.pid))
    (eq result.confirmed [[(.. "Kill " label "?") "&Yes\n&No" 2]])
    (eq result.gone true)
    (eq result.notices [(string.format "killed %s on port %d" label result.port)])))

(tset live "declining the confirmation leaves it running"
  (fn []
    (local result
      (with-listener
        (fn []
          (local {: api : job : port : listeners : notices} _G.listener)
          (set vim.fn.confirm (fn [] 2))
          (: (api.kill port) :wait 5000)
          {:listening (= (length (listeners)) 1)
           :running (= (. (vim.fn.jobwait [job] 0) 1) -1)
           :count (length notices)})))
    (eq result {:listening true :running true :count 0})))

(tset live "several listeners go through vim.ui.select"
  (fn []
    (local result
      (with-listener
        (fn []
          (local {: api : pid : port : notices : gone} _G.listener)
          (set api.processes_on_port
            (fn []
              (vim.async.run (fn [] [{: pid :name :first} {: pid :name :second}]))))
          (var offered nil)
          (var prompt nil)
          (set vim.ui.select
            (fn [items opts on-choice]
              (set offered (vim.tbl_map opts.format_item items))
              (set prompt opts.prompt)
              (on-choice (. items 2))))
          (set vim.fn.confirm (fn [] 1))
          (: (api.kill port) :wait 5000)
          {: pid : port : offered : prompt : notices :gone (gone)})))
    (eq result.offered [(string.format "first (PID %d)" result.pid)
                        (string.format "second (PID %d)" result.pid)])
    (eq result.prompt (string.format "port %d> " result.port))
    (eq result.gone true)
    (eq result.notices [(string.format "killed second (PID %d) on port %d" result.pid result.port)])))

(fn record-notices []
  "Capture the message and log level of each port diagnostic."
  (set _G.notices [])
  (set vim.notify (fn [msg level] (table.insert _G.notices {: msg : level}))))

(tset live "reports when nothing listens on the port"
  (fn []
    (child.lua_func record-notices)
    (local port (child.lua_func free-port))
    (local notices
      (child.lua_func
        (fn [number]
          (local api (require :config.processes))
          (: (api.kill number) :wait 5000)
          _G.notices)
        port))
    (eq notices [{:msg (string.format "no process listening on port %d" port)
                  :level vim.log.levels.WARN}])))

(tset live "rejects invalid ports"
  (fn []
    (child.lua_func record-notices)
    (local args ["teapot" "0" "70000" "30.5"])
    (local notices
      (child.lua_func
        (fn [ports]
          (local api (require :config.processes))
          (each [_ raw (ipairs ports)] (api.kill raw))
          _G.notices)
        args))
    (eq notices (icollect [_ raw (ipairs args)]
                  {:msg (.. "invalid port: " raw) :level vim.log.levels.ERROR}))))

(tset live ":KillPort takes the port as argument or prompts"
  (fn []
    (local port (child.lua_func free-port))
    (local result
      (child.lua_func
        (fn [number]
          (local notices [])
          (set vim.notify (fn [msg] (table.insert notices msg)))
          (vim.cmd (.. "KillPort " number))
          (var prompt nil)
          (set vim.ui.input
            (fn [opts on-confirm]
              (set prompt opts.prompt)
              (on-confirm (tostring number))))
          (vim.cmd "KillPort")
          (set vim.ui.input (fn [_ on-confirm] (on-confirm nil)))
          (vim.cmd "KillPort")
          (assert (vim.wait 5000 #(= (length notices) 2) 10))
          {: prompt : notices})
        port))
    (local expected (string.format "no process listening on port %d" port))
    (eq result.notices [expected expected])
    (eq result.prompt "Kill port: ")))

T
