;; Exercise Worktrunk commands and session changes across real checkouts.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local wt (require :config.worktrees))
(local worktrunk (require :config.worktrunk))
(local pickers (require :config.pickers))
(local (live child) (dofile "tests/helpers/editor.lua"))
(local T (test.new_set))
(local {: eq : neq} (dofile "tests/helpers/expect.lua"))

;; Shaped like `wt list --format=json` (schema 2), trimmed to what is read.
(local WT_JSON
  (vim.json.encode
    {:schema 2
     :repo {:default_branch :main}
     :items [{:branch :main
       :head {:short_sha :abc123d}
       :worktree {:path "/repos/app"
        :main true
        :detached false
        :changes {:diff {:added 0 :deleted 0}}}}
      {:branch "feature/login"
       :head {:short_sha :def456a}
       :worktree {:path "/repos/app.feat"
        :detached false
        :changes {:diff {:added 12 :deleted 3}}}
       :default_branch {:ahead 2 :behind 5}}
      {:branch vim.NIL
       :head {:short_sha "0123abc"}
       :worktree {:path "/repos/app.review"
        :detached true
        :changes {:diff {:added 0 :deleted 0}}}
       :default_branch {:ahead 0 :behind 0}}
      {:branch :stale :head {:short_sha "9999999"}}]}))

(local worktrunk-results (test.new_set))
(tset T "Worktrunk results" worktrunk-results)

(deftest worktrunk-results "reads worktrees with their status, skipping branch rows"
  (eq (worktrunk.parse_list WT_JSON)
    [{:path "/repos/app"
      :branch :main
      :head :abc123d
      :main true
      :added 0
      :deleted 0}
     {:path "/repos/app.feat"
      :branch "feature/login"
      :head :def456a
      :added 12
      :deleted 3
      :ahead 2
      :behind 5
      :base :main}
     {:path "/repos/app.review"
      :head "0123abc"
      :detached true
      :added 0
      :deleted 0
      :ahead 0
      :behind 0
      :base :main}]))

(deftest worktrunk-results "rejects output it cannot read"
  (eq (worktrunk.parse_list "") nil)
  (eq (worktrunk.parse_list "not json") nil)
  (eq (worktrunk.parse_list "{\"schema\": 2}") nil)
  (eq (worktrunk.parse_list "{\"items\": {}}") nil)
  (eq (worktrunk.parse_list "{\"items\": [null]}") nil)
  (eq (worktrunk.parse_list "{\"items\": [{\"worktree\": {\"path\": \"\"}}]}") nil)
  (eq (worktrunk.parse_list "{\"items\": []}") []))

(deftest worktrunk-results "a failed switch preserves its diagnostic even without a path"
  (var (result err) (worktrunk.switch_result nil "launch failed"))
  (eq result nil)
  (eq err "launch failed")
  (set (result err) (worktrunk.switch_result {:code 2 :stdout "bad json"}))
  (eq result nil)
  (eq err "Worktrunk failed: exit status 2")
  (set (result err) (worktrunk.switch_result {:code 0 :stdout "{\"path\":\"\"}"}))
  (eq result nil)
  (eq (vim.startswith (assert err) "invalid Worktrunk JSON") true)
  (set (result err)
    (worktrunk.switch_result {:code 0 :signal 15 :stdout "{\"path\":\"/partial\"}"}))
  (eq result {:path "/partial"})
  (eq err "Worktrunk failed: signal 15"))

(deftest worktrunk-results "preserves both a created path and its failure"
  (local (result err)
    (worktrunk.switch_result
      {:code 1
       :stdout "{\"path\": \"/repos/app.feat\", \"created_branch\": true}"
       :stderr "setup failed"}))
  (eq result {:path "/repos/app.feat" :created_branch true})
  (eq err "Worktrunk failed: setup failed"))

(set T.status (test.new_set))

(deftest T.status "spells out uncommitted lines and commits against the default branch"
  (eq
    (pickers.worktree_status {:added 12 :deleted 3 :ahead 2 :behind 5 :base :main})
    "+12 -3 uncommitted · 2 ahead, 5 behind main"))

(deftest T.status "leaves out zero counts"
  (eq
    (pickers.worktree_status {:added 0 :deleted 4 :ahead 0 :behind 0 :base :main})
    "-4 uncommitted")
  (eq (pickers.worktree_status {:added 7 :deleted 0}) "+7 uncommitted")
  (eq
    (pickers.worktree_status {:added 0 :deleted 0 :ahead 3 :behind 0 :base :main})
    "3 ahead of main")
  (eq
    (pickers.worktree_status {:added 0 :deleted 0 :ahead 0 :behind 1 :base :main})
    "1 behind main"))

(deftest T.status "is empty for entries without counts and clean worktrees"
  (eq (pickers.worktree_status {:path "/r" :branch :main}) "")
  (eq
    (pickers.worktree_status {:added 0 :deleted 0 :ahead 0 :behind 0 :base :main})
    ""))

(deftest T.status "names the default branch generically when wt did not"
  (eq (pickers.worktree_status {:ahead 1}) "1 ahead of the default branch"))

(set T.labels (test.new_set))

(deftest T.labels "line up name and path columns, then marker and status"
  (eq
    (pickers.worktree_labels
      [{:path "/repos/app" :branch :main :added 226 :deleted 10 :ahead 0 :behind 0}
       {:path "/repos/app.feature"
        :branch "feature/login"
        :ahead 2
        :behind 5
        :base :main}
       {:path "/r" :head :abc123d :detached true} {:path "/d" :detached true}]
      "/repos/app")
    ["main           /repos/app          (current)  +226 -10 uncommitted"
     "feature/login  /repos/app.feature  2 ahead, 5 behind main"
     "abc123d        /r" "detached       /d"]))

(deftest T.labels "match entries without a root as plain columns"
  (eq
    (pickers.worktree_labels
      [{:path "/a" :branch :main} {:path "/a.long" :branch "f"}])
    ["main  /a" "f     /a.long"]))

(set T.session_file (test.new_set))

