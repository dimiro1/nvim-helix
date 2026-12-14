;; Coordinate review commands and keep only one review operation active.
(import-macros {: augroup : defcommand} :fnl.config.macros)
(local state (require :config.review.state))
(local stack (require :config.review.stack))
(local worktree (require :config.review.worktree))
(local check state.check)

;; Lua callers observe busy and can replace the first-visit picker.
(local review {:busy false :on_first_visit nil
               :current state.current :remember state.remember :save_session state.save_session
               :branch_name worktree.branch_name :stack_query stack.query
               :order_entries stack.order_entries :starting_pr stack.starting_pr
               :adjacent_pr stack.adjacent_pr})

(fn report [err]
  "Show a review error in Neovim."
  (vim.notify (.. "review: " (tostring err)) vim.log.levels.ERROR))

(fn run [action]
  "Run one review task at a time and clear the busy flag on success or failure."
  (if review.busy
      (vim.notify "a review command is already running" vim.log.levels.WARN)
      (do
        (set review.busy true)
        (local task (vim.async.run action))
        (task:on_complete
          (fn [err]
            (set review.busy false)
            (when err (report err))))))
  nil)

(fn with-workspace [action]
  "Reject unsaved edits before switching, refreshing or removing a review."
  (run (fn []
         (local root (state.root))
         (state.unchanged root)
         (action (state.read root) root))))

(fn review-pr [number]
  "Open an isolated workspace for the requested pull request."
  (with-workspace
    (fn [data root]
      (worktree.enter data root number nil review.on_first_visit))))

(fn review-stack [number from]
  "Open the requested stack at an explicit, saved or first open pull request."
  (with-workspace
    (fn [data root]
      (local github (require :config.review.github))
      (local entries (github.stack data root number))
      (local saved (?. data :stacks (tostring number) :current_pr))
      (local pr (stack.starting_pr entries from saved))
      (check pr "no open PRs remain in this stack")
      (worktree.enter data root pr number review.on_first_visit))))

(fn stack-step [step edge]
  "Move to an open neighbor or report that the stack boundary was reached."
  (with-workspace
    (fn [data root]
      (local current (state.at_root data root))
      (local number (?. current :context :stack))
      (check number "this workspace is not a stack review")
      (local github (require :config.review.github))
      (local pr (stack.adjacent_pr (github.stack data root number) current.number step))
      (if pr (worktree.enter data root pr number review.on_first_visit)
          (vim.notify edge vim.log.levels.INFO)))))

(fn stack-next []
  "Continue to the next open pull request in this stack."
  (stack-step 1 "end of review stack"))
(fn stack-prev []
  "Return to the previous open pull request in this stack."
  (stack-step -1 "start of review stack"))
(fn refresh []
  "Update the current review from its remote snapshot."
  (with-workspace (require :config.review.refresh)))
(fn done []
  "Return to the original workspace and remove the current review checkout."
  (with-workspace worktree.done))

(fn open []
  "Open the current pull request using saved repository metadata."
  (local (current data) (state.current))
  (local repo (?. data :github))
  (if (not current)
      (vim.notify "review: this workspace is not a PR review" vim.log.levels.ERROR)
      (not (and repo (= :string (type repo.host)) (= :string (type repo.name))))
      (vim.notify "review: GitHub repository metadata is unavailable" vim.log.levels.ERROR)
      (let [url (.. "https://" repo.host "/" repo.name "/pull/" current.number)
            (_ err) (vim.ui.open url)]
        (when err
          (vim.notify (.. "review: cannot open pull request: " err) vim.log.levels.ERROR)))))

(fn approve []
  "Approve the current review without switching worktrees or requiring Worktrunk."
  (run (fn []
         (local root (state.root))
         (local data (state.read root))
         (local current (check (state.at_root data root) "this workspace is not a PR review"))
         (state.check_worktree data current)
         (local github (require :config.review.github))
         (github.approve data root current))))

(fn arguments [limit]
  "Build a parser for a positive pull request number or a stack number and optional PR."
  (fn [words]
    (if (not (<= 1 (length words) limit))
        (values nil (if (= limit 1) "expected a PR number"
                        "expected a stack number and optional PR number"))
        (let [numbers (icollect [_ word (ipairs words)]
                        (let [n (tonumber word)]
                          (when (and (word:match "^%d+$") (stack.positive_integer n)) n)))]
          (if (= (length numbers) (length words)) numbers
              (values nil "review numbers must be positive integers"))))))

(defcommand ReviewPR "Review a GitHub PR as uncommitted changes"
  [args {:nargs "+" :parse (arguments 1)}]
  (review-pr (. args 1)))

(defcommand ReviewStack "Review a GitHub stack, optionally starting at a PR"
  [args {:nargs "+" :parse (arguments 2)}]
  (review-stack (. args 1) (. args 2)))

(fn report-errors [action]
  "Report a session hook failure without aborting the editor event."
  (local (ok err) (pcall action))
  (when (not ok) (report err)))

(fn setup [opts]
  "Register review commands and hooks, optionally choosing what opens in a new review."
  (when (?. opts :on_first_visit)
    (set review.on_first_visit opts.on_first_visit))
  (ReviewPR.setup)
  (ReviewStack.setup)
  (local command vim.api.nvim_create_user_command)
  (command :ReviewApprove approve {:desc "Approve the current review pull request without comments"})
  (command :ReviewStackNext stack-next {:desc "Save this review and open the next open PR in its stack"})
  (command :ReviewStackPrev stack-prev {:desc "Save this review and open the previous open PR in its stack"})
  (command :ReviewOpen open {:desc "Open the current review pull request in the browser"})
  (command :ReviewRefresh refresh {:desc "Fetch and refresh the current PR review snapshot"})
  (command :ReviewDone done {:desc "Return to the original workspace and remove this PR review worktree"})
  ;; Let the switch finish persisting context before updating stack progress.
  (augroup :review_sessions
    (autocmd :DirChanged {} [] (vim.schedule (fn [] (report-errors state.remember))))
    (autocmd :VimLeavePre {} [] (report-errors state.save_session))))

(doto review
  (tset :setup setup)
  (tset :review_pr review-pr)
  (tset :review_stack review-stack)
  (tset :stack_next stack-next)
  (tset :stack_prev stack-prev)
  (tset :open open)
  (tset :approve approve)
  (tset :refresh refresh)
  (tset :done done))
