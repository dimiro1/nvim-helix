;; Save and restore one Neovim session per workspace when switching roots.
(local api vim.api)
(local escape vim.fn.fnameescape)

(fn emit [event data]
  "Notify workspace integrations through a native User event."
  (api.nvim_exec_autocmds :User {:pattern event : data :modeline false}))

(fn buffer-dir [handle]
  "Return the file's parent, the browsed directory or the cwd for an unnamed buffer."
  (local buf (or handle 0))
  (local name (api.nvim_buf_get_name buf))
  (if (= name "") (assert (vim.uv.cwd))
      (= (. vim.bo buf :filetype) :directory) (vim.fs.normalize name {:plain true})
      (vim.fs.dirname name)))

(fn workspace-root []
  "Find the picker root from the focused buffer, even when browsing another repository."
  (local dir (buffer-dir))
  (or (vim.fs.root dir ".git")
      (and (= vim.bo.filetype :directory) dir)
      (assert (vim.uv.cwd))))

(fn workspace-cwd []
  "Keep worktree operations anchored to the window cwd while browsing directories."
  (if (= vim.bo.filetype :directory) (vim.fn.getcwd 0) (assert (vim.uv.cwd))))

(fn current-root []
  "Find the Git root that owns the current session, falling back to the workspace cwd."
  (local cwd (workspace-cwd))
  (or (vim.fs.root cwd ".git") cwd))

(fn canonical [path]
  "Resolve symlinks for workspace identity and keep a normalized path for a removed worktree."
  (local normalized (vim.fs.normalize path))
  (or (vim.uv.fs_realpath normalized) normalized))

(fn session-file [root]
  "Return the session path for root, creating the state directory on first use."
  (local dir (.. (vim.fn.stdpath :state) "/worktrees"))
  (vim.fn.mkdir dir :p)
  (.. dir "/" (string.gsub (canonical root) "[/\\:]" "%%") ".vim"))

(fn save-session [root]
  "Let integrations prepare the layout before saving it with :mksession."
  (emit :WorkspaceSave {:root (canonical root)})
  (vim.cmd (.. "mksession! " (escape (session-file root))))
  nil)

(fn delete-session [root]
  "Discard a workspace's saved layout without changing any buffers."
  (vim.fn.delete (session-file root))
  nil)

(fn home-path [path]
  "Spell a home-relative filename the way :mksession writes it."
  (escape (vim.fn.fnamemodify path ":~")))

(fn relocate-paths [content old new]
  "Rewrite Ex-escaped, literal and home-relative paths without rewriting a replacement."
  (local paths [[(escape old) (escape new)] [old new] [(home-path old) (home-path new)]])
  (fn rewrite [text index]
    "Try the remaining spellings only in the gaps between matches."
    (case (. paths index)
      [before after]
      (let [parts (vim.split text before {:plain true})]
        (table.concat (vim.tbl_map #(rewrite $1 (+ index 1)) parts) after))
      _ text))
  (rewrite content 1))

(fn move-session [old new]
  "Move a saved layout after relocation. Keep the original if the new session cannot be written."
  (local source (session-file old))
  (local target (session-file new))
  (if (or (= source target) (= 0 (vim.fn.filereadable source))) true
      (let [content (table.concat (vim.fn.readfile source) "\n")
            lines (vim.split (relocate-paths content old new) "\n" {:plain true})]
        (case (pcall vim.fn.writefile lines target)
          (true 0) (do (vim.fn.delete source) true)
          _ (values nil "cannot relocate workspace session")))))

(fn modified-buffers []
  "Return the handles of listed buffers with unsaved edits."
  (icollect [_ buf (ipairs (api.nvim_list_bufs))]
    (let [opts (. vim.bo buf)]
      (when (and opts.buflisted opts.modified) buf))))

(local workspaces
  {:buffer_dir buffer-dir :workspace_root workspace-root :workspace_cwd workspace-cwd
   :current_root current-root : canonical :session_file session-file
   :save_session save-session :move_session move-session :delete_session delete-session
   :modified_buffers modified-buffers :on_first_visit nil})

(fn setup [opts]
  "Choose the action for new workspaces and keep it when setup is called without options."
  (when (?. opts :on_first_visit)
    (set workspaces.on_first_visit opts.on_first_visit)))

(fn refuse [message]
  "Report why a switch cannot start and return false to the caller."
  (vim.notify message vim.log.levels.ERROR)
  false)

(fn enter [from target leave visit]
  "Check both workspaces, leave the old layout, then restore the target or run its first visit."
  (if (> (length (modified-buffers)) 0)
      (refuse "unsaved buffers — write or discard them before switching worktrees")
      (not= 1 (vim.fn.isdirectory target))
      (refuse (.. "worktree directory is unavailable at " target))
      (let [data {: from :to target}]
        (emit :WorkspaceLeave data)
        (leave from)
        (vim.cmd "silent! %bdelete")
        ;; :cd also updates Zoxide and the statusline through DirChanged.
        (vim.cmd.cd (escape target))
        (local session (session-file target))
        (local first-visit (or visit workspaces.on_first_visit))
        (if (= 1 (vim.fn.filereadable session))
            (vim.cmd (.. "silent! source " (escape session)))
            first-visit (first-visit))
        (emit :WorkspaceEnter data)
        true)))

(fn switch [target visit]
  "Save and switch workspaces. Staying in the same workspace always succeeds."
  (local from (canonical (current-root)))
  (local to (canonical target))
  (or (= from to) (enter from to save-session visit)))

(fn evacuate [gone target]
  "Leave a removed worktree and discard its session only when the switch can proceed."
  (enter (canonical gone) (canonical target) delete-session nil))

(doto workspaces
  (tset :setup setup)
  (tset :switch switch)
  (tset :evacuate evacuate))