(deftest T.session_file "is stable and distinct per root"
  (local a (wt.session_file "/repos/app"))
  (local b (wt.session_file "/repos/app-feat"))
  (neq a b)
  (eq a (wt.session_file "/repos/app"))
  (eq (string.find (vim.fs.basename a) "/" 1 true) nil))

(deftest T.session_file "relocation rewrites escaped paths and preserves a session moved to itself"
  (local base (vim.fn.tempname))
  (local old (.. base "/old directory"))
  (local new (.. base "/new directory"))
  (local source (wt.session_file old))
  (local target (wt.session_file new))
  (fn command [root]
    "Build a directory change command that preserves special characters."
    (.. "cd " (vim.fn.fnameescape root)))
  (eq (vim.fn.writefile [(command old)] source) 0)
  (eq (wt.move_session old old) true)
  (eq (vim.fn.readfile source) [(command old)])
  (eq (wt.move_session old new) true)
  (eq (vim.fn.filereadable source) 0)
  (eq (vim.fn.readfile target) [(command new)])
  (wt.delete_session new)
  (eq (vim.fn.filereadable target) 0))

(deftest T.session_file "relocation rewrites each occurrence only once when the old path is a prefix"
  (local old (.. (vim.fn.tempname) "/repo"))
  (local new (.. old "-renamed"))
  (local source (wt.session_file old))
  (local target (wt.session_file new))
  (eq (vim.fn.writefile [(.. "cd " old) (.. "edit " old "/file.txt")] source) 0)
  (eq (wt.move_session old new) true)
  (local lines (vim.fn.readfile target))
  (wt.delete_session new)
  (eq lines [(.. "cd " new) (.. "edit " new "/file.txt")]))

(deftest T.session_file "a failed relocation keeps the source session available"
  (local old (vim.fn.tempname))
  (local new (vim.fn.tempname))
  (local source (wt.session_file old))
  (local target (wt.session_file new))
  (eq (vim.fn.writefile ["saved layout"] source) 0)
  (eq (vim.fn.mkdir target) 1)
  (local (moved err) (wt.move_session old new))
  (local lines (vim.fn.readfile source))
  (wt.delete_session old)
  (vim.fn.delete target "d")
  (eq moved nil)
  (eq err "cannot relocate workspace session")
  (eq lines ["saved layout"]))

(tset T "in a live instance" live)

(deftest live "workspace_root finds the vcs root"
  (local root
    (child.lua_func
      (fn []
        (local tmp (vim.fn.tempname))
        (vim.fn.mkdir (.. tmp "/proj/.git") "p")
        (vim.fn.mkdir (.. tmp "/proj/sub") "p")
        (vim.cmd.edit (.. tmp "/proj/sub/file.txt"))
        (local got ((. (require :config.worktrees) :workspace_root)))
        {:got (vim.uv.fs_realpath got) :want (vim.uv.fs_realpath (.. tmp "/proj"))})))
  (eq root.got root.want))

(deftest live "workspace_root falls back to cwd without vcs"
  (local root
    (child.lua_func
      (fn []
        (local tmp (vim.fn.tempname))
        (vim.fn.mkdir (.. tmp "/plain") "p")
        (vim.fn.chdir (.. tmp "/plain"))
        (vim.cmd.enew)
        {:got ((. (require :config.worktrees) :workspace_root)) :want (vim.uv.cwd)})))
  (eq root.got root.want))

(deftest live "workspace_root follows the buffer, current_root the cwd"
  (local got
    (child.lua_func
      (fn []
        (var tmp (vim.fn.tempname))
        (each [_ repo (ipairs ["a" "b"])]
          (vim.fn.mkdir (.. tmp "/" repo "/.git") "p"))
        (set tmp (assert (vim.uv.fs_realpath tmp)))
        (vim.fn.chdir (.. tmp "/a"))
        (vim.cmd.edit (.. tmp "/b/file.txt"))
        (local wt (require :config.worktrees))
        {:workspace (= (vim.uv.fs_realpath (wt.workspace_root)) (.. tmp "/b"))
         :current (= (vim.uv.fs_realpath (wt.current_root)) (.. tmp "/a"))})))
  (eq got {:workspace true :current true}))

(deftest live "buffer_dir is the file directory, else cwd"
  (local got
    (child.lua_func
      (fn []
        (local wt (require :config.worktrees))
        (local tmp (vim.fn.tempname))
        (vim.fn.mkdir (.. tmp "/sub") "p")
        (vim.cmd.edit (.. tmp "/sub/file.txt"))
        (local want (vim.uv.fs_realpath (.. tmp "/sub")))
        (local named (= (vim.uv.fs_realpath (wt.buffer_dir)) want))
        (local by-handle
          (= (vim.uv.fs_realpath (wt.buffer_dir (vim.api.nvim_get_current_buf))) want))
        (vim.cmd.enew)
        {: named :by_handle by-handle :nameless (= (wt.buffer_dir) (vim.uv.cwd))})))
  (eq got {:named true :by_handle true :nameless true}))

(deftest live "browsing another repository keeps workspace selection anchored to the window cwd"
  (local got
    (child.lua_func
      (fn []
        (var tmp (vim.fn.tempname))
        (vim.fn.mkdir (.. tmp "/active/.git") "p")
        (vim.fn.mkdir (.. tmp "/browse/.git") "p")
        (vim.fn.mkdir (.. tmp "/browse/sub") "p")
        (set tmp (assert (vim.uv.fs_realpath tmp)))
        (vim.cmd.cd (vim.fn.fnameescape (.. tmp "/active")))
        (vim.cmd.edit (vim.fn.fnameescape (.. tmp "/browse/sub")))
        (var listed-cwd nil)
        (tset (require :config.worktrunk) :list
          (fn [cwd]
            (set listed-cwd cwd)
            []))
        ((. (require :config.pickers) :worktrees))
        (local wt (require :config.worktrees))
        [vim.bo.filetype (= (wt.buffer_dir) (.. tmp "/browse/sub"))
         (= (wt.workspace_root) (.. tmp "/browse"))
         (= (wt.current_root) (.. tmp "/active")) (= listed-cwd (.. tmp "/active"))])))
  (eq got [:directory true true true true]))

