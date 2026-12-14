;; Check directory tracking, ranked jumps and startup in Neovide.
(import-macros {: deftest} :fnl.tests.macros)
(local (T child) (dofile "tests/helpers/editor.lua"))
(local test (require :mini.test))
(local {: eq : contains : eventually} (dofile "tests/helpers/expect.lua"))

(fn database []
  "Give this child an empty private Zoxide database and return its real path."
  (when (not= 1 (child.fn.executable :zoxide)) (test.skip "zoxide not on PATH"))
  (local dir (child.fn.tempname))
  (child.fn.mkdir dir :p)
  (child.fn.setenv :_ZO_DATA_DIR dir)
  (assert (vim.uv.fs_realpath dir)))

(fn add [dir]
  "Create and rank a path using the child's isolated database."
  (child.fn.mkdir dir :p)
  (child.fn.system [:zoxide :add dir])
  (eq child.v.shell_error 0)
  dir)

(fn start []
  "Apply the startup rule after simulating the GUI flag in the child."
  (child.lua_func #((. (require :config.zoxide) :start_in_top))))

(deftest T "zoxide is wired"
  (child.lua_func
    (fn []
      (local zoxide (require :config.zoxide))
      (each [_ name (ipairs [:pick :jump :setup :top :start_in_top])]
        (assert (= (type (. zoxide name)) :function) name)))))

(deftest T "a VimEnter hook in the config.zoxide group lands the start directory"
  (eq (length (child.api.nvim_get_autocmds {:group :config.zoxide :event :VimEnter})) 1))

(deftest T ":Z offers directories in zoxide order and changes to the chosen path"
  (local parent (database))
  (local second (add (.. parent "/path #2 | notes")))
  (local first (add (.. parent "/frequent")))
  (add first)
  (add first)
  (child.fn.writefile ["preview fixture"] (.. second "/note.txt"))
  (fn select-second []
    "Capture the ranked entries and preview before choosing the second directory."
    (local seen {})
    (set vim.ui.select
      (fn [items opts choose]
        (set seen.items items)
        (set seen.prompt opts.prompt)
        (set seen.label (opts.format_item (. items 2)))
        (local buf (. (opts.preview_item (. items 2)) :buf))
        (set seen.preview (vim.api.nvim_buf_get_lines buf 0 -1 false))
        (choose (. items 2))
        (set seen.closed (not (vim.api.nvim_buf_is_valid buf)))))
    (vim.cmd.Z)
    seen)
  (local seen (child.lua_func select-second))
  (eq seen.items [first second])
  (eq seen.label (.. "path #2 | notes  " (child.fn.fnamemodify parent ":~")))
  (eq seen.preview ["note.txt"])
  (eq seen.closed true)
  (eq seen.prompt (child.lua_func #(. (require :config.pickers) :PROMPTS :zoxide)))
  (eq (child.fn.getcwd) second))

(deftest T "the fuzzy menu shows distinct directory names under a long common parent"
  (set child.o.columns 80)
  (set child.o.lines 25)
  (local parent (.. (database) "/" (string.rep "workspace-parent-segment/" 4)))
  (add (.. parent "alpha-important"))
  (add (.. parent "beta-important"))
  (child.type_keys "<Space>z")
  (fn visible? []
    "Check whether both names fit in the fuzzy picker."
    (local screen (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
    (and (= vim.bo.filetype :fzf) (screen:find "alpha-important" 1 true)
         (not= nil (screen:find "beta-important" 1 true))))
  (eventually #(child.lua_func visible?) true)
  (child.type_keys "<C-c>"))

(deftest T "Space z launches the picker and cancelling leaves the directory alone"
  (add (database))
  (local cwd (child.fn.getcwd))
  (child.lua_func
    (fn []
      (set vim.ui.select
        (fn [items opts choose]
          (set vim.g.opened (length items))
          (local buf (. (opts.preview_item (. items 1)) :buf))
          (choose nil)
          (set vim.g.closed (not (vim.api.nvim_buf_is_valid buf)))))))
  (child.type_keys "<Space>z")
  (eq child.g.opened 1)
  (eq (child.fn.getcwd) cwd)
  (eq child.g.closed true))

(deftest T "pick reports an empty zoxide database without opening a menu"
  (database)
  (local notice
    (child.lua_func
      (fn []
        (var message nil)
        (set vim.ui.select #(error "unexpected menu"))
        (set vim.notify (fn [msg level] (set message [msg level])))
        ((. (require :config.zoxide) :pick))
        message)))
  (eq notice ["zoxide: no recent directories" vim.log.levels.WARN]))

(deftest T ":Z command is registered"
  (local fields
    (child.lua_func
      (fn []
        (local cmd (. (vim.api.nvim_get_commands {}) :Z))
        [cmd.nargs cmd.desc])))
  (eq fields ["*" "Jump to a recent directory (zoxide)"]))

(deftest T ":Z passes each search term to zoxide and preserves escaped spaces"
  (local cwd (child.fn.getcwd))
  (local seen
    (child.lua_func
      (fn []
        (local result {})
        (set vim.fn.executable (fn [] 1))
        (set vim.fn.systemlist (fn [argv] (set result.args argv) []))
        (set vim.notify (fn [msg level] (set result.notice [msg level])))
        (vim.cmd "Z parent path\\ with\\ spaces")
        result)))
  (eq seen.args [:zoxide :query :parent "path with spaces"])
  (eq seen.notice ["zoxide: no match for parent path with spaces" vim.log.levels.WARN])
  (eq (child.fn.getcwd) cwd))

(deftest T "without zoxide both invocation forms report the missing tool and skip lookup"
  (local notices
    (child.lua_func
      (fn []
        (local messages [])
        (set vim.fn.executable (fn [] 0))
        (set vim.fn.systemlist #(error "unexpected query"))
        (set vim.notify (fn [msg level] (table.insert messages [msg level])))
        (vim.cmd.Z)
        (vim.cmd "Z project")
        (assert (= nil ((. (require :config.zoxide) :top))))
        messages)))
  (local missing ["zoxide not found on PATH" vim.log.levels.ERROR])
  (eq notices [missing missing]))

(deftest T ":Z jumps to the best frecent match"
  (local target (add (.. (database) "/project")))
  (child.cmd "Z project")
  (eq (vim.uv.fs_realpath (child.fn.getcwd)) target))

(deftest T "every :cd feeds the zoxide db (shell-hook parity)"
  (local target (.. (database) "/visited"))
  (child.fn.mkdir target :p)
  (child.cmd (.. "cd " (child.fn.fnameescape target)))
  (local dirs (child.fn.systemlist [:zoxide :query "--list"]))
  (eq (: (vim.iter dirs) :any #(= (vim.uv.fs_realpath $1) target)) true))

(deftest T "a failed zoxide add logs only the status and lets :cd finish"
  (child.restart ["--cmd" "let $XDG_STATE_HOME = tempname()" "-u" "init.lua"])
  (local bin (child.fn.tempname))
  (local target (.. bin "/private-project"))
  (child.fn.mkdir target :p)
  (child.fn.writefile ["#!/bin/sh" "echo private-diagnostic >&2" "exit 23"] (.. bin "/zoxide"))
  (child.fn.setfperm (.. bin "/zoxide") :rwx------)
  (child.fn.setenv :PATH (.. bin ":" (child.fn.getenv :PATH)))
  (child.lua_func
    (fn []
      ((. (require :config.zoxide) :setup))
      (set vim.notify (fn [msg] (error msg)))))
  (child.cmd (.. "cd " (child.fn.fnameescape target)))
  (eq (vim.uv.fs_realpath (child.fn.getcwd)) (vim.uv.fs_realpath target))
  (local lines (child.fn.readfile (.. (child.fn.stdpath :log) "/zoxide.log")))
  (eq (length lines) 2)
  (local warning (. lines 2))
  (contains warning "[WARN]")
  (contains warning "zoxide add failed")
  (contains warning "code = 23")
  (eq (warning:find "private-" 1 true) nil))

(deftest T "top returns the highest-scored directory"
  (local target (add (.. (database) "/top")))
  (add target)
  (local top (child.lua_func #((. (require :config.zoxide) :top))))
  (eq (vim.uv.fs_realpath top) target))

(deftest T "top is nil on an empty database"
  (database)
  (eq (child.lua_func #(= nil ((. (require :config.zoxide) :top)))) true))

(deftest T "start_in_top lands in the top directory under Neovide with no args"
  (local target (add (.. (database) "/project")))
  (set child.g.neovide true)
  (eq (child.fn.argc) 0)
  (eq (start) true)
  (eq (vim.uv.fs_realpath (child.fn.getcwd)) target))

(deftest T "start_in_top leaves the cwd alone outside Neovide"
  (add (.. (database) "/project"))
  (local cwd (child.fn.getcwd))
  (child.lua_func (fn [] (set vim.g.neovide nil)))
  (eq (start) false)
  (eq (child.fn.getcwd) cwd))

(deftest T "start_in_top leaves the cwd alone when a file argument was given"
  (child.restart ["-u" "init.lua" "README.md"])
  (set child.g.neovide true)
  (local cwd (child.fn.getcwd))
  (eq (child.fn.argc) 1)
  (eq (start) false)
  (eq (child.fn.getcwd) cwd))

T
