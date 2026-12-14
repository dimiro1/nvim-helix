;; Exercise pull request and stack reviews with local Git and a simulated gh.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local review (require :config.review))
(local {: eq : contains} (dofile "tests/helpers/expect.lua"))
(local child (test.new_child_neovim))
(local T (test.new_set))

(deftest T "setup registers eight native commands and one copy of each session hook"
  (review.setup)
  (review.setup)
  (local commands (vim.api.nvim_get_commands []))
  (each [_ name
   (ipairs
     [:ReviewPR :ReviewStack :ReviewStackNext :ReviewStackPrev :ReviewApprove
      :ReviewOpen :ReviewRefresh :ReviewDone])]
    (local cmd (assert (. commands name) name))
    (eq cmd.nargs (or (and (or (= name :ReviewPR) (= name :ReviewStack)) "+") "0"))
    (eq (and (= (type cmd.desc) :string) (not= (cmd.desc:find "%S") nil)) true))
  (each [_ event (ipairs [:DirChanged :VimLeavePre])]
    (eq (length (vim.api.nvim_get_autocmds {:group :review_sessions : event})) 1)))

(fn entries []
  "Build example review entries for the selection tests."
  [{:position 3 :pullRequest {:number 141 :state :OPEN}}
   {:position 1 :pullRequest {:number 125 :state :OPEN}}
   {:position 2 :pullRequest {:number 103 :state :CLOSED}}])

(set T.ordering (test.new_set))

(deftest T.ordering "uses explicit positions rather than PR numbers or response order"
  (eq (review.order_entries (entries) 3)
    [{:number 125 :state :OPEN} {:number 103 :state :CLOSED}
     {:number 141 :state :OPEN}]))

(deftest T.ordering "rejects incomplete pages"
  (eq (pcall review.order_entries (entries) 4) false))

(deftest T.ordering "rejects duplicate positions"
  (local nodes (entries))
  (tset (. nodes 3) :position 1)
  (eq (pcall review.order_entries nodes 3) false))

(deftest T.ordering "rejects missing PRs"
  (local nodes (entries))
  (tset (. nodes 2) :pullRequest nil)
  (eq (pcall review.order_entries nodes 3) false))

(deftest T.ordering "rejects duplicate PR numbers"
  (local nodes (entries))
  (tset (. nodes 2 :pullRequest) :number 141)
  (eq (pcall review.order_entries nodes 3) false))

(deftest T.ordering "rejects unknown states"
  (local nodes (entries))
  (tset (. nodes 1 :pullRequest) :state :unknown)
  (eq (pcall review.order_entries nodes 3) false))

(deftest T.ordering "accepts an empty stack"
  (eq (review.order_entries [] 0) []))

(local adjacent-pr (test.new_set))
(tset T "adjacent PR" adjacent-pr)

(deftest adjacent-pr "steps over closed PRs in either direction"
  (local ordered (review.order_entries (entries) 3))
  (eq
    [(review.adjacent_pr ordered 125 1) (review.adjacent_pr ordered 141 -1)]
    [141 125]))

(deftest adjacent-pr "is nil past either end of the stack"
  (local ordered (review.order_entries (entries) 3))
  (eq
    [(= (review.adjacent_pr ordered 141 1) nil)
     (= (review.adjacent_pr ordered 125 -1) nil)]
    [true true]))

(deftest adjacent-pr "rejects a PR outside the stack"
  (local (ok err)
    (pcall review.adjacent_pr (review.order_entries (entries) 3) 999 1))
  (eq [ok (not= (string.find (tostring err) "no longer belongs" 1 true) nil)]
    [false true]))

(local starting-pr (test.new_set))
(tset T "starting PR" starting-pr)

(deftest starting-pr "starts at the first open PR"
  (eq (review.starting_pr (review.order_entries (entries) 3)) 125))

(deftest starting-pr "explicit PR overrides saved progress"
  (eq (review.starting_pr (review.order_entries (entries) 3) 125 141) 125))

(deftest starting-pr "resumes by PR number"
  (eq (review.starting_pr (review.order_entries (entries) 3) nil 141) 141))

(deftest starting-pr "advances past a closed saved PR"
  (eq (review.starting_pr (review.order_entries (entries) 3) nil 103) 141))

(deftest starting-pr "rejects a PR outside the stack"
  (eq (pcall review.starting_pr (review.order_entries (entries) 3) 999) false))

(deftest starting-pr "rejects an explicitly closed PR"
  (eq (pcall review.starting_pr (review.order_entries (entries) 3) 103) false))

(deftest starting-pr "returns nothing after the final open PR closes"
  (local nodes (entries))
  (tset (. nodes 1 :pullRequest) :state :MERGED)
  (eq (review.starting_pr (review.order_entries nodes 3) nil 141) nil))

(local branch-name (test.new_set))
(tset T "branch name" branch-name)

(deftest branch-name "uses the plain name when it is free"
  (eq (review.branch_name 125 [:main :review-pr-12 :review-pr-1250]) :review-pr-125))

(deftest branch-name "suffixes a name an existing branch already uses"
  (eq (review.branch_name 125 [:main :review-pr-125]) :review-pr-125-2))

(deftest branch-name "skips every taken suffix"
  (eq
    (review.branch_name 125 [:review-pr-125-2 :review-pr-125 :review-pr-125-3])
    :review-pr-125-4))

