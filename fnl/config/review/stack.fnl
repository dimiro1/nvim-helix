;; Describe the GitHub stack response and navigate its ordered pull requests.
(local check (require :config.review.check))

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

{:query stack-query :positive_integer positive-integer? :order_entries order-entries
 :starting_pr starting-pr :adjacent_pr adjacent-pr}