;; A repo with a second worktree and a fake `wt` first on PATH. The fake
;; prints `output` and exits with `code`; nil output means no fake at all.
(fn setup-repo-with-fake-wt [output code]
  "Create a repository with a controlled Worktrunk response."
  (child.lua_func
    (fn [output code]
      (local base (vim.fn.tempname))
      (local repo (.. base "/main"))
      (vim.fn.mkdir repo "p")
      (fn git [...]
        "Run Git in the temporary checkout."
        (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"])
        (vim.list_extend cmd [...])
        (vim.fn.system cmd)
        nil)
      (git :init "-q" "-b" :main)
      (git :config :user.name "Worktree tests")
      (git :config :user.email "worktrees@example.invalid")
      (git :config :commit.gpgsign :false)
      (git :config :core.hooksPath "/dev/null")
      (git :commit "-q" "--allow-empty" "-m" :init)
      (git :worktree :add "-q" "-b" :feat (.. base "/feat"))
      (set _G.repo repo)
      (when output
        (local bin (.. base "/bin"))
        (vim.fn.mkdir bin "p")
        (vim.fn.writefile [output] (.. bin "/out.json"))
        (vim.fn.writefile
          ["#!/bin/sh" (.. "cat \"" bin "/out.json\"") (.. "exit " code)]
          (.. bin "/wt"))
        (vim.fn.setfperm (.. bin "/wt") :rwxr-xr-x)
        (set vim.env.PATH (.. bin ":" vim.env.PATH))))
    (or output false)
    (or code 0))
  nil)

(fn listed []
  "Read the worktrees returned by the fixture."
  (child.lua_func
    (fn []
      (vim.tbl_map (fn [e] {:branch e.branch :ahead (or e.ahead false)})
        (assert ((. (require :config.worktrunk) :list) _G.repo))))))

(deftest live "list uses Worktrunk when wt is installed"
  (setup-repo-with-fake-wt WT_JSON 0)
  (eq (child.lua_func #((. (require :config.worktrunk) :available))) true)
  (eq (listed)
    [{:branch :main :ahead false} {:branch "feature/login" :ahead 2} {:ahead 0}]))

(deftest live "async creation returns the checkout alongside a failed hook"
  (setup-repo-with-fake-wt
    "{\"path\":\"/partial\",\"branch\":\"topic\",\"created_branch\":true}"
    7)
  (eq
    (child.lua_func
      (fn []
        (local wt (require :config.worktrunk))
        (local (result err)
          (: (vim.async.run #(wt.create _G.repo {:branch :topic})) :wait 5000))
        [result err]))
    [{:path "/partial" :branch :topic :created_branch true}
     "Worktrunk failed: exit status 7"]))

(deftest live "completion bounds both waits and falls back to paths for ambiguous branches"
  (eq
    (child.lua_func
      (fn []
        (local wt (require :config.worktrunk))
        (local root (vim.fn.tempname))
        (local paths [:bare :one :two :pruned :main])
        (each [i path (ipairs paths)]
          (tset paths i (.. root "/" path))
          (vim.fn.mkdir (. paths i) "p"))
        (local records [])
        (each [i field
         (ipairs
           [:bare "branch refs/heads/topic" "branch refs/heads/topic"
            "prunable missing" "branch refs/heads/main"])]
          (tset records i (.. "worktree " (. paths i) "\000" field "\000\000")))
        (local calls [])
        (var timed-out false)
        (local system vim.system)
        (rawset vim :system
          (fn [argv opts]
            {:wait (fn [_ timeout]
               (table.insert calls
                 [(. argv 1) timeout (= opts.cwd root) (and opts.env opts.env.COMPLETE)])
               (if timed-out {:code 124 :stdout :ignored}
                 (do
                   (local text
                     (or (and (= (. argv 1) :git) (table.concat records)) "base\tDescription\n"))
                   {:code 0 :stdout text})))}))
        (local targets (wt.complete root [:switch "--no-hooks" ""]))
        (local items-list (wt.complete root [:switch "--base" ""]))
        (set timed-out true)
        (local git-timeout (wt.complete root [:switch ""]))
        (local wt-timeout (wt.complete root [:switch "--branches" ""]))
        (rawset vim :system system)
        [(vim.deep_equal targets [(. paths 2) (. paths 3) :main]) items-list
         git-timeout wt-timeout calls]))
    [true [:base] [] []
     [[:git 150 true] [:wt 150 true :fish] [:git 150 true] [:wt 150 true :fish]]]))

(deftest live "list reports a Worktrunk failure"
  (setup-repo-with-fake-wt :boom 1)
  (eq
    (child.lua_func
      (fn []
        (local (entries err) ((. (require :config.worktrunk) :list) _G.repo))
        [(= entries nil) (not= (string.find (assert err) "Worktrunk failed" 1 true) nil)]))
    [true true]))

(deftest live "list reports unreadable Worktrunk output"
  (setup-repo-with-fake-wt "not json" 0)
  (eq
    (child.lua_func
      (fn []
        (local (entries err) ((. (require :config.worktrunk) :list) _G.repo))
        [(= entries nil) (not= (string.find (assert err) "invalid Worktrunk JSON" 1 true) nil)]))
    [true true]))

(deftest live "missing Worktrunk is an explicit dependency error"
  (setup-repo-with-fake-wt nil)
  (child.lua_func
    (fn [] (tset (require :config.worktrunk) :available (fn [] false))))
  (eq
    (child.lua_func
      (fn []
        (local (entries err) ((. (require :config.worktrunk) :list) _G.repo))
        [(= entries nil) (not= (string.find (assert err) "Worktrunk (wt) is required" 1 true) nil)]))
    [true true]))

(deftest live "picker surfaces the missing dependency"
  (eq
    (child.lua_func
      (fn []
        (var notice nil)
        (set vim.notify (fn [message level] (set notice [message level])))
        (tset (require :config.worktrunk) :available (fn [] false))
        ((. (require :config.pickers) :worktrees))
        (assert notice)
        [(not= (string.find (. notice 1) "Worktrunk (wt) is required" 1 true) nil)
         (. notice 2)]))
    [true vim.log.levels.ERROR]))

(deftest live "real Worktrunk reports uncommitted lines and branch divergence"
  (eq (vim.fn.executable :wt) 1 "Worktrunk is required")
  (local help (: (vim.system [:wt "--help"] {:text true}) :wait))
  (local help-text (.. (or help.stdout "") (or help.stderr "")))
  (eq (not= (help-text:find :worktrunk.dev 1 true) nil) true "wt must be Worktrunk")
  (eq help.code 0 help.stderr)
  (setup-repo-with-fake-wt nil)
  (local got
    (child.lua_func
      (fn []
        (local feat (.. (vim.fs.dirname _G.repo) "/feat"))
        (local path (.. feat "/tracked.txt"))
        (fn git [...]
          "Run Git in the temporary checkout."
          (local cmd [:git "-C" feat "-c" "user.email=t@t" "-c" "user.name=t"])
          (vim.list_extend cmd [...])
          (local result (: (vim.system cmd {:text true}) :wait))
          (assert (= result.code 0) result.stderr)
          nil)
        (vim.fn.writefile [:first :second :third] path)
        (git :add :tracked.txt)
        (git :commit "-q" "-m" "feature commit")
        (vim.fn.writefile [:FIRST :second :third :fourth] path)
        (local out [])
        (each [_ entry (ipairs (assert ((. (require :config.worktrunk) :list) _G.repo)))]
          (tset out entry.branch
            {:added entry.added
             :deleted entry.deleted
             :ahead entry.ahead
             :behind entry.behind
             :base entry.base}))
        out)))
  (eq got
    {:main {:added 0 :deleted 0}
     :feat {:added 2 :deleted 1 :ahead 1 :behind 0 :base :main}}))

(deftest live ":Worktrees command is registered"
  (eq
    (child.lua_func #(not= (. (vim.api.nvim_get_commands []) :Worktrees) nil))
    true))

(fn setup-wt-command []
  "Prepare a real repository for the worktree command."
  (setup-repo-with-fake-wt nil)
  (child.lua_func
    (fn []
      (local base (vim.fs.dirname _G.repo))
      (set vim.env.WORKTRUNK_CONFIG_PATH (.. base "/worktrunk.toml"))
      (set vim.env.WORKTRUNK_SYSTEM_CONFIG_PATH (.. base "/no-system.toml"))
      (set vim.env.WORKTRUNK_WORKTREE_PATH nil)
      (vim.fn.writefile
        ["worktree-path = \"../extra trees/{{ branch | sanitize }}\""]
        vim.env.WORKTRUNK_CONFIG_PATH)
      (vim.cmd.cd _G.repo)
      (set _G.repo (vim.uv.cwd))
      (tset (require :config.worktrees) :on_first_visit
        (fn [] (set _G.first_visit (vim.uv.cwd))))))
  nil)

(deftest live "Worktrunk setup preserves command attributes and bare picker shortcuts"
  (eq
    (child.lua_func
      (fn []
        (var calls 0)
        (tset (require :config.worktrunk) :list
          (fn [] [{:branch :main :path (vim.uv.cwd)}]))
        (set vim.ui.select
          (fn [items opts choose]
            (assert (and (= opts.kind :worktree) (= (length items) 1)))
            (set calls (+ calls 1))
            (choose nil)
            nil))
        (local commands (require :config.worktrunk_command))
        (commands.setup)
        (commands.setup)
        (local registered (vim.api.nvim_get_commands []))
        (each [name nargs (pairs {:Worktrees "0" :Wt "*" :WtCreate "+" :WtRemove "*"})]
          (local cmd (assert (. registered name)))
          (assert (and (= cmd.nargs nargs) (= cmd.bang (= name :WtRemove))) name)
          (assert (and cmd.desc (not= cmd.desc "")) name))
        (vim.cmd.Worktrees)
        (vim.cmd.Wt)
        (vim.cmd "Wt switch")
        calls))
    3))

(deftest live "a failed launch releases the switch and cleans up its output file"
  (setup-repo-with-fake-wt "" 0)
  (eq
    (child.lua_func
      (fn []
        (vim.cmd.cd _G.repo)
        (local jobstart vim.fn.jobstart)
        (local notify vim.notify)
        (local notices [])
        (local files [])
        (set vim.notify
          (fn [msg]
            (table.insert notices msg)
            nil))
        (set vim.fn.jobstart
          (fn [argv]
            (assert
              (and (= (. argv 1) :sh) (= (. argv 4) :wt) (= (vim.fn.filereadable (. argv 5)) 0)))
            (table.insert files (. argv 5))
            (vim.fn.writefile ["partial output"] (. argv 5))
            -1))
        (local win (vim.api.nvim_get_current_win))
        (vim.cmd "Wt switch feat")
        (vim.cmd "WtCreate topic")
        (set vim.fn.jobstart jobstart)
        (set vim.notify notify)
        (assert (and (= (length files) 2) (not= (. files 1) (. files 2))))
        [(= (vim.api.nvim_get_current_win) win) (vim.fn.filereadable (. files 1))
         (vim.fn.filereadable (. files 2)) notices]))
    [true 0 0 ["Worktrunk: cannot start wt" "Worktrunk: cannot start wt"]]))

(deftest live "Worktrunk commands complete subcommands, flags, branches, and bases"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (fn has [line candidate]
          "Check whether the expected text is present."
          (vim.tbl_contains (vim.fn.getcompletion line :cmdline) candidate))
        [(has "Wt sw" :switch) (has "Wt switch --cr" "--create")
         (has "Wt switch f" :feat) (has "Wt switch -c new --base " :feat)
         (has "Wt switch -c new --base=ma" "--base=main")
         (has "Wt switch -c f" :feat) (has "WtCreate new --ba" "--base")
         (has "WtCreate new --base " :feat)
         (has "WtCreate new --base=ma" "--base=main") (has "WtCreate f" :feat)
         (has "WtRemove f" :feat) (has "WtRemove! --force-d" "--force-delete")]))
    [true true true true true false true true true false true true]))

(deftest live ":Wt switch completes existing checkouts and accepts an escaped detached path"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (fn git [root ...]
          "Run Git in the temporary checkout."
          (local cmd [:git "-C" root "-c" "user.email=t@t" "-c" "user.name=t"])
          (local result (: (vim.system (vim.list_extend cmd [...]) {:text true}) :wait))
          (assert (= result.code 0) result.stderr)
          nil)
        (local base (vim.fs.dirname _G.repo))
        (local detached (.. base "/detached worktree"))
        (local escaped (vim.fn.fnameescape detached))
        (git _G.repo :branch :feat-unchecked)
        (git _G.repo :worktree :add "-q" "--detach" detached)
        (local other (.. base "/other repo"))
        (vim.fn.mkdir other "p")
        (git other :init "-q" "-b" :other)
        (git other :commit "-q" "--allow-empty" "-m" :init)
        (fn complete [line]
          "Collect command completions for the given partial input."
          (vim.fn.getcompletion line :cmdline))
        (local targets (complete "Wt switch "))
        (table.sort targets)
        (local expected [:main :feat escaped])
        (table.sort expected)
        (local selected
          (complete (.. "Wt switch " (vim.fn.fnameescape (.. base "/detached wor")))))
        (assert (= (. selected 1) escaped) (vim.inspect selected))
        (local explicit (complete (.. "Wt -C " (vim.fn.fnameescape other) " switch ")))
        (local flags (complete "Wt switch --no-hooks "))
        (table.sort flags)
        (local fuzzy (complete "Wt switch eat"))
        (local branches (complete "Wt switch --branches feat-un"))
        (local bases (complete "WtCreate new --base feat-un"))
        (vim.cmd (.. "Wt switch " (. selected 1)))
        (assert (vim.wait 5000 (fn [] (not= _G.first_visit nil))))
        [(vim.deep_equal targets expected) explicit (vim.deep_equal flags expected)
         (vim.tbl_contains fuzzy :feat) (vim.tbl_contains branches :feat-unchecked)
         (vim.tbl_contains bases :feat-unchecked) (= (vim.uv.cwd) detached)]))
    [true [:other] true true true true true]))

(deftest live ":Wt creates and enters a worktree at the configured path after hook approval"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (fn git [root ...]
          "Run Git in the temporary checkout."
          (local cmd [:git "-C" root "-c" "user.email=t@t" "-c" "user.name=t"])
          (local result (: (vim.system (vim.list_extend cmd [...]) {:text true}) :wait))
          (assert (= result.code 0) result.stderr)
          (vim.trim result.stdout))
        (local worktrees (require :config.worktrees))
        (local base (vim.fs.dirname _G.repo))
        (git (.. base "/feat") :commit "-q" "--allow-empty" "-m" "a different base")
        (local head (git (.. base "/feat") :rev-parse :HEAD))
        (vim.fn.mkdir (.. _G.repo "/.config") "p")
        (vim.fn.writefile ["[pre-start]" "test = \"echo approved > marker\""]
          (.. _G.repo "/.config/wt.toml"))
        (vim.cmd "Wt switch -c topic --base feat")
        (local term (vim.api.nvim_get_current_buf))
        (assert
          (vim.wait 5000
            (fn []
              (string.find
                (table.concat (vim.api.nvim_buf_get_lines term 0 -1 false) "\n")
                "Allow and remember"))))
        (vim.api.nvim_chan_send (. vim.bo term :channel) "y\r")
        (assert (vim.wait 5000 (fn [] (not= _G.first_visit nil))))
        (local target (.. base "/extra trees/topic"))
        [(= (vim.uv.cwd) target) (= _G.first_visit target)
         (vim.fn.filereadable (worktrees.session_file _G.repo))
         (= (git target :rev-parse :HEAD) head)
         (. (vim.fn.readfile (.. target "/marker")) 1)]))
    [true true 1 true :approved]))

