;; Share Git queries and worktree discovery across editor features.
(fn run [root ...]
  "Yield inside a task and return trimmed Git output. Command failures raise an error."
  (local async (require :config.async))
  (async.command [:git ...] root))

(fn execute [root {: env : stdin : timeout} ...]
  "Wait for Git and return the original bytes, or nil and a diagnostic on failure."
  (local (ok process) (pcall vim.system [:git ...] {:cwd root : env : stdin}))
  (if (not ok) (values nil (tostring process))
      (let [out (process:wait timeout)]
        (if (and (= out.code 0) (= (or out.signal 0) 0))
            (or out.stdout "")
            (let [err (vim.trim (or out.stderr ""))]
              (values nil (if (not= "" err) err (.. "git " (select 1 ...) " failed"))))))))

(fn raw [root env ...]
  "Run Git with an optional environment, preserving NUL separators and whitespace."
  (execute root {: env} ...))

(fn sync [root ...]
  "Return trimmed Git output or nil and an error without yielding."
  (local (out err) (raw root nil ...))
  (values (and out (vim.trim out)) err))

(fn origin [root query]
  "Read the origin remote synchronously or pass git.run to yield inside a task."
  ((or query sync) root :remote :get-url :origin))

(fn head [root]
  "Return the current commit ID, including in a detached worktree."
  (sync root :rev-parse :HEAD))

(fn dirty? [root path]
  "Check whether a literal path has changes, including untracked files."
  (local status (sync root "--literal-pathspecs" :status "--porcelain" "--" path))
  (and (not= status nil) (not= status "")))

(fn ignored [dir names]
  "Return a set of ignored names in dir. Outside Git all entries remain visible."
  (if (= 0 (length names)) {}
      (let [stdin (.. (table.concat names "\0") "\0")
            ignored (execute dir {: stdin} :check-ignore "--stdin" "-z")]
        (collect [name (string.gmatch (or ignored "") "[^%z]+")] (values name true)))))

(fn parse-head [content]
  "Read the local branch name or seven characters of a detached HEAD."
  (when content
    (or (content:match "^ref: refs/heads/(%S+)")
        (and (content:match "^%x+") (content:sub 1 7)))))

(fn first-line [path]
  "Read one line of Git metadata, tolerating a file removed during a switch."
  (case (pcall vim.fn.readfile path "" 1)
    (true [line]) line))

(fn branch [root]
  "Read HEAD without spawning Git. A linked checkout may use a relative gitdir pointer."
  (local marker (vim.fs.joinpath root ".git"))
  (local dir
    (if (= 1 (vim.fn.isdirectory marker)) marker
        (let [path (string.match (or (first-line marker) "") "^gitdir: (.+)$")]
          (when path
            (if (or (vim.startswith path "/") (path:match "^%a:[/\\]")) path
                (vim.fs.joinpath root path))))))
  (when dir (parse-head (first-line (vim.fs.joinpath dir :HEAD)))))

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
  "Read live Git checkouts and the primary root. Return nil on failure or timeout."
  ;; A checkout can be deregistered before background deletion finishes.
  (local out (execute root {: timeout} :worktree :list "--porcelain" "-z"))
  (when out (registry out)))

{: run : raw : sync : origin : head :dirty dirty? : ignored
 :parse_head parse-head : branch : checkouts}
