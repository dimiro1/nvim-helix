;; Explicit read-only GitHub check. The default suite uses a local fixture.
(local repo vim.env.NVIM_REVIEW_TEST_REPO)
(local stack (tonumber vim.env.NVIM_REVIEW_TEST_STACK))
(local expected (vim.split (or vim.env.NVIM_REVIEW_TEST_PRS "") "," {:trimempty true}))

(fn fail [message]
  "Report a failed check to the calling make process."
  (io.stderr:write (.. (tostring message) "\n"))
  (vim.cmd "cquit 1"))

(when (or (not repo) (not stack) (= 0 (length expected)))
  (fail (.. "Set NVIM_REVIEW_TEST_REPO=owner/repo, NVIM_REVIEW_TEST_STACK, and "
            "NVIM_REVIEW_TEST_PRS (open PR numbers in known bottom-to-top order).")))

(local review (require :config.review))
(local state (require :config.review.state))
(local git (require :config.git))
(local workspaces (require :config.worktrees))
(local wt (require :config.worktrunk))
(local initial (assert (vim.uv.cwd)))
(local root (vim.fn.tempname))
(local notify vim.notify)
(local workspace-visit workspaces.on_first_visit)
(local review-visit review.on_first_visit)
(var failures [])

(fn capture-notice [message level]
  "Collect asynchronous command errors while keeping normal notifications visible."
  (when (= level vim.log.levels.ERROR) (table.insert failures message))
  (notify message level))

(fn execute [cmd]
  "Run a public review command and wait for its background task to finish."
  (set failures [])
  (vim.cmd cmd)
  (assert (vim.wait 60000 #(not review.busy) 10) "review command timed out")
  (assert (= 0 (length failures)) (table.concat failures "\n")))

(fn verify []
  "Walk the expected open PRs, checking each merge base and the return workspace."
  (local cloned (: (vim.system [:gh :repo :clone repo root "--" "--quiet" "--single-branch"]
                               {:text true}) :wait 60000))
  (assert (= 0 cloned.code) cloned.stderr)
  (vim.cmd.cd root)
  (execute (.. "ReviewStack " stack " " (assert (tonumber (. expected 1)))))
  (each [i number (ipairs expected)]
    (when (> i 1) (execute :ReviewStackNext))
    (local current (assert (review.current) "not in a review workspace"))
    (assert (= current.number (tonumber number)) (.. "unexpected stack order at position " i))
    (assert (= (assert (git.head current.path)) current.merge_base) "HEAD is not the merge base"))
  (execute :ReviewStackNext)
  (assert (= (. (review.current) :number) (tonumber (. expected (length expected))))
          "expected the end of the stack")
  (execute :ReviewDone)
  (assert (= (workspaces.canonical (assert (vim.uv.cwd))) (workspaces.canonical root))
          "return workspace mismatch"))

(fn cleanup []
  "Remove only the throwaway clone, its local review worktrees and their saved sessions."
  (vim.cmd "silent! %bdelete!")
  (vim.cmd.cd initial)
  (when (vim.uv.fs_stat (.. root "/.git"))
    (local data (state.read root))
    (each [_ item (pairs data.reviews)]
      (when (vim.uv.fs_stat item.path)
        (state.check_worktree data item)
        (local args ["--force" "--force-delete" "--delete-branch" "--no-hooks" "--yes" item.path])
        (assert (: (vim.async.run #(wt.remove root args)) :wait 60000)))
      (workspaces.delete_session item.path))
    (vim.fn.delete (state.directory data.common_dir) "rf"))
  (workspaces.delete_session root)
  (vim.fn.delete root "rf"))

;; Both kinds of first visit normally open an interactive picker.
(set vim.notify capture-notice)
(set workspaces.on_first_visit (fn [] nil))
(set review.on_first_visit (fn [] nil))
(local (ok err) (xpcall verify debug.traceback))
(local (cleaned cleanup-err) (xpcall cleanup debug.traceback))
(set vim.notify notify)
(set workspaces.on_first_visit workspace-visit)
(set review.on_first_visit review-visit)
(if (not cleaned) (fail (.. (if ok "" (.. err "\n")) "Cleanup failed for " root ": " cleanup-err))
    (not ok) (fail err)
    (do
      (print (.. "Live stack review passed against " repo " stack " stack))
      (vim.cmd "qall!")))