(deftest branch-name "fills the first gap in the suffixes"
  (eq (review.branch_name 125 [:review-pr-125 :review-pr-125-3]) :review-pr-125-2))

(fn start-review []
  "Start a child with a local repository, fake GitHub responses and real Worktrunk."
  (eq (vim.fn.executable :wt) 1 {:fail_reason "Worktrunk is required for review integration tests"})
  (local help (: (vim.system [:wt "--help"] {:text true}) :wait))
  (assert (string.find (or help.stdout "") "worktrunk.dev" 1 true) "wt must be Worktrunk")
  (child.restart ["-u" "init.lua"])
  (child.lua_func
    (fn [base]
      (set _G.review_helper (dofile "tests/helpers/review.lua"))
      (_G.review_helper.setup base)
      nil)
    (vim.fn.tempname)))

(fn cleanup []
  "Release the child fixture even if a workflow assertion failed."
  (when (child.is_running)
    (child.lua_func (fn [] (when _G.review_helper (_G.review_helper.cleanup) nil)))))

(set T.workflow
  (test.new_set {:hooks {:pre_case start-review :post_case cleanup :post_once child.stop}}))

(deftest T.workflow "single PR preserves the head files and resets HEAD and index to its merge base"
  (local got
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local current (H.current))
        (fn git [...]
          "Run Git in the temporary checkout."
          (. (: (vim.system [:git "-C" current.path ...] {:text true}) :wait) :stdout))
        {:head (vim.trim (git :rev-parse :HEAD))
         :want_base H.main
         :source_head current.head_sha
         :want_head (. H.heads "125")
         :index (vim.trim (git :diff "--cached" "--name-only"))
         :text (vim.fn.readfile (.. current.path "/a.txt"))
         :added (vim.fn.readfile (.. current.path "/added.txt"))
         :status (git :status "--porcelain")
         :original (H.git :status "--porcelain")})))
  (eq got.head got.want_base)
  (eq got.source_head got.want_head)
  (eq got.index "")
  (eq got.text ["layer one" :two :three])
  (eq got.added ["new file"])
  (contains got.status "?? added.txt")
  (eq got.original ""))

(deftest T.workflow "fetches all stack pages and skips closed PRs while advancing"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local first (. (H.current) :number))
        (H.command :ReviewStackNext)
        [first (. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         (= (. (H.current) :path) (H.path 141))]))
    [125 141 141 true]))

(fn check-fixture-stack [order]
  "Exercise the live stack checker against the local review fixture."
  (local script (vim.fn.fnamemodify "scripts/test_review_live.lua" ":p"))
  (local result
    (child.lua_func
      (fn [script-path order]
        (local H _G.review_helper)
        (local check (assert (loadfile script-path)))
        (var exit nil)
        (var message nil)
        (var cloned nil)
        (local workspaces (require :config.worktrees))
        (local review (require :config.review))
        (fn picker []
          "Fail if the workflow tries to open an interactive picker."
          (error "unexpected interactive picker"))
        (set workspaces.on_first_visit picker)
        (set review.on_first_visit picker)
        (vim.cmd.cd H.base)
        (local editor
          (setmetatable
            {:env {:NVIM_REVIEW_TEST_REPO "review-tests/demo"
              :NVIM_REVIEW_TEST_STACK "42"
              :NVIM_REVIEW_TEST_PRS order}
             :fn (setmetatable {:tempname (fn [] H.repo)} {:__index vim.fn})
             :system (fn [argv]
               (assert
                 (vim.deep_equal argv
                   [:gh :repo :clone "review-tests/demo" H.repo "--" "--quiet"
                    "--single-branch"]))
               (set cloned true)
               {:wait (fn [] {:code 0})})
             :cmd (setmetatable {:cd vim.cmd.cd}
               {:__call (fn [_ cmd]
                  (if (or (= cmd "qall!") (= cmd "cquit 1")) (set exit cmd)
                    (do
                      (vim.cmd cmd)
                      nil)))})}
            {:__index vim :__newindex vim}))
        (local stderr {:write (fn [_ text] (set message text))})
        ((_G.setfenv check (setmetatable {:vim editor :io {: stderr}} {:__index _G})))
        (local cleanup
          [cloned (vim.fn.isdirectory H.repo) (vim.fn.isdirectory H.state_dir)
           (length (vim.fn.glob (.. H.repo ".review-pr-*") false true))
           (= vim.notify H.capture_notice)
           (and (= workspaces.on_first_visit picker) (= review.on_first_visit picker))])
        {: exit : message : cleanup})
      script
      order))
  (eq result.cleanup [true 0 0 0 true true] result.message)
  result)

(deftest T.workflow "the optional stack check verifies and cleans a fixture clone offline"
  (local result (check-fixture-stack "125,141,112"))
  (eq result.exit "qall!" result.message))

(deftest T.workflow "the optional stack check reports an order mismatch and still cleans up"
  (local result (check-fixture-stack "125,112,141"))
  (eq result.exit "cquit 1")
  (eq
    (not= (result.message:find "unexpected stack order at position 2" 1 true) nil)
    true
    result.message))

