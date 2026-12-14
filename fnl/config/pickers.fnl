;; Declare fuzzy pickers and connect native menus and workspace first visits.
(local ui (require :config.picker_ui))
(local prompts (vim.deepcopy ui.PROMPTS))

(fn delegate [module method]
  "Load an action's owner on first use and forward any arguments to it."
  (fn [...] ((. (require module) method) ...)))

(local pickers
  {:PROMPTS prompts :preview_buffer ui.preview_buffer :path_preview ui.path_preview
   :worktree_status (delegate :config.worktree_picker :status)
   :worktree_labels (delegate :config.worktree_picker :labels)
   :worktrees (delegate :config.worktree_picker :pick)
   :command_palette (delegate :config.commands :pick)
   :directories (delegate :config.explorer :directories)
   :explorer_buffer_dir (delegate :config.explorer :explorer_buffer_dir)
   :zoxide (delegate :config.zoxide :pick)
   :resume (delegate :fzf-lua :resume)})

(local workspace-root (delegate :config.worktrees :workspace_root))

(fn fzf [name label method options]
  "Register a prompt and an action that builds fresh fzf-lua options on every call."
  (assert (not (or (= name :setup) (. pickers name) (. prompts name))) (.. "Duplicate picker " name))
  (assert (or (= options nil) (= (type options) :function))
          (.. "Expected an options function for " name))
  (tset prompts name (.. label "> "))
  (fn open []
    "Read dynamic options before handing this invocation to the provider."
    (local opts (if options (options) {}))
    (set opts.prompt (. prompts name))
    ((. (require :fzf-lua) method) opts))
  (tset pickers name open)
  open)

(local first-visit (fzf :files "Files" :files #{:cwd (workspace-root) :hidden true}))
(fzf :files_cwd "Files (cwd)" :files #{:cwd (vim.uv.cwd) :hidden true})
(fzf :buffers "Buffers" :buffers)
(fzf :jumps "Jumps" :jumps)
(fzf :changed_files "Changed files" :git_status #{:cwd (workspace-root)})
(fzf :global_search "Search" :live_grep #{:cwd (workspace-root)})

(fzf :document_symbols "Symbols" :lsp_document_symbols)
(fzf :workspace_symbols "Workspace symbols" :lsp_live_workspace_symbols)
(fzf :diagnostics_buffer "Diagnostics" :diagnostics_document)
(fzf :diagnostics_workspace "Workspace diagnostics" :diagnostics_workspace)
(fzf :definitions "Definitions" :lsp_definitions #{:jump1 true})
(fzf :type_definitions "Type definitions" :lsp_typedefs #{:jump1 true})
(fzf :implementations "Implementations" :lsp_implementations #{:jump1 true})
(fzf :references "References" :lsp_references #{:jump1 false})

(fn pickers.setup []
  "Offer files in new workspaces unless the user already chose a first-visit action."
  (local workspaces (require :config.worktrees))
  (when (= nil workspaces.on_first_visit)
    (set workspaces.on_first_visit first-visit)))

pickers
