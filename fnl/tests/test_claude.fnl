;; Verify how the Claude terminal follows workspace changes using a logging stand-in.
(local test (require :mini.test))
(local eq test.expect.equality)
(local child (test.new_child_neovim))

(fn prepare []
  "Create two worktrees and a fake Claude that records its starts in the child."
  (local base (vim.fn.tempname))
  (local repo (.. base "/main"))
  (local feat (.. base "/feat"))
  (vim.fn.mkdir repo :p)
  (fn git [...]
    "Run fixture commands without the user's Git hooks or signing settings."
    (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"
                "-c" "commit.gpgsign=false" "-c" "core.hooksPath=/dev/null"])
    (local result (: (vim.system (vim.list_extend cmd [...]) {:text true}) :wait))
    (assert (= result.code 0) result.stderr))
  (git :init "-q" "-b" :main)
  (git :commit "-q" "--allow-empty" "-m" :init)
  (git :worktree :add "-q" "-b" :feat feat)
  (local worktrees (require :config.worktrees))
  (set worktrees.on_first_visit (fn [] nil))
  (vim.cmd.cd repo)
  (local bin (.. base "/bin"))
  (local log (.. bin "/log"))
  (local executable (.. bin "/claude"))
  (vim.fn.mkdir bin :p)
  (vim.fn.writefile ["#!/bin/sh" (.. "echo \"$(pwd -P) $*\" >> " (vim.fn.shellescape log))
                     "exec sleep 600"] executable)
  (vim.fn.setfperm executable "rwxr-xr-x")
  (local terminal (require :claudecode.terminal))
  (terminal.setup {:provider :native} executable)
  (fn starts [count]
    "Wait for the requested number of launches before reading the log."
    (assert (vim.wait 5000 #(and (= 1 (vim.fn.filereadable log))
                                 (>= (length (vim.fn.readfile log)) count))))
    (vim.tbl_map vim.trim (vim.fn.readfile log)))
  (set _G.workspace {:repo (worktrees.canonical repo) :feat (worktrees.canonical feat)
                     : log : starts : worktrees : terminal}))

(fn restart []
  "Start each switch from a fresh workspace."
  (child.restart ["-u" "init.lua"])
  (child.lua_func prepare))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))

(tset T "a switch restarts a running Claude hidden in the target, continuing there"
  (fn []
    (local result
      (child.lua_func
        (fn []
          (local {: terminal : worktrees : repo : feat : starts : log} _G.workspace)
          (terminal.open)
          (starts 1)
          (local first (terminal.get_active_terminal_bufnr))
          (assert (worktrees.switch feat))
          (local launches (starts 2))
          (local second (terminal.get_active_terminal_bufnr))
          (local saved (table.concat (vim.fn.readfile (worktrees.session_file repo)) "\n"))
          (local hidden (= (vim.fn.bufwinid second) -1))
          (vim.cmd "ClaudeCode")
          [(= (. launches 1) (vim.uv.fs_realpath repo))
           (= (. launches 2) (.. (vim.uv.fs_realpath feat) " --continue"))
           (vim.api.nvim_buf_is_valid first)
           (and (not= second nil) (not= second first))
           (= (saved:find "term://" 1 true) nil)
           hidden (not= (vim.fn.bufwinid second) -1) (length (vim.fn.readfile log))])))
    (eq result [true true false true true true true 2])))

(tset T "leaving a removed worktree restarts Claude in the main one"
  (fn []
    (eq (child.lua_func
          (fn []
            (local {: terminal : worktrees : feat : repo : starts} _G.workspace)
            (assert (worktrees.switch feat))
            (terminal.open)
            (starts 1)
            (assert (worktrees.evacuate feat repo))
            (= (. (starts 2) 2) (.. (vim.uv.fs_realpath repo) " --continue"))))
        true)))

(tset T "a switch starts no Claude when none was running"
  (fn []
    (eq (child.lua_func
          (fn []
            (local {: worktrees : feat : log} _G.workspace)
            (assert (worktrees.switch feat))
            (vim.wait 200)
            [(= ((. (require :config.claude) :running)) nil) (vim.fn.filereadable log)]))
        [true 0])))

(tset T "repeating setup during a switch keeps exactly one pending restart"
  (fn []
    (local result
      (child.lua_func
        (fn []
          (local claude (require :config.claude))
          (local {: terminal : starts : worktrees : feat} _G.workspace)
          (terminal.open)
          (starts 1)
          (vim.api.nvim_create_autocmd :User
            {:pattern :WorkspaceSave :once true
             :callback (fn []
                         (assert (not (claude.running)))
                         (claude.setup)
                         (claude.setup))})
          (assert (worktrees.switch feat))
          (local launches (starts 2))
          (local buf (terminal.get_active_terminal_bufnr))
          (vim.api.nvim_exec_autocmds :User {:pattern :WorkspaceEnter})
          [(length (vim.api.nvim_get_autocmds {:group :config.claude}))
           (length launches)
           (= (. launches 2) (.. (vim.uv.fs_realpath feat) " --continue"))
           (= buf (terminal.get_active_terminal_bufnr))
           (= (vim.fn.bufwinid buf) -1)])))
    (eq result [2 2 true true true])))

(tset T "the integration listens only to workspace leave and enter"
  (fn []
    (local patterns
      (child.lua_func
        (fn []
          (vim.tbl_map (fn [autocmd] autocmd.pattern)
                       (vim.api.nvim_get_autocmds {:group :config.claude})))))
    (table.sort patterns)
    (eq patterns [:WorkspaceEnter :WorkspaceLeave])))

T