(deftest T.workflow "ReviewOpen opens the current PR using saved metadata without a GitHub request"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (var opened nil)
        (set vim.ui.open
          (fn [url]
            (set opened url)
            []))
        (vim.fn.writefile [:api] (.. H.fixtures "/fail"))
        (H.command :ReviewOpen)
        opened))
    "https://github.com/review-tests/demo/pull/125"))

(deftest T.workflow "ReviewOpen follows the current PR while advancing a stack"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local opened [])
        (set vim.ui.open
          (fn [url]
            (table.insert opened url)
            []))
        (H.command "ReviewStack 42")
        (H.command :ReviewOpen)
        (H.command :ReviewStackNext)
        (H.command :ReviewOpen)
        opened))
    ["https://github.com/review-tests/demo/pull/125"
     "https://github.com/review-tests/demo/pull/141"]))

(deftest T.workflow "ReviewOpen outside a review reports an error without launching the browser"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (var opened false)
        (set vim.ui.open
          (fn []
            (set opened true)
            []))
        (local (ok err) (pcall H.command :ReviewOpen))
        [ok (not= (err:find "not a PR review" 1 true) nil) opened]))
    [false true false]))

(deftest T.workflow "ReviewOpen reports browser-launch failures"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (set vim.ui.open (fn [] (values nil "no browser available")))
        (local (ok err) (pcall H.command :ReviewOpen))
        [ok (not= (err:find "no browser available" 1 true) nil)]))
    [false true]))

(deftest T.workflow "ReviewApprove approves the current stack PR at its saved head without comments"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (H.command :ReviewStackNext)
        (local current (H.current))
        (vim.cmd.edit (.. current.path "/a.txt"))
        (vim.api.nvim_buf_set_lines 0 0 1 false ["local edit"])
        (H.command :ReviewApprove)
        (local requests (vim.fn.readfile (.. H.fixtures "/requests.jsonl")))
        (local request (vim.json.decode (. requests (length requests))))
        [(. request 8) (= (. request 14) (.. "commit_id=" current.head_sha))
         (. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         vim.bo.modified (vim.fn.getline 1)
         (. H.notifications (length H.notifications) :message)]))
    ["repos/review-tests/demo/pulls/141/reviews" true 141 141 true "local edit"
     "Approved PR #141"]))

(deftest T.workflow "ReviewApprove requires a review workspace before contacting GitHub"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local (ok err) (pcall H.command :ReviewApprove))
        [ok (not= (err:find "not a PR review" 1 true) nil)
         (vim.fn.filereadable (.. H.fixtures "/requests.jsonl"))]))
    [false true 0]))

(deftest T.workflow "ReviewApprove requires a refresh when the PR head has advanced"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (. (H.current) :head_sha))
        (local log (.. H.fixtures "/requests.jsonl"))
        (local before (length (vim.fn.readfile log)))
        (local head
          (H.advance_pr 125
            (fn [path]
              (vim.fn.writefile ["updated PR"] (.. path "/a.txt"))
              nil)))
        (local (ok err) (pcall H.command :ReviewApprove))
        (local requests (vim.fn.readfile log))
        (local preflight (vim.json.decode (. requests (length requests))))
        (local kept-old (= (. (H.current) :head_sha) old))
        (H.command :ReviewRefresh)
        (H.command :ReviewApprove)
        [ok (not= (err:find ":ReviewRefresh" 1 true) nil)
         (- (length requests) before) (. preflight 8) kept-old
         (= (. (H.current) :head_sha) head)
         (. H.notifications (length H.notifications) :message)]))
    [false true 1 "repos/review-tests/demo/pulls/125" true true
     "Approved PR #125"]))

(deftest T.workflow "ReviewApprove requires a refresh after retargeting a PR with the same head"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 141")
        (local pr (H.read_json :pr-141.json))
        (assert (not= pr.base.sha H.main))
        (set pr.base.sha H.main)
        (H.json :pr-141.json pr)
        (local log (.. H.fixtures "/requests.jsonl"))
        (local before (length (vim.fn.readfile log)))
        (local (ok err) (pcall H.command :ReviewApprove))
        (local requests (vim.fn.readfile log))
        (local last (vim.json.decode (. requests (length requests))))
        (H.command :ReviewRefresh)
        (H.command :ReviewApprove)
        [ok (not= (string.find (tostring err) ":ReviewRefresh" 1 true) nil)
         (- (length requests) before) (. last 8)
         (= (. (H.current) :merge_base) H.main)
         (. H.notifications (length H.notifications) :message)]))
    [false true 1 "repos/review-tests/demo/pulls/141" true "Approved PR #141"]))

(deftest T.workflow "ReviewApprove pins the reviewed commit when a push follows the snapshot check"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local reviewed (. (H.current) :head_sha))
        (local updated (H.read_json :pr-125.json))
        (set updated.head.sha (. H.heads "141"))
        (H.json :pr-125.next.json updated)
        (H.command :ReviewApprove)
        (local requests (vim.fn.readfile (.. H.fixtures "/requests.jsonl")))
        (local approval (vim.json.decode (. requests (length requests))))
        [(= (. (H.read_json :pr-125.json) :head :sha) updated.head.sha)
         (not= updated.head.sha reviewed) (. approval 8)
         (= (. approval 14) (.. "commit_id=" reviewed))
         (. H.notifications (length H.notifications) :message)]))
    [true true "repos/review-tests/demo/pulls/125/reviews" true
     "Approved PR #125"]))

