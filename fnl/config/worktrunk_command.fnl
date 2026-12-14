;; Ex commands use Neovim's parser. Worktrunk owns its flags and prompts.
(import-macros {: command! : lazy-call} :fnl.config.macros)
(local wt (require :config.worktrunk))
(local workspaces (require :config.worktrees))
(local pick-worktree (lazy-call :config.worktree_picker :pick))
(local float (require :config.float))
(local api vim.api)
(local levels vim.log.levels)
(var switch-pending false)

(fn notify [message level]
  "Prefix an editor notification with the Worktrunk command name."
  (vim.notify (.. "Worktrunk: " message) level))

(fn create-args [args]
  "Expand :WtCreate for both completion and execution."
  (vim.list_extend [:switch "--create"] args))

(fn remove-args [args force]
  "Translate the bang on :WtRemove! into an explicit --force flag."
  (vim.list_extend (if force [:remove "--force"] [:remove]) args))

(fn candidates [lead args]
  "Filter Worktrunk completions using the current wildoptions setting."
  (local names (wt.complete (workspaces.workspace_cwd) args))
  (local query (or (. args (length args)) lead))
  (if (= lead "") names
      (-> vim.o.wildoptions (vim.split "," {:plain true}) (vim.tbl_contains :fuzzy))
      (vim.fn.matchfuzzy names query)
      (vim.tbl_filter #(vim.startswith $1 query) names)))

(fn complete [expand]
  "Build a completion callback that parses up to the cursor and escapes each path."
  (fn [lead line cursor]
    (case (pcall api.nvim_parse_cmd (line:sub 1 cursor) {})
      (true command)
      (let [args (or command.args [])]
        (when (= lead "") (table.insert args ""))
        (local words (if expand (expand args) args))
        (vim.tbl_map #(vim.fn.escape $1 " \t\\") (candidates lead words)))
      _ [])))

(fn subcommand [args]
  "Return the subcommand index after any global options and their arguments."
  (var i 1)
  (var found nil)
  (while (and (not found) (. args i))
    (local arg (. args i))
    (if (or (= arg "-C") (= arg "--config") (= arg "--config-set"))
        (set i (+ i 2))
        (or (= arg "--yes") (= arg "-y") (= arg "--verbose") (arg:match "^-v+$")
            (vim.startswith arg "--config=") (vim.startswith arg "--config-set=")
            (vim.startswith arg "-C"))
        (set i (+ i 1))
        (set found i)))
  found)

(fn managed-switch? [args index]
  "Let Neovim enter the checkout unless wt was asked for help, output or --no-cd."
  (var i (+ index 1))
  (var managed true)
  (while (and managed (. args i) (not= (. args i) "--"))
    (local opt (. args i))
    (when (or (= opt "-h") (= opt "--help") (= opt "--no-cd")
              (= opt "--format") (vim.startswith opt "--format="))
      (set managed false))
    (set i (+ i 1)))
  managed)

(fn removes-worktrees? [args index]
  "Identify commands that need an unsaved-buffer check before removal."
  (case (and index (. args index))
    :merge (not (vim.tbl_contains args "--no-remove"))
    :remove true
    :step (= (. args (+ index 1)) :prune)
    _ false))

(fn main-worktree [primary checkouts]
  "Prefer the main worktree, falling back to the first live checkout."
  (local entries (or (wt.list primary) []))
  (local entry (: (vim.iter entries) :find #(and $1.main (= 1 (vim.fn.isdirectory $1.path)))))
  (or (?. entry :path) (?. checkouts 1 :path)))

(fn watch [cwd root]
  "Snapshot the registry before an ordinary command, including aliases that may remove a checkout."
  (local (checkouts primary) (wt.checkouts cwd))
  (when (and checkouts primary)
    {: root : primary :paths (vim.tbl_map #(workspaces.canonical $1.path) checkouts)}))

(fn directed [file live]
  "Consume the shell directive and return its destination only if still checked out."
  (local lines (if (= (vim.fn.filereadable file) 1) (vim.fn.readfile file "" 1) []))
  (vim.fn.delete file)
  (local path (vim.trim (or (. lines 1) "")))
  (when (and (not= path "") (= 1 (vim.fn.isdirectory path))
             (. live (workspaces.canonical path)))
    path))

(fn open-float [buf desc]
  "Show a temporary Worktrunk buffer with a local q binding."
  (tset vim.bo buf :bufhidden :wipe)
  (float.open buf)
  (vim.keymap.set :n :q "<Cmd>close<CR>" {:buffer buf : desc}))

(fn take-output [buf]
  "Collect terminal output without trailing blank lines and close the buffer."
  (when (api.nvim_buf_is_valid buf)
    (local lines (api.nvim_buf_get_lines buf 0 -1 false))
    (while (= "" (. lines (length lines))) (table.remove lines))
    (api.nvim_buf_delete buf {:force true})
    lines))

(fn evacuate [root target buf]
  "Leave a removed worktree and replay terminal output in the destination workspace."
  ;; The old cwd may already be gone. Restore a live cwd before BufEnter.
  (vim.uv.chdir target)
  ;; Switching deletes the terminal buffer. Replay its output afterwards.
  (local lines (take-output buf))
  (if (workspaces.evacuate root target)
      (notify (.. "removed the current worktree; entered " target) levels.INFO)
      (notify "the current worktree was removed; open another with :Worktrees" levels.WARN))
  (when lines
    (local log (api.nvim_create_buf false true))
    (api.nvim_buf_set_lines log 0 -1 false lines)
    (tset vim.bo log :modifiable false)
    (open-float log "Close Worktrunk output")))

(fn reconcile [before buf file]
  "Drop sessions for removed checkouts and leave the current one if it disappeared."
  (local checkouts (and before (wt.checkouts before.primary)))
  (if (not checkouts)
      (vim.fn.delete file)
      (let [live (collect [_ entry (ipairs checkouts)]
                    (values (workspaces.canonical entry.path) true))]
        (each [_ path (ipairs before.paths)]
          (when (and (not (. live path)) (not= path before.root))
            (workspaces.delete_session path)))
        (local target (directed file live))
        (when (and (not (. live before.root)) (vim.tbl_contains before.paths before.root))
          (local destination (or target (main-worktree before.primary checkouts)))
          (if destination
              (evacuate before.root destination buf)
              (notify "the current worktree was removed and no other worktree remains" levels.ERROR))))))

(fn enter [buf root path]
  "Enter a completed checkout only if the user stayed in the original workspace."
  (api.nvim_buf_delete buf {:force true})
  (if (not= (workspaces.canonical (workspaces.current_root)) root)
      (notify (.. "workspace changed while running wt; open " path " with :Worktrees") levels.WARN)
      (not= 1 (vim.fn.isdirectory path))
      (notify (.. "worktree directory is unavailable at " path) levels.ERROR)
      (not (workspaces.switch path))
      (notify (.. "worktree is ready at " path) levels.INFO)))

(fn switch-path [code stdout]
  "Return both the checkout path and any error. A failed hook can leave a usable checkout."
  (local (result err) (wt.switch_result {: code : stdout}))
  (values (and result result.path) err))

(fn finish-switch [root output buf code]
  "Enter on success, report partial creation, and keep failed commands visible for diagnosis."
  (set switch-pending false)
  (local stdout (if (= (vim.fn.filereadable output) 1)
                    (table.concat (vim.fn.readfile output) "\n") ""))
  (vim.fn.delete output)
  (local visible (api.nvim_buf_is_valid buf))
  ;; The picker can exit successfully without a selection.
  (if (and (= code 0) (= "" (vim.trim stdout)))
      (when visible (api.nvim_buf_delete buf {:force true}))
      (case (switch-path code stdout)
        (where path (not visible))
        (notify (.. "worktree available at " path) levels.INFO)
        (path nil) (enter buf root path)
        (path err) (notify (.. err "\nWorktree available at " path) levels.ERROR)
        (nil err) (when (and visible (= code 0)) (notify err levels.ERROR)))))

(fn launch [cwd argv env file finish]
  "Run wt in a terminal and schedule finish with the buffer and exit code. Return whether it started."
  (local buf (api.nvim_create_buf false true))
  (open-float buf "Close Worktrunk terminal")
  (fn on-exit [_ code]
    "Leave Insert mode only if the user is still in this terminal."
    (when (and (api.nvim_buf_is_valid buf) (= (api.nvim_get_current_buf) buf))
      (vim.cmd.stopinsert))
    (finish buf code))
  (local (ok job) (pcall vim.fn.jobstart argv
                         {: cwd : env :term true :on_exit (vim.schedule_wrap on-exit)}))
  (if (and ok (> job 0))
      (do (vim.cmd.startinsert) true)
      (do
        (api.nvim_buf_delete buf {:force true})
        (vim.fn.delete file)
        (notify (.. "cannot start wt" (if ok "" (.. " (" (tostring job) ")"))) levels.ERROR)
        false)))

(fn start-switch [cwd root args index]
  "Keep prompts on the terminal while capturing the switch result as JSON."
  (local managed (vim.list_slice args 1 (- index 1)))
  (vim.list_extend managed (wt.switch_args (vim.list_slice args (+ index 1))))
  (local output (vim.fn.tempname))
  ;; Pass paths as literal arguments, including spaces and shell metacharacters.
  (local argv (vim.list_extend [:sh "-c" "output=$1; shift; exec \"$@\" > \"$output\"" :wt output]
                               (wt.argv managed)))
  (set switch-pending (launch cwd argv nil output #(finish-switch root output $1 $2))))

(fn start-terminal [cwd root args]
  "Run an ordinary command with a file for Worktrunk’s directory directive."
  (local before (watch cwd root))
  (local file (vim.fn.tempname))
  (vim.fn.writefile [] file)
  (launch cwd (wt.argv args) {:WORKTRUNK_DIRECTIVE_CD_FILE file} file
          #(reconcile before $1 file)))

(fn run [args]
  "Dispatch the picker, a managed switch, or a terminal command after checking workspace state."
  (if (or (= 0 (length args)) (and (= 1 (length args)) (= :switch (. args 1))))
      (pick-worktree)
      (not (wt.available)) (vim.notify wt.missing levels.ERROR)
      (let [cwd (workspaces.workspace_cwd)
            root (workspaces.canonical (workspaces.current_root))
            index (subcommand args)
            switch (and index (= :switch (. args index)) (managed-switch? args index))]
        (if (and switch switch-pending)
            (notify "a workspace switch is already running" levels.WARN)
            (and switch (> (length (workspaces.modified_buffers)) 0))
            (notify "write or discard unsaved buffers before switching worktrees" levels.ERROR)
            switch (start-switch cwd root args index)
            (and (removes-worktrees? args index) (> (length (workspaces.modified_buffers)) 0))
            (notify "write or discard unsaved buffers before removing worktrees" levels.ERROR)
            (start-terminal cwd root args)))))

(fn setup []
  "Register the four workspace commands with native argument handling and completion."
  (command! :Worktrees "Switch git worktree (swaps workspaces)" pick-worktree)
  (command! :Wt "Run Worktrunk and open the workspace after a switch"
            (fn [{: fargs}] (run fargs))
            {:nargs "*" :complete (complete nil)})
  (command! :WtCreate "Create a branch and open its worktree workspace"
            (fn [{: fargs}] (run (create-args fargs)))
            {:nargs "+" :complete (complete create-args)})
  (command! :WtRemove "Remove worktrees, the current one by default (! discards uncommitted changes)"
            (fn [{: fargs : bang}] (run (remove-args fargs bang)))
            {:nargs "*" :bang true :complete (complete remove-args)}))

{: setup}
