;; Request review data from GitHub and approve only the reviewed commit.
(local github (require :config.github))
(local check (require :config.review.check))
(local stack-info (require :config.review.stack))

(fn repository [data root]
  "Cache the origin repository in review state for offline use."
  (when (not data.github) (set data.github (github.repository root)))
  data.github)

(fn stack-page [repo root info cursor]
  "Fetch a page and verify that it still belongs to the requested stack."
  (local page (github.graphql repo root stack-info.query {:id info.node_id :after cursor}))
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
  (stack-info.order_entries nodes size))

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
  (check (matches review (snapshot data root review.number))
         (string.format "The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving"
                        review.number))
  ;; Pin approval to the reviewed commit even if someone pushes during submission.
  (local approval (github.api (repository data root) (.. "pulls/" review.number "/reviews") root
                              "--method" :POST "-f" "event=APPROVE" "-f" (.. "commit_id=" review.head_sha)))
  (check (and (= approval.state :APPROVED) (= approval.commit_id review.head_sha))
         "GitHub did not confirm the approval for the reviewed commit")
  (vim.notify (.. "Approved PR #" review.number) vim.log.levels.INFO))

{: stack : snapshot : matches : approve}