(deftest live ":WtCreate enters the new workspace and the picker can restore the previous one"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local source (.. _G.repo "/keep.txt"))
        (vim.fn.writefile ["restore me"] source)
        (vim.cmd.edit source)
        (vim.cmd "WtCreate topic --base feat")
        (assert (vim.wait 5000 (fn [] (not= _G.first_visit nil))))
        (local target (.. (vim.fs.dirname _G.repo) "/extra trees/topic"))
        (local entered (and (= (vim.uv.cwd) target) (= _G.first_visit target)))
        (set vim.ui.select
          (fn [items opts on-choice]
            (local main (: (vim.iter items) :find
                           (fn [item] (vim.startswith (opts.format_item item) "main "))))
            (assert main "main workspace missing from the picker")
            (on-choice main)))
        (vim.cmd :Worktrees)
        [entered (= (vim.uv.cwd) _G.repo) (= (vim.api.nvim_buf_get_name 0) source)]))
    [true true true]))

(deftest live ":Wt reports a partially created worktree and stays in the workspace"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (var notice nil)
        (set vim.notify (fn [message] (set notice message)))
        (vim.cmd "Wt switch --no-hooks -c incomplete --execute false")
        (assert (vim.wait 5000 (fn [] (not= notice nil))))
        (local target (.. (vim.fs.dirname _G.repo) "/extra trees/incomplete"))
        [(= (vim.uv.cwd) _G.repo) (vim.fn.isdirectory target)
         (not= (string.find (assert notice) target 1 true) nil)]))
    [true 1 true]))

