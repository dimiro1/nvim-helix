(local workspaces (require :config.worktrees))
(local worktrunk (require :config.worktrunk))
(local git (require :config.review.git))
(local github (require :config.review.github))
(local {: check : save : directory : unchanged :check_worktree check-worktree :at_root at-root}
       (require :config.review.state))

;; Never adopt an existing local branch, even if its name matches the PR.
(fn branch-name [number existing]
  (local taken (collect [_ name (ipairs existing)] (values name true)))
  (local base (.. "review-pr-" number))
  (var name base)
  (var n 1)
  (while (. taken name)
    (set n (+ n 1))
    (set name (.. base "-" n)))
  name)

(fn free-branch [root number]
  (local out (git.run root :for-each-ref "--format=%(refname:lstrip=2)" "refs/heads/"))
  (branch-name number (vim.split out "\n" {:trimempty true})))

(fn relocate-legacy [data root review]
  (local legacy (.. (directory data.common_dir) "/worktrees/pr-" review.number))
  ;; Leave the editor's active cwd in place until the next visit.
  (when (and (= review.path legacy) (not= (workspaces.canonical review.path) root))
    (when (not review.branch)
      (local branch (free-branch root review.number))
      (git.run review.path "-c" "core.hooksPath=/dev/null" :switch "--create" branch)
      (set review.branch branch)
      (save data))
    (local (result err) (worktrunk.relocate root review.branch))
    (when (not result) (error err 0))
    (local entry (and result.entries (. result.entries 1)))
    (when (or entry (not= (type result.skipped) :table) (> (length result.skipped) 0))
      (when (or (not entry) (not= entry.branch review.branch) (not= :string (type entry.to)))
        (error "cannot relocate review worktree; its target may be occupied" 0))
      (local old review.path)
      (set review.path (workspaces.canonical entry.to))
      (save data)
      (check (workspaces.move_session old review.path)))))

(fn create [data root number]
  (local snapshot (github.snapshot data root number))
  (local base (vim.async.await (git.fetch_snapshot root snapshot)))
  (unchanged root)
  (local branch (free-branch root number))
  (local (created err) (worktrunk.create root {: branch :base snapshot.head_sha :hooks false}))
  (when (not created) (error err 0))
  (check (and (= true created.created_branch) (= branch created.branch))
         "Worktrunk did not create an isolated review branch")
  ;; Persist even a partial creation so the next visit can detect it.
  (local review {: number :path (workspaces.canonical created.path) : branch
                 :head_sha snapshot.head_sha :base_sha snapshot.base_sha
                 :merge_base base :ready false})
  (tset data.reviews (tostring number) review)
  (save data)
  (when err (error err 0))
  ;; Keep the PR head reachable. Only HEAD and the index move to the merge base.
  (git.run root :update-ref (.. "refs/nvim-review/" snapshot.head_sha) snapshot.head_sha)
  (git.run review.path :reset "--mixed" "--quiet" base)
  (set review.ready true)
  (save data)
  review)

(fn prepare [data root number]
  (local existing (. data.reviews (tostring number)))
  (if (and existing (= 1 (vim.fn.isdirectory existing.path)))
      (do
        (check existing.ready (.. "review preparation is incomplete: " existing.path))
        (check-worktree data existing)
        (unchanged root)
        (relocate-legacy data root existing)
        existing)
      (create data root number)))

(fn enter [data root number stack first-visit]
  (local origin (or (?. (at-root data root) :context :return_root) root))
  (local review (prepare data root number))
  (unchanged root)
  (check (workspaces.switch review.path first-visit) "could not enter review workspace")
  (set review.context {:return_root origin : stack})
  (when stack (tset data.stacks (tostring stack) {:current_pr number}))
  (save data)
  nil)

(fn done [data root]
  (local current (at-root data root))
  (local target (?. current :context :return_root))
  (check (and target (= 1 (vim.fn.isdirectory target))) "original review workspace is unavailable")
  (check-worktree data current)
  (check (workspaces.switch target) "could not return to original workspace")
  (check (worktrunk.remove target ["--force" "--force-delete" "--delete-branch" "--no-hooks" "--yes"
                                  current.path]))
  (check (= nil (vim.uv.fs_lstat current.path)) "Worktrunk did not remove the review worktree")
  (tset data.reviews (tostring current.number) nil)
  (save data)
  (workspaces.delete_session current.path)
  (git.release data target current.head_sha)
  nil)

{:branch_name branch-name : enter : done}
