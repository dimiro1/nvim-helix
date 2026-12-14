(local async (require :config.async))
(local missing "Worktrunk (wt) is required; install worktrunk and add wt to PATH")
(local invalid-json "invalid Worktrunk JSON response; check the installed wt version")
(local completion-ms 150)

(fn available? []
  "Check whether wt is executable on PATH."
  (= 1 (vim.fn.executable :wt)))

(fn argv [args]
  "Build a literal argument vector for wt without modifying the caller's arguments."
  (vim.list_extend [:wt] args))

(local wt {:available available? : missing : argv})

(fn launch-error [err]
  "Distinguish a process that never started from a Worktrunk command that failed."
  (values nil (.. "cannot start Worktrunk: " (tostring err))))

(fn run [root args opts timeout]
  "Run a synchronous picker or completion query, optionally bounding the wait in milliseconds."
  (if (not (wt.available)) (values nil missing)
      (case (pcall vim.system (argv args) (vim.tbl_extend :force {:cwd root :text true} opts))
        (true process) (process:wait timeout)
        (false err) (launch-error err))))

(fn await [root args]
  "Yield inside a review task and keep stdout even when a hook fails."
  (if (not (wt.available)) (values nil missing)
      (case (async.system (argv args) {:cwd root :text true})
        (nil err) (launch-error err)
        out out)))

(fn failure [out]
  "Return a failed command's diagnostic, falling back to its signal or exit code."
  (local signal (or out.signal 0))
  (when (or (not= 0 out.code) (not= 0 signal))
    (local err (vim.trim (or out.stderr "")))
    (.. "Worktrunk failed: " (if (not= "" err) err
                                 (not= 0 signal) (.. "signal " signal)
                                 (.. "exit status " out.code)))))

(fn checked [out err]
  "Return stdout on success or nil and the launch or exit error."
  (local problem (if out (failure out) err))
  (if problem (values nil problem) (or out.stdout "")))

(fn decode [raw]
  "Read a JSON object and leave null fields absent."
  (case (pcall vim.json.decode raw {:luanil {:object true}})
    (where (true value) (= :table (type value)) (not (vim.islist value))) value))

(fn check [root]
  "Verify that the executable named wt identifies itself as Worktrunk."
  (case (checked (await root ["--help"]))
    (nil err) (values nil err)
    help (if (help:find "worktrunk.dev" 1 true) true
             (values nil "the installed wt is not Worktrunk"))))

(fn entry [item default]
  "Flatten a checked-out worktree's diff and divergence for the workspace picker."
  (local tree item.worktree)
  (local diff (or (?. tree :changes :diff) {}))
  (local base (or item.default_branch {}))
  {:path tree.path :branch item.branch :head (?. item :head :short_sha)
   :detached (or tree.detached nil) :main (or tree.main nil)
   :added diff.added :deleted diff.deleted :ahead base.ahead :behind base.behind
   :base (and item.default_branch default)})

(fn parse-list [raw]
  "Read wt list JSON, skipping branch-only rows. An empty list is a valid result."
  (local data (decode raw))
  (when (and data (= :table (type data.items)) (vim.islist data.items))
    (local default (?. data :repo :default_branch))
    (local entries [])
    (var valid true)
    (each [_ item (ipairs data.items) &until (not valid)]
      (case item
        (where {:worktree {: path}} (= :string (type path)) (not= "" path))
        (table.insert entries (entry item default))
        {:worktree nil} nil
        _ (set valid false)))
    (when valid entries)))

(fn list [root]
  "List worktrees with status synchronously, returning nil and a diagnostic on failure."
  (case (checked (run root [:list "--format=json"] {}))
    (nil err) (values nil err)
    raw (let [entries (parse-list raw)]
          (if entries entries (values nil invalid-json)))))

(fn switch-args [args]
  "Ask wt for a structured switch result and let Neovim change directories."
  (vim.list_extend [:switch "--no-cd" "--format=json"] args))

(fn switch-result [out err]
  "Return both the checkout and any error. A failed hook may leave a usable checkout."
  (if (not out) (values nil err)
      (let [result (decode (or out.stdout ""))
            problem (failure out)]
        (if (and result (= :string (type result.path)) (not= "" result.path))
            (values result problem)
            (values nil (or problem invalid-json))))))

(fn create [root {: branch : base : hooks}]
  "Create a branch at Worktrunk's configured path. Pass hooks=false to skip hooks."
  (local args ["--create" branch])
  (when base (vim.list_extend args ["--base" base]))
  (when (= false hooks) (table.insert args "--no-hooks"))
  (switch-result (await root (switch-args args))))