(deftest T.workflow "ReviewApprove reports a rejected approval"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (vim.fn.writefile ["event=APPROVE"] (.. H.fixtures "/fail"))
        (local (ok err) (pcall H.command :ReviewApprove))
        [ok (not= (err:find "injected GitHub failure" 1 true) nil)
         (length H.notifications) (. (H.current) :number)]))
    [false true 1 125]))

(deftest T.workflow "ReviewRefresh updates files and the merge base in the current stack workspace"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local old (H.current))
        (vim.cmd.edit (.. old.path "/a.txt"))
        (local buf (vim.api.nvim_get_current_buf))
        (local head
          (H.advance_pr 125
            (fn [path]
              (vim.fn.writefile ["new version" :two :three] (.. path "/a.txt"))
              (vim.fn.delete (.. path "/added.txt"))
              (vim.fn.writefile ["newly added"] (.. path "/new.txt"))
              nil)))
        (local pr (H.read_json :pr-125.json))
        (set pr.base.sha old.head_sha)
        (H.json :pr-125.json pr)
        (vim.fn.writefile ["unrelated file"] (.. old.path "/local.txt"))
        (H.command :ReviewRefresh)
        (local current (H.current))
        (local disk-base
          (string.gsub (vim.fn.system [:git "-C" current.path :rev-parse :HEAD]) "%s+$" ""))
        (local staged
          (vim.fn.system [:git "-C" current.path :diff "--cached" "--name-only"]))
        (local reloaded
          (vim.wait 1000
            (fn [] (= (. (vim.api.nvim_buf_get_lines buf 0 1 false) 1) "new version"))))
        [(= current.path old.path) (= current.head_sha head)
         (= current.merge_base old.head_sha) (= disk-base old.head_sha) staged
         (vim.fn.filereadable (.. old.path "/added.txt"))
         (vim.fn.readfile (.. old.path "/new.txt")) current.context.stack
         (. (H.state) :stacks "42" :current_pr)
         (= (vim.api.nvim_get_current_buf) buf) reloaded
         (= (H.git :rev-parse :HEAD) H.main)
         (vim.fn.readfile (.. old.path "/local.txt"))]))
    [true true true true "" 0 ["newly added"] 42 125 true true true
     ["unrelated file"]]))

(deftest T.workflow "ReviewRefresh reports when the saved head and base are current"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (H.command :ReviewRefresh)
        [(= (. (H.current) :head_sha) old.head_sha) (. H.notifications 1 :message)]))
    [true "PR #125 is already up to date"]))

(deftest T.workflow "ReviewRefresh preserves local edits to files added by the PR"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (H.advance_pr 125
          (fn [path]
            (vim.fn.writefile ["upstream change"] (.. path "/added.txt"))
            nil))
        (vim.fn.writefile ["local experiment"] (.. old.path "/added.txt"))
        (local (ok err) (pcall H.command :ReviewRefresh))
        [ok (not= (err:find :added.txt 1 true) nil)
         (= (. (H.current) :head_sha) old.head_sha)
         (vim.fn.readfile (.. old.path "/added.txt"))]))
    [false true true ["local experiment"]]))

(deftest T.workflow "ReviewRefresh preserves a staged version even when the files match the PR"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (H.advance_pr 125
          (fn [path]
            (vim.fn.writefile ["upstream change"] (.. path "/a.txt"))
            nil))
        (vim.fn.system [:git "-C" old.path :add "--" :a.txt])
        (assert (= vim.v.shell_error 0))
        (local (ok err) (pcall H.command :ReviewRefresh))
        (local staged (vim.fn.system [:git "-C" old.path :diff "--cached" "--name-only"]))
        [ok (not= (err:find "staged changes" 1 true) nil)
         (= (. (H.current) :head_sha) old.head_sha) staged]))
    [false true true "a.txt\n"]))

(deftest T.workflow "ReviewRefresh refuses to overwrite an ignored file"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (H.advance_pr 125
          (fn [path]
            (vim.fn.writefile ["upstream version"] (.. path "/scratch.txt"))
            nil))
        (vim.fn.mkdir (.. H.repo "/.git/info") "p")
        (vim.fn.writefile [:scratch.txt] (.. H.repo "/.git/info/exclude") "a")
        (vim.fn.writefile ["local scratch"] (.. old.path "/scratch.txt"))
        (local (ok err) (pcall H.command :ReviewRefresh))
        [ok (not= (err:find :scratch.txt 1 true) nil)
         (= (. (H.current) :head_sha) old.head_sha)
         (vim.fn.readfile (.. old.path "/scratch.txt"))]))
    [false true true ["local scratch"]]))

(deftest T.workflow "ReviewRefresh keeps the snapshot if fetching fails"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (local pr (H.read_json :pr-125.json))
        (set pr.head.sha (string.rep "f" 40))
        (H.json :pr-125.json pr)
        (local ok (pcall H.command :ReviewRefresh))
        [ok (= (. (H.current) :head_sha) old.head_sha)
         (vim.fn.readfile (.. old.path "/a.txt"))]))
    [false true ["layer one" :two :three]]))

