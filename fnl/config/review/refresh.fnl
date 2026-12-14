(local git (require :config.review.git))
(local github (require :config.review.github))
(local state (require :config.review.state))
(local check state.check)

;; An ignored file can collide with a new tracked file, one of its parent
;; directories, or a directory about to become a file.
(fn check-additions [index old head]
  (local paths (assert (index :diff "--name-only" "--no-renames" "--diff-filter=A" "-z" old head "--")))
  (when (not= paths "")
    (local untracked (assert (index :ls-files "--others" "-z")))
    (local files {})
    (local dirs {})
    (each [path (paths:gmatch "[^%z]+")]
      (tset files path true)
      (each [parent (vim.fs.parents path)] (tset dirs parent true)))
    (each [entry (untracked:gmatch "[^%z]+")]
      (local path (entry:gsub "/$" ""))
      (local message (.. "local file blocks refresh: " path))
      (check (not (or (. files path) (. dirs path))) message)
      (each [parent (vim.fs.parents path)] (check (not (. files parent)) message)))))

(fn replace-files [index data root current snapshot]
  (local old current.head_sha)
  (local head snapshot.head_sha)
  (local key (tostring current.number))
  (assert (index :read-tree old))
  (assert (index :update-index "-q" "--refresh"))
  (check-additions index old head)
  (assert (git.sync root :update-ref (.. "refs/nvim-review/" head) head))

  ;; Two-tree checkout refuses to overwrite locally modified tracked files.
  (fn checkout [from to] (index :read-tree "-m" "-u" "--no-sparse-checkout" from to))
  (fn reset [base] (git.sync root :reset "--mixed" "--quiet" base))
  (local (updated update-error) (checkout old head))
  (when (not updated)
    (git.release data root head)
    (error update-error 0))

  (local (moved reset-error) (reset snapshot.merge_base))
  (local (saved save-error)
    (if moved
        (do
          (tset data.reviews key (vim.tbl_extend :force current snapshot))
          (pcall state.save data))
        (values nil reset-error)))
  (when (not saved)
    (assert (checkout head old))
    (when moved (assert (reset current.merge_base)))
    (tset data.reviews key current)
    (git.release data root head)
    (error save-error 0))
  (git.release data root old))

(fn refresh-files [data root current snapshot]
  (state.unchanged root)
  (state.check_worktree data current)
  (check (= (git.sync root :rev-parse :HEAD) current.merge_base)
         "review has local commits; restore its merge base before refreshing")
  (check (git.sync root :diff "--cached" "--quiet" "--no-ext-diff"
                   "--ignore-submodules=none" "--ita-visible-in-index" current.merge_base "--")
         "review has staged changes; unstage them before refreshing")

  ;; The real index tracks the base. Use a temporary index at the previous
  ;; PR head so PR additions can be distinguished from local untracked files.
  (local path (vim.fn.tempname))
  (fn index [...] (git.raw root {:GIT_INDEX_FILE path} ...))
  (local (ok err) (pcall replace-files index data root current snapshot))
  (vim.uv.fs_unlink path)
  (when (not ok) (error err 0)))

(fn review-buffers [root]
  (icollect [_ buf (ipairs (vim.api.nvim_list_bufs))]
    (when (and (vim.api.nvim_buf_is_loaded buf) (= "" (. vim.bo buf :buftype))
               (vim.startswith (vim.api.nvim_buf_get_name buf) (.. root "/")))
      (check (not (. vim.bo buf :modified)) "unsaved review buffers — write or discard them before refreshing")
      buf)))

(fn refresh [data root]
  (local current (check (state.at_root data root) "this workspace is not a PR review"))
  (local snapshot (github.snapshot data root current.number))
  (if (github.matches current snapshot)
      (vim.notify (.. "PR #" current.number " is already up to date"))
      (do
        (set snapshot.merge_base (vim.async.await (git.fetch_snapshot root snapshot)))
        ;; Re-read after the network calls to preserve stack progress and
        ;; reject a refresh if another editor already changed the snapshot.
        (local fresh (state.read root))
        (local latest (state.at_root fresh root))
        (check (and latest (= latest.number current.number) (github.matches latest current)
                    (= latest.merge_base current.merge_base))
               "review changed while fetching; run ReviewRefresh again")
        (local buffers (review-buffers root))
        (refresh-files fresh root latest snapshot)
        (each [_ buf (ipairs buffers)] (vim.cmd.checktime {:args [(tostring buf)]}))
        (vim.notify (.. "Refreshed PR #" latest.number " to " (snapshot.head_sha:sub 1 7))))))

refresh
