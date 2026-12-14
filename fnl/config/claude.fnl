;; Resume an active Claude terminal in the workspace the user enters.
(import-macros {: augroup} :fnl.config.macros)

(fn running []
  "Return the Claude terminal module if it has an active buffer."
  (local (ok terminal) (pcall require :claudecode.terminal))
  (when (and ok (terminal.get_active_terminal_bufnr)) terminal))

;; Remember the pending restart even if setup runs during WorkspaceSave.
(var resume false)

(fn setup []
  "Restart an active Claude terminal with the destination workspace's conversation."
  (augroup :config.claude
    (autocmd :User {:pattern :WorkspaceLeave} []
      ;; Close before saving so the terminal stays out of the session.
      (local terminal (running))
      (set resume (not= terminal nil))
      (when terminal (terminal.close)))

    (autocmd :User {:pattern :WorkspaceEnter} []
      (when resume
        (set resume false)
        (local terminal (require :claudecode.terminal))
        (terminal.ensure_visible nil "--continue")
        ;; Hide the window while keeping the process available to :ClaudeCode.
        (terminal.simple_toggle)))))

{: setup : running}