(deftest T.workflow "ReviewRefresh restores prior files if updating the real index fails"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local old (H.current))
        (H.advance_pr 125
          (fn [path]
            (vim.fn.writefile ["upstream version"] (.. path "/a.txt"))
            nil))
        (local index
          (vim.trim
            (vim.fn.system
              [:git "-C" old.path :rev-parse "--path-format=absolute" "--git-path" :index])))
        (assert (= vim.v.shell_error 0))
        (vim.fn.writefile [] (.. index ".lock"))
        (local (ok err) (pcall H.command :ReviewRefresh))
        (vim.fn.delete (.. index ".lock"))
        [ok (not= (err:find :index.lock 1 true) nil)
         (= (. (H.current) :head_sha) old.head_sha)
         (vim.fn.readfile (.. old.path "/a.txt"))]))
    [false true true ["layer one" :two :three]]))

(deftest T.workflow "starting at a middle PR shows only that layer including deletions"
  (local got
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42 141")
        (local current (H.current))
        (local out
          (: (vim.system [:git "-C" current.path :diff "--name-status"] {:text true}) :wait))
        {:number current.number
         :base current.merge_base
         :want_base (. H.heads "103")
         :changes out.stdout
         :deleted (vim.fn.filereadable (.. current.path "/deleted.txt"))
         :earlier_layer (vim.fn.readfile (.. current.path "/added.txt"))})))
  (eq got.number 141)
  (eq got.base got.want_base)
  (eq got.changes "M\ta.txt\nD\tdeleted.txt\n")
  (eq got.deleted 0)
  (eq got.earlier_layer ["new file"]))

(deftest T.workflow "invalid starting PR does not create a worktree or switch"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local (ok err) (pcall H.command "ReviewStack 42 999"))
        [ok (not= (err:find "does not belong" 1 true) nil)
         (= ((. (require :config.worktrees) :canonical) (vim.uv.cwd)) H.repo)
         (length (vim.fn.glob (.. H.repo ".review-pr-*") false true))]))
    [false true true 0]))

(deftest T.workflow "closed starting PR is rejected"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local (ok err) (pcall H.command "ReviewStack 42 103"))
        [ok (not= (err:find "not open" 1 true) nil) (= (H.current) nil)]))
    [false true true]))

(deftest T.workflow "completion restores the original layout and removes only the current review"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (vim.cmd (.. "vsplit " (vim.fn.fnameescape (.. H.repo "/deleted.txt"))))
        (H.command "ReviewStack 42")
        (local path (. (H.current) :path))
        (H.command :ReviewStackNext)
        (local removed (. (H.current) :path))
        (H.command :ReviewDone)
        [(= ((. (require :config.worktrees) :canonical) (vim.uv.cwd)) H.repo)
         (length (vim.api.nvim_tabpage_list_wins 0))
         (vim.fs.basename (vim.api.nvim_buf_get_name 0))
         (vim.fn.filereadable (.. path "/added.txt"))
         (. (H.state) :stacks "42" :current_pr) (vim.fn.isdirectory removed)
         (= (. (H.state) :reviews "141") nil)
         (vim.fn.filereadable ((. (require :config.worktrees) :session_file) removed))
         (H.git :branch "--list" :review-pr-141)]))
    [true 2 :deleted.txt 1 141 0 true 0 ""]))

(deftest T.workflow "revisiting a review restores its layout and preserves personal edits"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local path (. (H.current) :path))
        (vim.cmd.edit (.. path "/added.txt"))
        (vim.api.nvim_buf_set_lines 0 0 -1 false ["personal experiment"])
        (vim.cmd.write)
        (vim.cmd (.. "vsplit " (vim.fn.fnameescape (.. path "/a.txt"))))
        (assert ((. (require :config.worktrees) :switch) H.repo))
        (H.command "ReviewPR 125")
        [(vim.fn.readfile (.. path "/added.txt"))
         (length (vim.api.nvim_tabpage_list_wins 0))
         (vim.fs.basename (vim.api.nvim_buf_get_name 0))]))
    [["personal experiment"] 2 :a.txt]))

(deftest T.workflow "unsaved buffers block navigation without advancing saved progress"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (vim.cmd.edit (.. (. (H.current) :path) "/a.txt"))
        (vim.api.nvim_buf_set_lines 0 0 1 false [:unsaved])
        (local (ok err) (pcall H.command :ReviewStackNext))
        [ok (not= (err:find "unsaved buffers" 1 true) nil) (. (H.current) :number)
         (. (H.state) :stacks "42" :current_pr) vim.bo.modified]))
    [false true 125 125 true]))

(deftest T.workflow "API failure keeps the current workspace and resume point"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (vim.fn.writefile ["stacks/42"] (.. H.fixtures "/fail"))
        (local (ok err) (pcall H.command :ReviewStackNext))
        [ok (not= (err:find "injected GitHub failure" 1 true) nil)
         (. (H.current) :number) (. (H.state) :stacks "42" :current_pr)]))
    [false true 125 125]))

(deftest T.workflow "fetch failure does not switch or advance"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local pr (H.read_json :pr-141.json))
        (set pr.head.sha (string.rep "f" 40))
        (H.json :pr-141.json pr)
        (local ok (pcall H.command :ReviewStackNext))
        [ok (. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         (vim.fn.isdirectory (H.path 141))]))
    [false 125 125 0]))

