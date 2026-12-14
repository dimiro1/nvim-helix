;; One state file per repository, shared by its worktrees.
(local git (require :config.review.git))
(local workspaces (require :config.worktrees))

(fn check [ok message]
  (when (not ok) (error message 0))
  ok)

(fn decode [raw]
  (local (ok value) (pcall vim.json.decode raw {:luanil {:object true :array true}}))
  (check (and ok (= (type value) :table)) "invalid JSON response")
  value)

(fn directory [common]
  (.. (vim.fn.stdpath :state) "/reviews/" (vim.fn.sha256 common)))

(fn common-dir [root]
  (local (path err) (git.sync root :rev-parse "--path-format=absolute" "--git-common-dir"))
  (workspaces.canonical (check path (or err "not in a git repository"))))

(fn read [root]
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
  (local dir (directory data.common_dir))
  (vim.fn.mkdir dir :p)
  (local tmp (.. dir "/state." (vim.uv.os_getpid) ".tmp"))
  (check (= 0 (vim.fn.writefile [(vim.json.encode data)] tmp)) "cannot write review state")
  (local (ok err) (vim.uv.fs_rename tmp (.. dir "/state.json")))
  (check ok (or err "cannot save review state")))

(fn at-root [data root]
  (local path (workspaces.canonical root))
  (accumulate [found nil _ review (pairs data.reviews)]
    (or found (and review.ready (= (workspaces.canonical review.path) path) review) nil)))

(fn root [] (workspaces.canonical (workspaces.current_root)))

;; Review identity is available offline, including after an editor restart.
(fn current []
  (local path (root))
  (local (ok data) (pcall read path))
  (when ok (values (at-root data path) data)))

(fn unchanged [path]
  (check (= (root) path) "workspace changed while preparing the review; run the command again")
  (check (= 0 (length (workspaces.modified_buffers)))
         "unsaved buffers — write or discard them before switching worktrees"))

(fn check-worktree [data review]
  (check (= (common-dir review.path) data.common_dir) "review worktree belongs to another repository")
  (local branch (assert (git.sync review.path :rev-parse "--abbrev-ref" :HEAD)))
  (check (= branch (or review.branch :HEAD)) "review worktree is now on a different branch"))

(fn remember []
  (local (review data) (current))
  (local number (?. review :context :stack))
  (when (and review data number)
    (tset data.stacks (tostring number) {:current_pr review.number})
    (save data)))

(fn save-session []
  (local review (current))
  (when review
    (workspaces.save_session review.path)
    (remember)))

{: check : decode : directory : read : save :at_root at-root : root : current
 : unchanged :check_worktree check-worktree : remember :save_session save-session}