(deftest live ":Wt closes a cancelled Worktrunk picker"
  (setup-repo-with-fake-wt "" 0)
  (eq
    (child.lua_func
      (fn []
        (vim.cmd.cd _G.repo)
        (local root (vim.uv.cwd))
        (var notice nil)
        (set vim.notify (fn [message] (set notice message)))
        (vim.cmd "Wt switch --branches")
        (local term (vim.api.nvim_get_current_buf))
        (assert (vim.wait 5000 (fn [] (not (vim.api.nvim_buf_is_valid term)))))
        [(= (vim.uv.cwd) root) (= notice nil)]))
    [true true]))

(deftest live ":Wt leaves unsaved changes in place before creating a worktree"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (var notice nil)
        (set vim.notify (fn [message] (set notice message)))
        (vim.api.nvim_buf_set_lines 0 0 -1 false [:unsaved])
        (vim.cmd "Wt switch -c blocked")
        [(vim.api.nvim_get_current_line) (= (vim.uv.cwd) _G.repo)
         (vim.fn.isdirectory (.. (vim.fs.dirname _G.repo) "/extra trees/blocked"))
         (not= (string.find (assert notice) "unsaved buffers" 1 true) nil)]))
    [:unsaved true 0 true]))

;; Enter the `feat` worktree after saving a session for it and for main,
;; each with a file open, so removal has state to discard and restore.
(fn setup-inside-feature []
  "Start in a feature worktree alongside the main checkout."
  (setup-wt-command)
  (child.lua_func
    (fn []
      (local worktrees (require :config.worktrees))
      (set _G.feat (worktrees.canonical (.. (vim.fs.dirname _G.repo) "/feat")))
      (set _G.git
        (fn [root ...]
          (local cmd [:git "-C" root "-c" "user.email=t@t" "-c" "user.name=t"])
          (local result (: (vim.system (vim.list_extend cmd [...]) {:text true}) :wait))
          (assert (= result.code 0) result.stderr)
          (vim.trim result.stdout)))
      (set _G.registered
        (fn [path]
          (local checkouts ((. (require :config.worktrunk) :checkouts) _G.repo))
          (: (vim.iter (assert checkouts)) :any (fn [entry] (= (worktrees.canonical entry.path) path)))))
      (vim.fn.writefile [:main] (.. _G.repo "/keep.txt"))
      (vim.cmd.edit (.. _G.repo "/keep.txt"))
      (assert (worktrees.switch _G.feat))
      (vim.fn.writefile [:feat] (.. _G.feat "/feat.txt"))
      (_G.git _G.feat :add :feat.txt)
      (_G.git _G.feat :commit "-q" "-m" "feature file")
      (vim.cmd.edit (.. _G.feat "/feat.txt"))
      (assert (worktrees.switch _G.repo))
      (assert (worktrees.switch _G.feat))
      (assert (= (vim.fn.filereadable (worktrees.session_file _G.feat)) 1))
      nil))
  nil)