(deftest T.workflow "GraphQL errors are not treated as an empty stack"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.json :page1.json {:errors [{:message :unavailable}]})
        (local (ok err) (pcall H.command "ReviewStack 42"))
        [ok (not= (err:find "GraphQL returned errors" 1 true) nil)
         (= (H.current) nil)]))
    [false true true]))

(deftest T.workflow "repeated pagination cursors fail without switching"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local page (H.read_json :page2.json))
        (set page.data.node.entries.pageInfo {:hasNextPage true :endCursor :second-page})
        (H.json :page2.json page)
        (local (ok err) (pcall H.command "ReviewStack 42"))
        [ok (not= (err:find "invalid stack cursor" 1 true) nil) (= (H.current) nil)]))
    [false true true]))

(deftest T.workflow "end of stack keeps the current review and reports completion"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42 112")
        (H.command :ReviewStackNext)
        [(. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         (. H.notifications (length H.notifications) :message)]))
    [112 112 "end of review stack"]))

(deftest T.workflow "previous returns to the earlier review with its layout and resume point"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local first (. (H.current) :path))
        (vim.cmd.edit (.. first "/added.txt"))
        (H.command :ReviewStackNext)
        (local second (. (H.current) :path))
        (H.command :ReviewStackPrev)
        [(. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         (= ((. (require :config.worktrees) :canonical) (vim.uv.cwd)) first)
         (vim.fs.basename (vim.api.nvim_buf_get_name 0))
         (vim.fn.isdirectory second)
         (= (. (H.current) :context :return_root) H.repo)]))
    [125 125 true :added.txt 1 true]))

(deftest T.workflow "start of stack keeps the current review and reports it"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (H.command :ReviewStackPrev)
        [(. (H.current) :number) (. (H.state) :stacks "42" :current_pr)
         (. H.notifications (length H.notifications) :message)]))
    [125 125 "start of review stack"]))

(deftest T.workflow "switching through Worktrees also updates the stack resume point"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local first (. (H.current) :path))
        (H.command :ReviewStackNext)
        (assert ((. (require :config.worktrees) :switch) first))
        (vim.wait 30 (fn [] false) 10)
        (. (H.state) :stacks "42" :current_pr)))
    125))

(deftest T.workflow "numeric command arguments are validated before work begins"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local result [])
        (each [_ cmd
         (ipairs
           ["ReviewPR -1" "ReviewStack 0" "ReviewStack 42 xyz" "ReviewPR 1 2"
            "ReviewStack 1 2 3"])]
          (local ok (pcall H.command cmd))
          (table.insert result ok))
        result))
    [false false false false false]))

(deftest T.workflow "editing during asynchronous discovery cancels the switch"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (vim.cmd "ReviewStack 42")
        (vim.api.nvim_buf_set_lines 0 0 1 false ["edited while fetching"])
        (vim.wait 20000 (fn [] (not (. (require :config.review) :busy))) 10)
        [(= (H.current) nil) vim.bo.modified
         (= ((. (require :config.worktrees) :canonical) (vim.uv.cwd)) H.repo)
         (not=
           (string.find (. H.notifications (length H.notifications) :message)
             "unsaved buffers"
             1
             true)
           nil)]))
    [true true true true]))

(deftest T.workflow "changing workspace during discovery does not pull the user back"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (vim.fn.mkdir (.. H.base "/elsewhere") "p")
        (vim.cmd "ReviewStack 42")
        (vim.cmd.cd (.. H.base "/elsewhere"))
        (vim.wait 20000 (fn [] (not (. (require :config.review) :busy))) 10)
        [(vim.fs.basename (vim.uv.cwd))
         (not=
           (string.find (. H.notifications (length H.notifications) :message)
             "workspace changed"
             1
             true)
           nil)]))
    [:elsewhere true]))

(deftest T.workflow "overlapping commands do not start a second review"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (vim.cmd "ReviewStack 42")
        (vim.cmd "ReviewPR 141")
        (vim.wait 20000 (fn [] (not (. (require :config.review) :busy))) 10)
        [(. (H.current) :number) (. H.notifications 1 :message)]))
    [125 "a review command is already running"]))

(deftest T.workflow "an occupied review path is preserved and rejected"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local path (H.path 125))
        (vim.fn.mkdir path "p")
        (vim.fn.writefile ["keep me"] (.. path "/sentinel"))
        (local (ok err) (pcall H.command "ReviewPR 125"))
        [ok (= (type err) :string) (vim.fn.readfile (.. path "/sentinel"))
         (= (H.current) nil)]))
    [false true ["keep me"] true]))

(deftest T.workflow "incomplete reviews are preserved rather than reset"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local path (. (H.current) :path))
        (assert ((. (require :config.worktrees) :switch) H.repo))
        (local data (H.state))
        (tset (. data.reviews "125") :ready false)
        (vim.fn.writefile [(vim.json.encode data)] (.. H.state_dir "/state.json"))
        (vim.fn.writefile ["keep this experiment"] (.. path "/added.txt"))
        (local (ok err) (pcall H.command "ReviewPR 125"))
        [ok (not= (err:find "preparation is incomplete" 1 true) nil)
         (vim.fn.readfile (.. path "/added.txt")) (= (H.current) nil)]))
    [false true ["keep this experiment"] true]))