(fn relocate [root branch]
  "Move a checkout to its configured path and return the report of moved and skipped entries."
  (case (checked (await root [:step :relocate branch "--yes" "--format=json"]))
    (nil err) (values nil err)
    raw (let [report (decode raw)]
          (if report report (values nil invalid-json)))))

(fn remove [root args]
  "Wait for foreground removal before the review stops tracking its worktree."
  (case (checked (await root (vim.list_extend [:remove "--foreground"] args)))
    (nil err) (values nil err)
    _ true))

(fn registry [raw]
  "Return live Git checkouts and the primary root, even when the primary repository is bare."
  (var primary nil)
  (local entries
    (icollect [record (vim.gsplit raw "\0\0" {:plain true :trimempty true})]
      (let [path (record:match "^worktree ([^%z]+)")]
        (set primary (or primary path))
        (when (and path (not (record:find "\0bare" 1 true))
                   (not (record:find "\0prunable" 1 true)) (= 1 (vim.fn.isdirectory path)))
          {: path :branch (record:match "%zbranch refs/heads/([^%z]+)")}))))
  (values entries primary))

(fn checkouts [root timeout]
  "Read Git's registry without computing diffs. Return nil if Git fails or times out."
  ;; Worktrunk deregisters a checkout before background deletion finishes.
  (case (pcall vim.system [:git :worktree :list "--porcelain" "-z"] {:cwd root})
    (true process)
    (let [out (process:wait timeout)]
      (when (not (failure out)) (registry (or out.stdout ""))))))

(fn checkout-targets [root]
  "Complete unique branch names and use paths for detached or ambiguous checkouts."
  (local entries (or (checkouts root completion-ms) []))
  (local counts {})
  (each [_ {: branch} (ipairs entries)]
    (when branch (tset counts branch (+ 1 (or (. counts branch) 0)))))
  (icollect [_ {: branch : path} (ipairs entries)]
    (if (and branch (= 1 (. counts branch))) branch path)))

(local flags ["--cd" "--clobber" "--no-cd" "--no-hooks" "--no-verify" "--verbose" "--yes" "-y"])
(local value-flags ["--base" "--config" "--config-set" "--execute" "--format" "--path" "-b" "-C" "-x"])

(fn relative-to [root value]
  "Resolve a -C argument against the directory selected by preceding flags."
  (local path (vim.fs.normalize value))
  (if (or (vim.startswith path "/") (path:match "^%a:/")) path (vim.fs.joinpath root path)))

(fn switch-target-root [root args]
  "Return the Git root for an existing switch target. Leave other completions to wt."
  (local last (length args))
  (when (and (> last 1) (not (vim.startswith (. args last) "-")))
    (var cwd root)
    (var switch false)
    (var pending nil)
    (for [i 1 (- last 1) &until (not cwd)]
      (local arg (. args i))
      (local (flag value) (arg:match "^([^=]+)=(.*)$"))
      (local option (or flag arg))
      (if pending (do
                    (when (= pending "-C") (set cwd (relative-to cwd arg)))
                    (set pending nil))
          (and (= arg :switch) (not switch)) (set switch true)
          (vim.tbl_contains value-flags option)
          (if (not value) (set pending option)
              (= option "-C") (set cwd (relative-to cwd value)))
          (not (or (vim.tbl_contains flags arg) (arg:match "^-v+$"))) (set cwd nil)))
    (when (and switch (not pending)) cwd)))

(fn complete [root args]
  "Complete checkouts from Git and other arguments from wt, with a 150 ms wait limit."
  (local target (switch-target-root root args))
  (if target
      (if (and (wt.available) (= 1 (vim.fn.isdirectory target))) (checkout-targets target) [])
      (let [words (vim.list_extend ["--" :wt] args)
            raw (checked (run root words {:env {:COMPLETE :fish}} completion-ms))]
        ;; The fish protocol separates each candidate from its description with a tab.
        (icollect [line (vim.gsplit (or raw "") "\n" {:plain true :trimempty true})]
          (line:match "^[^\t]+")))))

(doto wt
  (tset :check check)
  (tset :parse_list parse-list)
  (tset :list list)
  (tset :switch_args switch-args)
  (tset :switch_result switch-result)
  (tset :create create)
  (tset :relocate relocate)
  (tset :remove remove)
  (tset :checkouts checkouts)
  (tset :complete complete))