(deftest live ":WtRemove leaves the removed workspace for main and keeps Worktrunk output"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (var notice nil)
        (set vim.notify (fn [message] (set notice message)))
        (vim.cmd :WtRemove)
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        (local output (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
        (local main-buf (vim.api.nvim_win_get_buf (vim.fn.win_getid 1)))
        (local floating (not= (. (vim.api.nvim_win_get_config 0) :relative) ""))
        (vim.api.nvim_feedkeys "q" "x" false)
        [(_G.registered _G.feat)
         (vim.fn.filereadable (worktrees.session_file _G.feat))
         (= (vim.api.nvim_buf_get_name main-buf) (.. _G.repo "/keep.txt")) floating
         (not= (output:find :feat 1 true) nil)
         (= (. (vim.api.nvim_win_get_config 0) :relative) "")
         (not= (string.find (assert notice) (.. "entered " _G.repo) 1 true) nil)
         (= (output:find "cannot change directory" 1 true) nil)
         (not= (output:find "Switched to worktree for main" 1 true) nil)]))
    [false 0 true true true true true true true]))

;; --foreground deletes the directory before wt exits; by default the deletion
;; runs in the background and can win the race against the exit callback.
(deftest live ":WtRemove leaves cleanly when the worktree directory is already gone"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (set vim.v.errmsg "")
        (vim.cmd "WtRemove --foreground")
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        [(vim.fn.isdirectory _G.feat) vim.v.errmsg]))
    [0 ""]))

(deftest live ":WtRemove keeps a dirty worktree and :WtRemove! discards it"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (vim.fn.writefile [:draft] (.. _G.feat "/untracked.txt"))
        (vim.cmd :WtRemove)
        (local term (vim.api.nvim_get_current_buf))
        (vim.fn.jobwait [(. vim.bo term :channel)] 10000)
        (vim.wait 100)
        (local kept
          [(= (vim.uv.cwd) _G.feat) (_G.registered _G.feat)
           (vim.fn.filereadable (.. _G.feat "/untracked.txt"))])
        (vim.cmd.close)
        (vim.cmd "WtRemove!")
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        [kept (_G.registered _G.feat)]))
    [[true true 1] false]))

(deftest live "removing commands wait for unsaved buffers"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local notices [])
        (set vim.notify (fn [message] (table.insert notices message)))
        (vim.api.nvim_buf_set_lines 0 0 -1 false [:unsaved])
        (local windows (length (vim.api.nvim_list_wins)))
        (vim.cmd "WtRemove!")
        (vim.cmd "Wt merge")
        (vim.cmd "Wt step prune")
        [(length notices)
         (vim.tbl_count
           (vim.tbl_filter (fn [m] (not= (m:find "unsaved buffers" 1 true) nil)) notices))
         (= (length (vim.api.nvim_list_wins)) windows) (= (vim.uv.cwd) _G.feat)
         (_G.registered _G.feat) (vim.api.nvim_get_current_line)]))
    [3 3 true true true :unsaved]))

(deftest live ":Wt remove of another worktree drops its session and stays put"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (assert (worktrees.switch _G.repo))
        (local session (worktrees.session_file _G.feat))
        (assert (= (vim.fn.filereadable session) 1))
        (vim.cmd "Wt remove feat")
        (assert (vim.wait 10000 (fn [] (= (vim.fn.filereadable session) 0))))
        [(= (vim.uv.cwd) _G.repo) (_G.registered _G.feat)
         (vim.fn.filereadable (worktrees.session_file _G.repo))]))
    [true false 1]))