(deftest T.workflow "malformed JSON does not create review state"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (vim.fn.writefile ["not json"] (.. H.fixtures "/stack.json"))
        (local (ok err) (pcall H.command "ReviewStack 42"))
        [ok (not= (err:find "invalid JSON response" 1 true) nil)
         (vim.fn.filereadable (.. H.state_dir "/state.json"))]))
    [false true 0]))

(deftest T.workflow "stack size changes between pages are rejected"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local page (H.read_json :page2.json))
        (set page.data.node.size 5)
        (H.json :page2.json page)
        (local (ok err) (pcall H.command "ReviewStack 42"))
        [ok (not= (err:find "stack changed while fetching" 1 true) nil)
         (= (H.current) nil)]))
    [false true true]))

(deftest T.workflow "a PR removed from the stack cannot advance using stale membership"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42")
        (local page (H.read_json :page1.json))
        (tset (. page.data.node.entries.nodes 2 :pullRequest) :number 999)
        (H.json :page1.json page)
        (local (ok err) (pcall H.command :ReviewStackNext))
        [ok (not= (err:find "no longer belongs" 1 true) nil)
         (. (H.current) :number) (. (H.state) :stacks "42" :current_pr)]))
    [false true 125 125]))

(deftest T.workflow "the existing diff gutter sees a PR change against the reset index"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (vim.cmd.edit (.. (. (H.current) :path) "/a.txt"))
        (local diff (require :mini.diff))
        (local ready
          (vim.wait 10000
            (fn []
              (local data (diff.get_buf_data 0))
              (and data data.hunks (> (length data.hunks) 0)))
            20))
        (local data (diff.get_buf_data 0))
        [ready (and data (. data.hunks 1 :buf_start))
         (and data (. data.hunks 1 :type))]))
    [true 1 :change]))

(deftest T.workflow "first entry opens the real changed-file picker at the review root including new files"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (tset (require :config.review) :on_first_visit H.review_first_visit)
        (H.command "ReviewPR 125")
        (local picker (= vim.bo.filetype :fzf))
        (local includes-added
          (vim.wait 10000
            (fn []
              (not=
                (string.find
                  (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n")
                  :added.txt
                  1
                  true)
                nil))
            20))
        (local number (. (H.current) :number))
        (when (= vim.bo.buftype :terminal)
          (vim.api.nvim_chan_send vim.bo.channel "\003"))
        (vim.wait 1000 (fn [] (not= vim.bo.filetype :fzf)) 10)
        [picker includes-added number]))
    [true true 125]))

(deftest T.workflow "Worktrunk creates the review beside the main worktree with its own branch"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local current (H.current))
        [(= current.path (H.path 125)) current.branch
         (vim.fn.isdirectory (.. H.state_dir "/worktrees"))]))
    [true :review-pr-125 0]))

(deftest T.workflow "an existing branch with the review name gets a suffixed review branch and survives completion"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.git :branch :review-pr-125 :HEAD)
        (local before (H.git :rev-parse :review-pr-125))
        (H.command "ReviewPR 125")
        (local current (H.current))
        (local got
          [current.branch
           (= current.path
             ((. (require :config.worktrees) :canonical) (.. H.repo ".review-pr-125-2")))
           (vim.fn.isdirectory (H.path 125))])
        (H.command :ReviewDone)
        (vim.list_extend got
          [(= (H.git :rev-parse :review-pr-125) before)
           (H.git :branch "--list" :review-pr-125-2)
           (= (. (H.state) :reviews "125") nil)])
        got))
    [:review-pr-125-2 true 0 true "" true]))

(deftest T.workflow "a checked-out local branch tracking the PR head branch is left untouched"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.git :remote :set-branches "--add" :origin :layer-125)
        (H.git :fetch "-q" :origin)
        (H.git :switch "-q" "--track" "-c" :layer-125 "origin/layer-125")
        (vim.fn.writefile ["local work"] (.. H.repo "/local.txt"))
        (H.git :add :local.txt)
        (H.git "-c" "core.hooksPath=/dev/null" :commit "-qm" "local work")
        (local before
          [(H.git :rev-parse :layer-125) (H.git :rev-parse "origin/layer-125")])
        (H.command "ReviewPR 125")
        (local current (H.current))
        (local got
          [current.branch (= current.head_sha (. H.heads "125"))
           (. (vim.fn.readfile (.. current.path "/a.txt")) 1)
           (vim.fn.filereadable (.. current.path "/local.txt"))])
        (H.command :ReviewDone)
        (vim.list_extend got
          [(= (H.git :rev-parse :layer-125) (. before 1))
           (= (H.git :rev-parse "origin/layer-125") (. before 2))
           (not= (. before 1) (. before 2)) (H.git :branch "--show-current")
           (H.git :branch "--list" :review-pr-125)])
        got))
    [:review-pr-125 true "layer one" 0 true true true :layer-125 ""]))

(deftest T.workflow "Worktrunk custom paths are honored including spaces"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (local template (.. H.base "/custom trees/{{ repo }}/{{ branch | sanitize }}"))
        (vim.fn.writefile [(.. "worktree-path = " (vim.json.encode template))]
          (.. H.base "/worktrunk.toml"))
        (H.command "ReviewPR 125")
        (local path (. (H.current) :path))
        (local expected
          ((. (require :config.worktrees) :canonical)
            (.. H.base "/custom trees/source/review-pr-125")))
        (H.command :ReviewDone)
        [(= path expected) (vim.fn.isdirectory path)
         (= (. (H.state) :reviews "125") nil)]))
    [true 0 true]))

