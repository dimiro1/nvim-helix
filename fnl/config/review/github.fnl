(local git (require :config.review.git))
(local {: check : decode : current :check_worktree check-worktree} (require :config.review.state))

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
  (and (= :number (type n)) (> n 0) (= 0 (% n 1))))

;; Stack positions include closed PRs. Neither page order nor PR numbers
;; determine which review comes next.
(fn order-entries [nodes size]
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
  (accumulate [pos nil i pr (ipairs entries)]
    (or pos (and (= pr.number number) i))))

(fn find-open [entries start step]
  (var i start)
  (while (and (. entries i) (not= :OPEN (. entries i :state)))
    (set i (+ i step)))
  (?. entries i :number))

(fn starting-pr [entries requested saved]
  (local wanted (or requested saved))
  (local start (if wanted
                   (check (position-of entries wanted)
                          (.. "PR #" wanted " does not belong to this stack; choose a starting PR"))
                   1))
  (when requested (check (= :OPEN (. entries start :state)) "starting PR is not open"))
  (find-open entries start 1))

(fn adjacent-pr [entries number step]
  (local pos (check (position-of entries number)
                    "current PR no longer belongs to this stack; choose a starting PR"))
  (find-open entries (+ pos step) step))

(fn repository [data root]
  (when (not data.github)
    (local repo (decode (vim.async.await (git.resolve_origin root))))
    (local host (and (= (type repo.url) :string) (repo.url:match "^https?://([^/]+)")))
    (check (and host (= :string (type repo.nameWithOwner))
                (repo.nameWithOwner:match "^[%w_.-]+/[%w_.-]+$"))
           "invalid GitHub repository response")
    (set data.github {: host :name repo.nameWithOwner}))
  data.github)

(fn api [repo endpoint root ...]
  (decode (git.command [:gh :api "--hostname" repo.host
                        "-H" "Accept: application/vnd.github+json" "-H" "X-GitHub-Api-Version: 2026-03-10"
                        (.. "repos/" repo.name "/" endpoint) ...] root)))

(fn stack-page [repo root info cursor]
  (local argv [:gh :api "--hostname" repo.host :graphql
               "-f" (.. "query=" stack-query) "-f" (.. "id=" info.node_id)])
  (when cursor (vim.list_extend argv ["-f" (.. "after=" cursor)]))
  (local page (decode (git.command argv root)))
  (check (not page.errors) "GitHub GraphQL returned errors")
  (local value (?. page :data :node))
  (check (and (= (type value) :table) (= value.number info.number) (= (type value.entries) :table))
         "invalid stack entries response")
  value)

(fn stack [data root number]
  (local repo (repository data root))
  (local info (api repo (.. "stacks/" number) root))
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
  (and (= (type value) :string) (or (= (length value) 40) (= (length value) 64))
       (value:match "^%x+$")))

(fn snapshot [data root number]
  (local pr (api (repository data root) (.. "pulls/" number) root))
  (check (and (= pr.number number) (= (type pr.head) :table) (= (type pr.base) :table)
              (sha? pr.head.sha) (sha? pr.base.sha)) "invalid PR response")
  {:head_sha pr.head.sha :base_sha pr.base.sha})

(fn matches [a b] (and (= a.head_sha b.head_sha) (= a.base_sha b.base_sha)))

(fn approve [data root review]
  (check-worktree data review)
  (check (matches review (snapshot data root review.number))
         (string.format "The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving"
                        review.number))
  ;; Pin approval to the reviewed commit even if someone pushes during submission.
  (local approval (api (repository data root) (.. "pulls/" review.number "/reviews") root
                       "--method" :POST "-f" "event=APPROVE" "-f" (.. "commit_id=" review.head_sha)))
  (check (and (= approval.state :APPROVED) (= approval.commit_id review.head_sha))
         "GitHub did not confirm the approval for the reviewed commit")
  (vim.notify (.. "Approved PR #" review.number) vim.log.levels.INFO))

(fn open []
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