(deftest live ":Wt merge enters main once the merged worktree is deregistered"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (_G.git _G.feat :commit "-q" "--allow-empty" "-m" "feature work")
        (local head (_G.git _G.feat :rev-parse :HEAD))
        (vim.cmd "Wt merge --yes --no-hooks --no-commit --no-rebase")
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        [(= (_G.git _G.repo :rev-parse :main) head) (_G.registered _G.feat)
         (vim.fn.filereadable (worktrees.session_file _G.feat))]))
    [true false 0]))

(deftest live ":Wt merge into another branch enters the worktree Worktrunk directs to"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (var dev (.. (vim.fs.dirname _G.repo) "/dev"))
        (_G.git _G.repo :worktree :add "-q" "-b" :dev dev)
        (set dev (worktrees.canonical dev))
        (_G.git _G.feat :commit "-q" "--allow-empty" "-m" "feature work")
        (local head (_G.git _G.feat :rev-parse :HEAD))
        (vim.cmd "Wt merge dev --yes --no-hooks --no-commit --no-rebase")
        (local entered
          (vim.wait 10000
            (fn []
              (local cwd (vim.uv.cwd))
              (and (not= cwd nil) (= (worktrees.canonical cwd) dev)))))
        [entered (= (_G.git dev :rev-parse :HEAD) head) (_G.registered _G.feat)]))
    [true true false]))

(deftest live ":Wt step prune leaves a merged current worktree for main"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (_G.git _G.repo :merge "-q" "--ff-only" :feat)
        (vim.cmd "Wt step prune --yes --min-age 0s")
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        [(_G.registered _G.feat)
         (vim.fn.filereadable (worktrees.session_file _G.feat))]))
    [false 0]))

(deftest live "leaving a removed worktree unloads its open directory buffer"
  (setup-inside-feature)
  (eq
    (child.lua_func
      (fn []
        (vim.cmd.edit (vim.fn.fnameescape _G.feat))
        (assert (= vim.bo.filetype :directory))
        (local directory (vim.api.nvim_get_current_buf))
        (vim.cmd :WtRemove)
        (assert (vim.wait 10000 (fn [] (= (vim.uv.cwd) _G.repo))))
        [(vim.api.nvim_buf_is_loaded directory) (_G.registered _G.feat)]))
    [false false]))

(deftest live "Space W shows the shared prompt and marks the active checkout"
  (child.lua_func
    (fn []
      (local base (vim.fn.tempname))
      (local repo (.. base "/main"))
      (vim.fn.mkdir repo "p")
      (fn git [...]
        "Run Git in the temporary checkout."
        (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"])
        (vim.list_extend cmd [...])
        (vim.fn.system cmd)
        nil)
      (git :init "-q" "-b" :main)
      (vim.fn.writefile [:alpha] (.. repo "/a.txt"))
      (git :add ".")
      (git :commit "-q" "-m" :init)
      (vim.cmd.cd repo)
      (set vim.ui.select
        (fn [items opts on-choice]
          (set _G.worktree_menu {:prompt opts.prompt :label (opts.format_item (. items 1))})
          (on-choice nil)
          nil))))
  (local cwd (child.fn.getcwd))
  (child.type_keys "<Space>W")
  (local menu (child.lua_func (fn [] _G.worktree_menu)))
  (eq menu.prompt
    (child.lua_func #(. (require :config.pickers) :PROMPTS :worktrees)))
  (eq (vim.endswith menu.label "(current)") true)
  (eq (child.fn.getcwd) cwd))

(deftest live "startup opens the file picker only on a first workspace visit"
  (local dirs
    (child.lua_func
      (fn []
        (local workspaces (require :config.worktrees))
        (local from (vim.fn.tempname))
        (local to (vim.fn.tempname))
        (vim.fn.mkdir from "p")
        (vim.fn.mkdir to "p")
        (vim.cmd.cd from)
        (local calls [])
        (tset (require :fzf-lua) :files
          (fn [opts]
            (table.insert calls opts.cwd)
            nil))
        (assert (workspaces.switch to))
        (assert (workspaces.switch from))
        [calls (workspaces.canonical to)])))
  (eq (. dirs 1) [(. dirs 2)]))

(deftest live "switching round-trips workspaces"
  (local result
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (set worktrees.on_first_visit (fn [] nil))
        (local base (vim.fn.tempname))
        (local repo (.. base "/main"))
        (vim.fn.mkdir repo "p")
        (fn git [...]
          "Run Git in the temporary checkout."
          (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"])
          (vim.list_extend cmd [...])
          (vim.fn.system cmd)
          nil)
        (git :init "-q" "-b" :main)
        (vim.fn.writefile [:alpha] (.. repo "/a.txt"))
        (git :add ".")
        (git :commit "-q" "-m" :init)
        (git :worktree :add "-q" (.. base "/feat") "-b" :feat)
        (vim.cmd.cd repo)
        (vim.cmd.edit (.. repo "/a.txt"))
        (local ok1 (worktrees.switch (.. base "/feat")))
        (local cwd-is-feat
          (= (vim.uv.fs_realpath (assert (vim.uv.cwd))) (vim.uv.fs_realpath (.. base "/feat"))))
        (local first-visit-buffer (vim.api.nvim_buf_get_name 0))
        (vim.cmd.edit (.. base "/feat/b.txt"))
        (vim.cmd "silent write")
        (local ok2 (worktrees.switch repo))
        (local back-in-main (vim.fs.basename (vim.api.nvim_buf_get_name 0)))
        (local ok3 (worktrees.switch (.. base "/feat")))
        (local back-in-feat (vim.fs.basename (vim.api.nvim_buf_get_name 0)))
        {: ok1
         : ok2
         : ok3
         :cwd_is_feat cwd-is-feat
         :first_visit_buffer first-visit-buffer
         :back_in_main back-in-main
         :back_in_feat back-in-feat})))
  (eq result.ok1 true)
  (eq result.cwd_is_feat true)
  (eq result.first_visit_buffer "")
  (eq result.ok2 true)
  (eq result.back_in_main :a.txt)
  (eq result.ok3 true)
  (eq result.back_in_feat :b.txt))

(deftest live "an unavailable destination leaves buffers, sessions and hooks untouched"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local workspaces (require :config.worktrees))
        (local missing (.. _G.repo "/missing"))
        (vim.cmd.edit (.. _G.repo "/a.txt"))
        (vim.cmd.vsplit)
        (local buf (vim.api.nvim_get_current_buf))
        (local windows (vim.api.nvim_list_wins))
        (local seen [])
        (local errors [])
        (vim.api.nvim_create_autocmd :User
          {:pattern [:WorkspaceLeave :WorkspaceSave :WorkspaceEnter]
           :callback (fn [ev]
             (table.insert seen ev.match)
             nil)})
        (local notify vim.notify)
        (set vim.notify
          (fn [msg level]
            (when (and (= level vim.log.levels.ERROR) (msg:find missing 1 true))
              (table.insert errors msg)
              nil)))
        (local switched (workspaces.switch missing))
        (local saved (workspaces.session_file _G.repo))
        (local written (vim.fn.filereadable saved))
        (vim.fn.writefile ["keep this session"] saved)
        (local evacuated (workspaces.evacuate _G.repo missing))
        (set vim.notify notify)
        (local contents (vim.fn.readfile saved))
        (workspaces.delete_session _G.repo)
        [switched evacuated written contents seen (length errors)
         (= (vim.uv.cwd) _G.repo) (= (vim.api.nvim_get_current_buf) buf)
         (vim.deep_equal windows (vim.api.nvim_list_wins))]))
    [false false 0 ["keep this session"] [] 2 true true true]))

