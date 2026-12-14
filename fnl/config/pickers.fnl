;; Connect picker actions to workspace roots, shortcuts and first visits.
(import-macros {: lazy-call} :fnl.config.macros)
(local workspaces (require :config.worktrees))
(local ui (require :config.picker_ui))
(local prompts ui.PROMPTS)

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
      (when (and current (= (workspaces.canonical entry.path) current))
        (table.insert row "(current)"))
      (when (not= status "") (table.insert row status))
      (vim.trim (table.concat row "  ")))))

(fn worktrees []
  "Offer non-bare worktrees and switch only after a selection."
  (local wt (require :config.worktrunk))
  (local (listed err) (wt.list (workspaces.workspace_cwd)))
  (local entries (vim.tbl_filter #(not $1.bare) (or listed [])))
  (if (not listed) (vim.notify (or err "cannot list worktrees") vim.log.levels.ERROR)
      (= 0 (length entries)) (vim.notify "no git worktrees here" vim.log.levels.WARN)
      (let [current (workspaces.canonical (workspaces.current_root))
            labels (worktree-labels entries current)
            items (icollect [i entry (ipairs entries)]
                    {:path entry.path :label (. labels i)})]
        (vim.ui.select items
          {:kind :worktree :prompt prompts.worktrees :format_item #(. $1 :label)}
          (fn [item] (when item (workspaces.switch item.path)))))))

(fn pick [name method options]
  "Call fzf-lua on demand with the shared prompt and fresh options for this invocation."
  (local opts (or options {}))
  (set opts.prompt (. prompts name))
  ((. (require :fzf-lua) method) opts))

(fn files []
  "Open the file picker at the root of the focused workspace."
  (pick :files :files {:cwd (workspaces.workspace_root) :hidden true}))

(fn setup []
  "Offer files in new workspaces unless the user already chose a first-visit action."
  (when (= nil workspaces.on_first_visit)
    (set workspaces.on_first_visit files)))

{: setup : files
 :PROMPTS prompts :preview_buffer ui.preview_buffer :path_preview ui.path_preview
 :worktree_status worktree-status :worktree_labels worktree-labels : worktrees
 :files_cwd #(pick :files_cwd :files {:cwd (vim.uv.cwd) :hidden true})
 :buffers #(pick :buffers :buffers)
 :jumps #(pick :jumps :jumps)
 :changed_files #(pick :changed_files :git_status {:cwd (workspaces.workspace_root)})
 :document_symbols #(pick :document_symbols :lsp_document_symbols)
 :workspace_symbols #(pick :workspace_symbols :lsp_live_workspace_symbols)
 :diagnostics_buffer #(pick :diagnostics_buffer :diagnostics_document)
 :diagnostics_workspace #(pick :diagnostics_workspace :diagnostics_workspace)
 :global_search #(pick :global_search :live_grep {:cwd (workspaces.workspace_root)})
 :definitions #(pick :definitions :lsp_definitions {:jump1 true})
 :type_definitions #(pick :type_definitions :lsp_typedefs {:jump1 true})
 :implementations #(pick :implementations :lsp_implementations {:jump1 true})
 :references #(pick :references :lsp_references {:jump1 false})
 :resume (lazy-call :fzf-lua :resume)
 :command_palette (lazy-call :config.commands :pick)
 :directories (lazy-call :config.explorer :directories)
 :explorer_buffer_dir (lazy-call :config.explorer :explorer_buffer_dir)
 :zoxide (lazy-call :config.zoxide :pick)}
