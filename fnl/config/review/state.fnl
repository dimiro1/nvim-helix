;; One state file per repository, shared by its worktrees.
(local git (require :config.git))
(local workspaces (require :config.worktrees))

(fn check [ok message]
  "Return a truthy value or stop the review with the supplied message."
  (when (not ok) (error message 0))
  ok)

(fn decode [raw]
  "Decode a JSON table and reject malformed state or API responses."
  (local (ok value) (pcall vim.json.decode raw {:luanil {:object true :array true}}))
  (check (and ok (= (type value) :table)) "invalid JSON response")
  value)

(fn directory [common]
  "Locate the shared review state directory for a Git repository."
  (.. (vim.fn.stdpath :state) "/reviews/" (vim.fn.sha256 common)))

(fn common-dir [root]
  "Resolve the Git directory shared by all worktrees of this repository."
  (local (path err) (git.sync root :rev-parse "--path-format=absolute" "--git-common-dir"))
  (workspaces.canonical (check path (or err "not in a git repository"))))

(fn read [root]
  "Load validated repository state or initialize the first review."
  (local common (common-dir root))
  (local path (.. (directory common) "/state.json"))
  (if (= 0 (vim.fn.filereadable path))
      {:version 1 :common_dir common :reviews {} :stacks {}}
      (let [data (decode (table.concat (vim.fn.readfile path) "\n"))]
        (check (and (= data.version 1) (= data.common_dir common)
                    (= (type data.reviews) :table) (= (type data.stacks) :table))
               (.. "invalid review state: " path))
        data)))

(fn save [data]
  "Write a temporary file before atomically replacing the repository state."
  (local dir (directory data.common_dir))
  (vim.fn.mkdir dir :p)
  (local tmp (.. dir "/state." (vim.uv.os_getpid) ".tmp"))
  (check (= 0 (vim.fn.writefile [(vim.json.encode data)] tmp)) "cannot write review state")
  (local (ok err) (vim.uv.fs_rename tmp (.. dir "/state.json")))
  (check ok (or err "cannot save review state")))

(fn at-root [data root]
  "Find a fully prepared review by its canonical worktree path."
  (local path (workspaces.canonical root))
  (accumulate [found nil _ review (pairs data.reviews)]
    (or found (and review.ready (= (workspaces.canonical review.path) path) review) nil)))

(fn root []
  "Return the current workspace's canonical root."
  (workspaces.canonical (workspaces.current_root)))

(fn current []
  "Find the active review and its repository state offline, even after an editor restart."
  (local path (root))
  (local (ok data) (pcall read path))
  (when ok (values (at-root data path) data)))

(fn unchanged [path]
  "Abort if the workspace changed or gained unsaved edits while the task yielded."
  (check (= (root) path) "workspace changed while preparing the review; run the command again")
  (check (= 0 (length (workspaces.modified_buffers)))
         "unsaved buffers — write or discard them before switching worktrees"))

(fn check-worktree [data review]
  "Verify the repository and branch before modifying a review checkout."
  (check (= (common-dir review.path) data.common_dir) "review worktree belongs to another repository")
  (local branch (assert (git.sync review.path :rev-parse "--abbrev-ref" :HEAD)))
  (check (= branch (or review.branch :HEAD)) "review worktree is now on a different branch"))

(fn remember []
  "Remember the active pull request for the next visit to this stack."
  (local (review data) (current))
  (local number (?. review :context :stack))
  (when (and review data number)
    (tset data.stacks (tostring number) {:current_pr review.number})
    (save data)))

(fn save-session []
  "Persist the current review layout and stack position on exit."
  (local review (current))
  (when review
    (workspaces.save_session review.path)
    (remember)))

{: check : decode : directory : read : save :at_root at-root : root : current
 : unchanged :check_worktree check-worktree : remember :save_session save-session}