(deftest live "the current workspace is a no-op even with an unsaved buffer"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local workspaces (require :config.worktrees))
        (local seen [])
        (vim.api.nvim_create_autocmd :User
          {:pattern [:WorkspaceLeave :WorkspaceSave :WorkspaceEnter]
           :callback (fn [ev]
             (table.insert seen ev.match)
             nil)})
        (vim.api.nvim_buf_set_lines 0 0 -1 false [:unsaved])
        (local ok (workspaces.switch (.. _G.repo "/.")))
        [ok seen vim.bo.modified (vim.api.nvim_get_current_line)
         (= _G.first_visit nil)]))
    [true [] true :unsaved true]))

(deftest live "switching announces leave, save, and enter in order"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (local feat (worktrees.canonical (.. (vim.fs.dirname _G.repo) "/feat")))
        (local seen [])
        (vim.api.nvim_create_autocmd :User
          {:pattern [:WorkspaceSave :WorkspaceLeave :WorkspaceEnter]
           :callback (fn [args]
             (table.insert seen
               [args.match (or args.data.root args.data.from) args.data.to (vim.uv.cwd)]))})
        (assert (worktrees.switch feat))
        [(and (= (. seen 1 1) :WorkspaceLeave) (= (. seen 1 2) _G.repo)
           (= (. seen 1 3) feat)
           (= (. seen 1 4) _G.repo))
         (and (= (. seen 2 1) :WorkspaceSave) (= (. seen 2 2) _G.repo))
         (and (= (. seen 3 1) :WorkspaceEnter) (= (. seen 3 2) _G.repo)
           (= (. seen 3 3) feat)
           (= (. seen 3 4) feat))
         (length seen)]))
    [true true true 3]))

(deftest live "leaving a removed worktree announces it without saving it"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (local feat (worktrees.canonical (.. (vim.fs.dirname _G.repo) "/feat")))
        (assert (worktrees.switch feat))
        (local seen [])
        (vim.api.nvim_create_autocmd :User
          {:pattern [:WorkspaceSave :WorkspaceLeave :WorkspaceEnter]
           :callback (fn [args] (table.insert seen [args.match args.data.from args.data.to]))})
        (assert (worktrees.evacuate feat _G.repo))
        (vim.tbl_map (fn [event] (table.concat event " ")) seen)))
    [(.. "WorkspaceLeave "
       (child.lua_func
         (fn []
           ((. (require :config.worktrees) :canonical) (.. (vim.fs.dirname _G.repo) "/feat"))))
       " "
       (child.lua_func (fn [] _G.repo)))
     (.. "WorkspaceEnter "
       (child.lua_func
         (fn []
           ((. (require :config.worktrees) :canonical) (.. (vim.fs.dirname _G.repo) "/feat"))))
       " "
       (child.lua_func (fn [] _G.repo)))]))

(deftest live "a switch can run its own first-visit action"
  (setup-wt-command)
  (eq
    (child.lua_func
      (fn []
        (local feat
          ((. (require :config.worktrees) :canonical) (.. (vim.fs.dirname _G.repo) "/feat")))
        (var ran nil)
        (assert
          ((. (require :config.worktrees) :switch) feat (fn [] (set ran (vim.uv.cwd)))))
        [(= ran feat) (= _G.first_visit nil)]))
    [true true]))

(deftest live "switch is blocked while buffers are modified"
  (local result
    (child.lua_func
      (fn []
        (local worktrees (require :config.worktrees))
        (set worktrees.on_first_visit (fn [] nil))
        (local base (vim.fn.tempname))
        (local repo (.. base "/main"))
        (vim.fn.mkdir repo "p")
        (fn git [...]
          "Run Git in the temporary checkout."
          (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"])
          (vim.list_extend cmd [...])
          (vim.fn.system cmd)
          nil)
        (git :init "-q" "-b" :main)
        (vim.fn.writefile [:alpha] (.. repo "/a.txt"))
        (git :add ".")
        (git :commit "-q" "-m" :init)
        (git :worktree :add "-q" (.. base "/feat") "-b" :feat)
        (vim.cmd.cd repo)
        (vim.cmd.edit (.. repo "/a.txt"))
        (vim.api.nvim_buf_set_lines 0 -1 -1 false [:dirty])
        (local ok (worktrees.switch (.. base "/feat")))
        {: ok
         :cwd_unchanged (= (vim.uv.fs_realpath (assert (vim.uv.cwd))) (vim.uv.fs_realpath repo))
         :still_modified vim.bo.modified})))
  (eq result.ok false)
  (eq result.cwd_unchanged true)
  (eq result.still_modified true))

T
