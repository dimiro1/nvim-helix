;; Format checkout rows and offer a native menu for switching workspaces.
(fn worktree-status [{: added : deleted : ahead : behind : base}]
  "Summarize nonzero line changes and divergence from the worktree's base branch."
  (local parts [])
  (local diff [])
  (when (> (or added 0) 0) (table.insert diff (.. "+" added)))
  (when (> (or deleted 0) 0) (table.insert diff (.. "-" deleted)))
  (when (> (length diff) 0)
    (table.insert parts (.. (table.concat diff " ") " uncommitted")))
  (local branch (or base "the default branch"))
  (local ahead? (> (or ahead 0) 0))
  (local behind? (> (or behind 0) 0))
  (if (and ahead? behind?) (table.insert parts (.. ahead " ahead, " behind " behind " branch))
      ahead? (table.insert parts (.. ahead " ahead of " branch))
      behind? (table.insert parts (.. behind " behind " branch)))
  (table.concat parts " · "))

(fn current? [path root]
  "Match a supplied checkout root without changing the displayed path of a symlink."
  (when root
    (local normalized (vim.fs.normalize path))
    (= root (or (vim.uv.fs_realpath normalized) normalized))))

(fn worktree-labels [entries current]
  "Align branch names and paths by display width, preserving the order of the checkouts."
  (local widths [0 0])
  (local rows
    (icollect [_ {: branch : head : path} (ipairs entries)]
      (let [row [(or branch head :detached) (vim.fn.fnamemodify path ":~")]]
        (each [col cell (ipairs row)]
          (tset widths col (math.max (. widths col) (vim.fn.strdisplaywidth cell))))
        row)))
  (icollect [i entry (ipairs entries)]
    (let [row (. rows i)
          status (worktree-status entry)]
      (each [col cell (ipairs row)]
        (tset row col (.. cell (string.rep " " (- (. widths col) (vim.fn.strdisplaywidth cell))))))
      (when (current? entry.path current)
        (table.insert row "(current)"))
      (when (not= status "") (table.insert row status))
      (vim.trim (table.concat row "  ")))))

(fn pick []
  "Offer non-bare worktrees and switch only after a selection."
  (local workspaces (require :config.worktrees))
  (local wt (require :config.worktrunk))
  (local (listed err) (wt.list (workspaces.workspace_cwd)))
  (local entries (vim.tbl_filter #(not $1.bare) (or listed [])))
  (if (not listed) (vim.notify (or err "cannot list worktrees") vim.log.levels.ERROR)
      (= 0 (length entries)) (vim.notify "no git worktrees here" vim.log.levels.WARN)
      (let [ui (require :config.picker_ui)
            current (workspaces.canonical (workspaces.current_root))
            labels (worktree-labels entries current)
            items (icollect [i entry (ipairs entries)]
                    {:path entry.path :label (. labels i)})]
        (vim.ui.select items
          {:kind :worktree :prompt ui.PROMPTS.worktrees :format_item #(. $1 :label)}
          (fn [item] (when item (workspaces.switch item.path)))))))

{:status worktree-status :labels worktree-labels : pick}
