;; Look up pull requests and stack order and approve the reviewed commit.
(local github (require :config.github))
(local {: check : current :check_worktree check-worktree} (require :config.review.state))

(local stack-query "query($id: ID!, $after: String) {
  node(id: $id) {
    ... on PullRequestStack {
      number size
      entries(first: 100, after: $after) {
        nodes { position pullRequest { number state } }
        pageInfo { hasNextPage endCursor }
      }
    }
  }
}")

(fn positive-integer? [n]
  "Check whether a number can identify a pull request or stack position."
  (and (= :number (type n)) (> n 0) (= 0 (% n 1))))

(fn order-entries [nodes size]
  "Validate stack positions including closed PRs and order entries independently of page order."
  (check (and (or (= size 0) (positive-integer? size))
              (= (type nodes) :table) (= (length nodes) size))
         "incomplete stack response")
  (local ordered [])
  (local numbers {})
  (each [_ {: position :pullRequest pr} (ipairs nodes)]
    (check (and (positive-integer? position) (<= position size) (not (. ordered position)))
           "invalid or duplicate stack position")
    (check (and (= (type pr) :table) (positive-integer? pr.number) (not (. numbers pr.number)))
           "missing or duplicate PR in stack")
    (check (or (= pr.state :OPEN) (= pr.state :CLOSED) (= pr.state :MERGED)) "invalid PR state")
    (tset ordered position {:number pr.number :state pr.state})
    (tset numbers pr.number true))
  ordered)

(fn position-of [entries number]
  "Find a pull request by number in the ordered stack."
  (accumulate [pos nil i pr (ipairs entries)]
    (or pos (and (= pr.number number) i))))

(fn find-open [entries start step]
  "Search from a position in either direction, skipping closed and merged pull requests."
  (var i start)
  (while (and (. entries i) (not= :OPEN (. entries i :state)))
    (set i (+ i step)))
  (?. entries i :number))

(fn starting-pr [entries requested saved]
  "Start at the requested or saved entry and fall back to an open neighbor."
  (local wanted (or requested saved))
  (local start (if wanted
                   (check (position-of entries wanted)
                          (.. "PR #" wanted " does not belong to this stack; choose a starting PR"))
                   1))
  (when requested (check (= :OPEN (. entries start :state)) "starting PR is not open"))
  (find-open entries start 1))

(fn adjacent-pr [entries number step]
  "Return the next open pull request in the requested direction without wrapping."
  (local pos (check (position-of entries number)
                    "current PR no longer belongs to this stack; choose a starting PR"))
  (find-open entries (+ pos step) step))

(fn repository [data root]
  "Cache the origin repository in review state for offline use."
  (when (not data.github) (set data.github (github.repository root)))
  data.github)

(fn stack-page [repo root info cursor]
  "Fetch a page and verify that it still belongs to the requested stack."
  (local page (github.graphql repo root stack-query {:id info.node_id :after cursor}))
  (local value (?. page :node))
  (check (and (= (type value) :table) (= value.number info.number) (= (type value.entries) :table))
         "invalid stack entries response")
  value)

(fn stack [data root number]
  "Collect and validate all pages of a stack before navigating it."
  (local repo (repository data root))
  (local info (github.api repo (.. "stacks/" number) root))
  (check (and (= info.number number) (= :string (type info.node_id))) "invalid stack response")
  (local nodes [])
  (local seen {})
  (var cursor nil)
  (var size nil)
  (var more true)
  (while more
    (local value (stack-page repo root info cursor))
    (check (or (not size) (= size value.size)) "stack changed while fetching; retry the command")
    (set size value.size)
    (check (= (type value.entries.nodes) :table) "missing stack entries")
    (vim.list_extend nodes value.entries.nodes)
    (local paging value.entries.pageInfo)
    (check (and (= (type paging) :table) (= (type paging.hasNextPage) :boolean))
           "invalid stack pagination")
    (set more paging.hasNextPage)
    (when more
      (set cursor paging.endCursor)
      (check (and (= (type cursor) :string) (not= cursor "") (not (. seen cursor)))
             "invalid stack cursor")
      (tset seen cursor true)))
  (order-entries nodes size))

(fn sha? [value]
  "Recognize full hexadecimal Git SHA-1 and SHA-256 object IDs."
  (and (= (type value) :string) (or (= (length value) 40) (= (length value) 64))
       (value:match "^%x+$")))

(fn snapshot [data root number]
  "Return the validated head and base commit IDs of a pull request."
  (local pr (github.api (repository data root) (.. "pulls/" number) root))
  (check (and (= pr.number number) (= (type pr.head) :table) (= (type pr.base) :table)
              (sha? pr.head.sha) (sha? pr.base.sha)) "invalid PR response")
  {:head_sha pr.head.sha :base_sha pr.base.sha})

(fn matches [a b]
  "Check whether both sides of a review snapshot are unchanged."
  (and (= a.head_sha b.head_sha) (= a.base_sha b.base_sha)))

(fn approve [data root review]
  "Approve the exact reviewed head only if the remote head and base still match."
  (check-worktree data review)
  (check (matches review (snapshot data root review.number))
         (string.format "The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving"
                        review.number))
  ;; Pin approval to the reviewed commit even if someone pushes during submission.
  (local approval (github.api (repository data root) (.. "pulls/" review.number "/reviews") root
                              "--method" :POST "-f" "event=APPROVE" "-f" (.. "commit_id=" review.head_sha)))
  (check (and (= approval.state :APPROVED) (= approval.commit_id review.head_sha))
         "GitHub did not confirm the approval for the reviewed commit")
  (vim.notify (.. "Approved PR #" review.number) vim.log.levels.INFO))

(fn open []
  "Open the current pull request using saved repository metadata."
  (local (review data) (current))
  (local repo (?. data :github))
  (if (not review)
      (vim.notify "review: this workspace is not a PR review" vim.log.levels.ERROR)
      (not (and repo (= :string (type repo.host)) (= :string (type repo.name))))
      (vim.notify "review: GitHub repository metadata is unavailable" vim.log.levels.ERROR)
      (let [url (.. "https://" repo.host "/" repo.name "/pull/" review.number)
            (_ err) (vim.ui.open url)]
        (when err
          (vim.notify (.. "review: cannot open pull request: " err) vim.log.levels.ERROR)))))

{:stack_query stack-query :positive_integer positive-integer? :order_entries order-entries
 :starting_pr starting-pr :adjacent_pr adjacent-pr : stack : snapshot : matches : approve : open}
