;; Connect picker actions to workspace roots, shortcuts and first visits.
(import-macros {: lazy-call} :fnl.config.macros)
(local workspaces (require :config.worktrees))
(local ui (require :config.picker_ui))
(local worktree-picker (require :config.worktree_picker))
(local prompts ui.PROMPTS)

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
 :worktree_status worktree-picker.status :worktree_labels worktree-picker.labels
 :worktrees worktree-picker.pick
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
