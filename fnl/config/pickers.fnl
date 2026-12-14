(import-macros {: lazy-call} :fnl.config.macros)
(local workspaces (require :config.worktrees))
(local wt (require :config.worktrunk))
(local api vim.api)

(local prompts
  {:files "Files> " :files_cwd "Files (cwd)> " :buffers "Buffers> " :jumps "Jumps> "
   :changed_files "Changed files> " :document_symbols "Symbols> "
   :workspace_symbols "Workspace symbols> " :diagnostics_buffer "Diagnostics> "
   :diagnostics_workspace "Workspace diagnostics> " :global_search "Search> "
   :command_palette "Commands> " :definitions "Definitions> "
   :type_definitions "Type definitions> " :implementations "Implementations> "
   :references "References> " :zoxide "Zoxide> " :worktrees "Worktrees> "})

(fn path-contents [path]
  "Read directory entries or a text file up to 10 MiB. Skip missing and binary files."
  (local stat (vim.uv.fs_stat path))
  (if (not stat) nil
      (= stat.type :directory)
      (case (pcall vim.fn.readdir path)
        (true names) (vim.tbl_map vim.fn.strtrans names))
      (and (= stat.type :file) (<= stat.size (* 10 1024 1024)))
      (case (pcall vim.fn.readfile path)
        ;; readfile represents embedded NUL bytes as newlines within a line.
        (true lines) (when (not (: (vim.iter lines) :any #(string.find $1 "\n" 1 true)))
                       (values lines (vim.filetype.match {:filename path}))))))

(fn preview-buffer [contents]
  "Return a preview callback and a cleanup function sharing one scratch buffer per picker."
  (var buf nil)
  (fn preview [item]
    "Show the item's lines and reset highlighting when the filetype changes."
    (local (lines ft) (contents item))
    (if (not lines) {}
        (let [filetype (or ft "")]
          (when (not (and buf (api.nvim_buf_is_loaded buf)))
            (set buf (api.nvim_create_buf false true))
            (tset vim.bo buf :bufhidden :wipe))
          (api.nvim_buf_set_lines buf 0 -1 false lines)
          (when (not= (. vim.bo buf :filetype) filetype)
            (vim.treesitter.stop buf)
            (tset vim.bo buf :syntax "")
            (tset vim.bo buf :filetype filetype))
          {: buf})))
  (fn close []
    "Release the scratch buffer even if the picker only copied its contents."
    (when (and buf (api.nvim_buf_is_valid buf))
      (api.nvim_buf_delete buf {:force true}))
    (set buf nil))
  (values preview close))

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

{:PROMPTS prompts :preview_buffer preview-buffer :path_preview #(preview-buffer path-contents)
 :worktree_status worktree-status :worktree_labels worktree-labels : worktrees
 :files #(pick :files :files {:cwd (workspaces.workspace_root) :hidden true})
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