(deftest T.workflow "Worktrunk is required before review preparation starts"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (assert (vim.uv.fs_symlink (vim.fn.exepath :git) (.. H.bin "/git")))
        (set vim.env.PATH H.bin)
        (local (ok err) (pcall H.command "ReviewPR 125"))
        [ok (not= (err:find "Worktrunk (wt) is required" 1 true) nil)
         (vim.fn.isdirectory (H.path 125))]))
    [false true 0]))

(deftest T.workflow "completion refuses to remove a worktree switched to an unrelated branch"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local path (. (H.current) :path))
        (local out
          (:
            (vim.system
              [:git "-C" path "-c" "core.hooksPath=/dev/null" :switch "--create"
               :unrelated-branch]
              {:text true})
            :wait))
        (assert (= out.code 0) out.stderr)
        (local (ok err) (pcall H.command :ReviewDone))
        [ok (not= (err:find "different branch" 1 true) nil)
         (vim.fn.isdirectory path) (not= (. (H.state) :reviews "125") nil)]))
    [false true 1 true]))

(deftest T.workflow "legacy state-directory reviews relocate with their files and saved layout"
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewPR 125")
        (local path (. (H.current) :path))
        (vim.cmd.edit (.. path "/added.txt"))
        (vim.api.nvim_buf_set_lines 0 0 -1 false ["saved experiment"])
        (vim.cmd.write)
        (vim.cmd (.. "vsplit " (vim.fn.fnameescape (.. path "/a.txt"))))
        (assert ((. (require :config.worktrees) :switch) H.repo))
        (local old (.. H.state_dir "/worktrees/pr-125"))
        (vim.fn.mkdir (vim.fs.dirname old) "p")
        (H.git :worktree :move path old)
        (local detached
          (:
            (vim.system
              [:git "-C" old "-c" "core.hooksPath=/dev/null" :switch "--detach"]
              {:text true})
            :wait))
        (assert (= detached.code 0) detached.stderr)
        (H.git :branch "-D" :review-pr-125)
        (local wt (require :config.worktrees))
        (var session (table.concat (vim.fn.readfile (wt.session_file path)) "\n"))
        (set session (session:gsub (path:gsub "(%W)" "%%%1") (fn [] old)))
        (vim.fn.writefile (vim.split session "\n" {:plain true}) (wt.session_file old))
        (vim.fn.delete (wt.session_file path))
        (local data (H.state))
        (tset (. data.reviews "125") :path old)
        (tset (. data.reviews "125") :branch nil)
        (vim.fn.writefile [(vim.json.encode data)] (.. H.state_dir "/state.json"))
        (H.command "ReviewPR 125")
        [(= (. (H.current) :path) path) (vim.fn.isdirectory old)
         (vim.fn.readfile (.. path "/added.txt"))
         (length (vim.api.nvim_tabpage_list_wins 0))
         (vim.fs.basename (vim.api.nvim_buf_get_name 0))]))
    [true 0 ["saved experiment"] 2 :a.txt]))

(deftest T.workflow "a normal editor exit saves the active session and a fresh editor resumes it"
  (local saved
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        (H.command "ReviewStack 42 141")
        (local path (. (H.current) :path))
        (vim.cmd.edit (.. path "/a.txt"))
        (vim.cmd (.. "vsplit " (vim.fn.fnameescape (.. path "/added.txt"))))
        (vim.api.nvim_win_set_cursor 0 [1 3])
        {:base H.base
         :repo H.repo
         :remote H.remote
         :fixtures H.fixtures
         :bin H.bin
         :state_dir H.state_dir
         :old_path H.old_path
         : path})))
  (child.lua_func
    (fn []
      (vim.defer_fn
        (fn []
          (vim.cmd :qall)
          nil)
        20)
      nil))
  (eq (vim.fn.jobwait [child.job.id] 5000) [0])
  (child.stop)
  (child.restart ["-u" "init.lua"])
  (child.lua_func
    (fn [saved]
      (set _G.review_helper (dofile "tests/helpers/review.lua"))
      (local H _G.review_helper)
      (each [key value (pairs saved)]
        (tset H key value))
      (set H.notifications [])
      (set H.old_notify vim.notify)
      (set vim.notify H.capture_notice)
      (set vim.env.PATH (.. H.bin ":" H.old_path))
      (set vim.env.NVIM_REVIEW_FIXTURES H.fixtures)
      (H.configure_worktrunk)
      (tset (require :config.worktrees) :on_first_visit (fn [] nil))
      (tset (require :config.review) :on_first_visit (fn [] nil))
      (vim.cmd.cd H.repo)
      (vim.cmd "ReviewStack 42")
      (assert (vim.wait 20000 (fn [] (not (. (require :config.review) :busy))) 10))
      nil)
    saved)
  (eq
    (child.lua_func
      (fn []
        (local H _G.review_helper)
        [(. (H.current) :number) (length (vim.api.nvim_tabpage_list_wins 0))
         (vim.fs.basename (vim.api.nvim_buf_get_name 0))
         (vim.api.nvim_win_get_cursor 0)
         (= (. (H.current) :context :return_root) H.repo)]))
    [141 2 :added.txt [1 3] true]))

T
