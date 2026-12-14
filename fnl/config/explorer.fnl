;; Browse directories and search the workspace while respecting Git ignores.
(import-macros {: async-fn} :fnl.config.macros)
(local async (require :config.async))
(var scan nil)

(async-fn directory-entries [root]
  "List unique directories using NUL-delimited paths so filenames may contain newlines."
  (let [files (async.checked [:rg "--files" "--hidden" "-g" "!.git" "-0"] {:cwd root} 1)
        dirs {}]
    (each [path (vim.gsplit files.stdout "\0" {:plain true :trimempty true})]
      (tset dirs (vim.fs.dirname path) true))
    (doto (vim.tbl_keys dirs) (table.sort))))

(fn dir-entries [dir]
  "List the parent, sorted directories and sorted files, skipping .git and ignored names."
  (local git (require :config.git))
  (local names (icollect [name (vim.fs.dir dir)] (when (not= name ".git") name)))
  (local ignored (git.ignored dir names))
  (local dirs [])
  (local files [])
  (each [_ name (ipairs names)]
    (when (not (. ignored name))
      (if (= 1 (vim.fn.isdirectory (vim.fs.joinpath dir name)))
          (table.insert dirs (.. name "/"))
          (table.insert files name))))
  (table.sort dirs)
  (table.sort files)
  (doto ["../"] (vim.list_extend dirs) (vim.list_extend files)))

(fn edit [path]
  "Open a file or directory literally, including spaces, # and | in its name."
  (vim.cmd.edit {:args [path] :magic {:file false :bar false}}))

(fn browse [path]
  "Preview one directory level and release the preview before opening the selection."
  (local dir (vim.fs.normalize path {:plain true}))
  (local ui (require :config.picker_ui))
  (local (preview close-preview) (ui.path_preview))
  (vim.ui.select (dir-entries dir)
    {:kind :explorer :prompt (.. (vim.fn.fnamemodify dir ":~") "/")
     :format_item vim.fn.strtrans :preview_item #(preview (vim.fs.joinpath dir $1))}
    (fn [entry]
      (close-preview)
      (when entry
        (local target (vim.fs.joinpath dir entry))
        (if (vim.endswith entry "/") (browse target) (edit target))))))

(fn pick-directory [root entries]
  "Open the selected directory relative to the workspace that was scanned."
  (vim.ui.select entries
    {:kind :directories :prompt (.. (vim.fn.fnamemodify root ":~") "/**/")
     :format_item vim.fn.strtrans}
    (fn [dir] (when dir (browse (vim.fs.joinpath root dir))))))

(local explorer {:directory_entries directory-entries :dir_entries dir-entries :explorer browse})

(fn directories []
  "Start a workspace scan. Only the latest request in the original window may open a picker."
  (local workspaces (require :config.worktrees))
  (local root (workspaces.workspace_root))
  (local win (vim.api.nvim_get_current_win))
  (local previous scan)
  (local task (explorer.directory_entries root))
  ;; Closing the previous task can immediately run its completion callback.
  (set scan task)
  (when previous (previous:close))
  (task:on_complete
    (fn [err entries]
      (when (= scan task)
        (set scan nil)
        (when (and (= win (vim.api.nvim_get_current_win)) (= root (workspaces.workspace_root)))
          (if err (vim.notify (tostring err) vim.log.levels.ERROR)
              (> (length entries) 0) (pick-directory root entries))))))
  task)

(fn explorer-buffer-dir []
  "Browse the focused buffer's directory in the picker."
  (local workspaces (require :config.worktrees))
  (browse (workspaces.buffer_dir)))

(fn browse-workspace []
  "Open the workspace root with Neovim's built-in directory browser."
  (local workspaces (require :config.worktrees))
  (edit (workspaces.workspace_root)))

(doto explorer
  (tset :directories directories)
  (tset :explorer_buffer_dir explorer-buffer-dir)
  (tset :browse_workspace browse-workspace))
