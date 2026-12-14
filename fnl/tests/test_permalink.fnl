;; Verify commit links from remote parsing through visual selections and clipboard actions.
(local test (require :mini.test))
(local T (test.new_set))
(local eq test.expect.equality)
(local permalink (require :config.permalink))
(local remote (test.new_set))
(set T.parse_remote remote)

(tset remote "reads scp-like ssh remotes and strips .git"
  (fn []
    (eq (permalink.parse_remote "git@github.com:dimiro1/demo.git")
        {:host :github.com :path "dimiro1/demo"})))

(tset remote "reads https remotes with nested groups"
  (fn []
    (eq (permalink.parse_remote "https://gitlab.com/group/sub/repo")
        {:host :gitlab.com :path "group/sub/repo"})))

(tset remote "reads ssh:// remotes, dropping user and port"
  (fn []
    (eq (permalink.parse_remote "ssh://git@codeberg.org:2222/dimiro1/dotfiles.git")
        {:host :codeberg.org :path "dimiro1/dotfiles"})))

(tset remote "rejects what it cannot parse"
  (fn []
    (eq (permalink.parse_remote "/local/bare/repo.git") nil)
    (eq (permalink.parse_remote "") nil)))

(local anchor (test.new_set))
(set T.anchor anchor)

(tset anchor "is empty without a range"
  (fn []
    (eq (permalink.anchor (. permalink.hosts 1) nil) "")))

(tset anchor "uses the shared single-line form on every host"
  (fn []
    (each [_ spec (ipairs permalink.hosts)]
      (eq (permalink.anchor spec [7 7]) "#L7" spec.name))))

(tset anchor "formats ranges per host and normalizes order"
  (fn []
    (local hosts (collect [_ spec (ipairs permalink.hosts)] spec.name spec))
    (eq (permalink.anchor hosts.GitHub [3 9]) "#L3-L9")
    (eq (permalink.anchor hosts.Codeberg [3 9]) "#L3-L9")
    (eq (permalink.anchor hosts.GitLab [3 9]) "#L3-9")
    (eq (permalink.anchor hosts.GitHub [9 3]) "#L3-L9")))

(local build (test.new_set))
(set T.build build)

(tset build "assembles a github blob url"
  (fn []
    (eq (permalink.build "git@github.com:dimiro1/demo.git"
                         {:path "lua/config/permalink.lua" :commit :abc123 :range [3 3]})
        "https://github.com/dimiro1/demo/blob/abc123/lua/config/permalink.lua#L3")))

(tset build "assembles a gitlab url with /-/blob and its range style"
  (fn []
    (eq (permalink.build "https://gitlab.com/group/repo.git"
                         {:path "src/a.lua" :commit :abc123 :range [10 20]})
        "https://gitlab.com/group/repo/-/blob/abc123/src/a.lua#L10-20")))

(tset build "assembles a codeberg src/commit url"
  (fn []
    (eq (permalink.build "git@codeberg.org:dimiro1/.emacs.d.git"
                         {:path "user-lisp/d1-git-permalink.el" :commit :abc123 :range [10 20]})
        "https://codeberg.org/dimiro1/.emacs.d/src/commit/abc123/user-lisp/d1-git-permalink.el#L10-L20")))

(tset build "percent-encodes path bytes that hosts misread"
  (fn []
    (eq (permalink.build "git@github.com:u/r.git" {:path "dir with space/λ#1?%.lua" :commit :abc})
        "https://github.com/u/r/blob/abc/dir%20with%20space/%CE%BB%231%3F%25.lua")))

(tset build "returns the repository root url without a path"
  (fn []
    (eq (permalink.build "git@github.com:u/r.git" {}) "https://github.com/u/r")))

(tset build "fails on unsupported hosts, unparseable remotes, missing commit"
  (fn []
    (fn fails [origin options message]
      "Check both return values of a failed link build."
      (local (url err) (permalink.build origin options))
      (eq url nil)
      (eq err message))
    (fails "git@bitbucket.org:u/r.git" {} "unsupported git host: bitbucket.org")
    (fails "not a remote" {} "cannot parse git remote: not a remote")
    (fails "git@github.com:u/r.git" {:path "a.txt"} "no commit to pin the link to")))

(local (live child) (dofile "tests/helpers/editor.lua"))
(tset T "in a live instance" live)

(fn record-messages []
  "Keep notifications in the child for assertions about success and failure."
  (set _G.messages [])
  (set vim.notify (fn [msg level] (table.insert _G.messages {: msg : level}))))

(fn last-message []
  "Read the most recent notification after an action."
  (child.lua_func (fn [] (. _G.messages (length _G.messages)))))

(fn prepare-repo []
  "Commit a five-line file and replace the clipboard provider in the child."
  (var clip [])
  (fn copy [lines]
    "Store the copied lines in memory."
    (set clip lines))
  (fn paste []
    "Read the current clipboard without touching the system clipboard."
    clip)
  (set vim.g.clipboard {:name :fake :copy {"+" copy "*" copy} :paste {"+" paste "*" paste}})
  (local repo (vim.fn.tempname))
  (vim.fn.mkdir repo :p)
  (fn git [...]
    "Run Git locally without user hooks or commit signing."
    (local cmd [:git "-C" repo "-c" "user.email=t@t" "-c" "user.name=t"
                "-c" "commit.gpgsign=false" "-c" "core.hooksPath=/dev/null"])
    (local out (vim.fn.systemlist (vim.list_extend cmd [...])))
    (assert (= vim.v.shell_error 0) (table.concat out "\n"))
    out)
  (git :init "-q" "-b" :main)
  (vim.fn.writefile [:one :two :three :four :five] (.. repo "/a.txt"))
  (git :add ".")
  (git :commit "-q" "-m" :init)
  (git :remote :add :origin "git@github.com:dimiro1/demo.git")
  (vim.cmd.edit (.. repo "/a.txt"))
  (. (git :rev-parse :HEAD) 1))

(fn expected-link [anchor-text]
  "Open the fixture and return the expected URL pinned to its new commit."
  (child.lua_func record-messages)
  (local sha (child.lua_func prepare-repo))
  (.. "https://github.com/dimiro1/demo/blob/" sha "/a.txt#" anchor-text))

(fn intercept-browser []
  "Record the requested URL without opening a browser."
  (set vim.ui.open (fn [url] (set vim.g.opened url))))

(fn copy-link []
  "Copy a permalink through its Lua entry point in the live editor."
  (child.lua_func #((. (require :config.permalink) :copy))))

(tset live ":Permalink registers both actions for completion"
  (fn []
    (eq (child.fn.exists ":Permalink") 2)
    (eq (child.fn.getcompletion "Permalink " :cmdline) [:copy :open])))

(tset live "space-l and space-L are mapped in normal and visual mode"
  (fn []
    (fn mapped? [lhs mode]
      "Check for the mapping without sending its callback over RPC."
      (not (vim.tbl_isempty (vim.fn.maparg lhs mode false true))))
    (each [_ lhs (ipairs ["<Leader>l" "<Leader>L"])]
      (each [_ mode (ipairs [:n :x])]
        (eq (child.lua_func mapped? lhs mode) true (.. mode " " lhs))))))

(tset live "copy pins the cursor line to the head commit"
  (fn []
    (local expected (expected-link :L3))
    (child.api.nvim_win_set_cursor 0 [3 0])
    (copy-link)
    (eq (child.fn.getreg "+") expected)
    (eq (last-message) {:msg (.. "copied permalink: " expected)})))

(tset live "visual space-l copies the line range and leaves visual mode"
  (fn []
    (local expected (expected-link :L2-L4))
    (child.type_keys "2gg" "V" "2j" " l")
    (eq (child.fn.getreg "+") expected)
    (eq (child.fn.mode) :n)))

(tset live "visual space-L opens a reversed block selection in line order"
  (fn []
    (local expected (expected-link :L2-L4))
    (child.lua_func intercept-browser)
    (child.type_keys "4gg" "<C-v>" "2k")
    (eq (child.lua_func #((. (require :config.permalink) :current_range))) [4 2])
    (child.type_keys " L")
    (eq child.g.opened expected)
    (eq (child.fn.mode) :n)))

(tset live ":Permalink takes a command range"
  (fn []
    (local expected (expected-link :L2-L4))
    (child.cmd "2,4Permalink")
    (eq (child.fn.getreg "+") expected)))

(tset live "open routes through vim.ui.open"
  (fn []
    (local expected (expected-link :L5))
    (child.lua_func intercept-browser)
    (child.api.nvim_win_set_cursor 0 [5 0])
    (child.lua_func #((. (require :config.permalink) :open)))
    (eq child.g.opened expected)))

(tset live ":Permalink open reports browser failure without claiming success"
  (fn []
    (local expected (expected-link :L1-L3))
    (child.lua_func
      (fn []
        (set vim.ui.open (fn [url]
                           (set vim.g.opened url)
                           (values nil "browser unavailable")))
        (set _G.messages [])))
    (child.cmd "1,3Permalink open")
    (eq child.g.opened expected)
    (eq (child.lua_func (fn [] _G.messages))
        [{:msg "browser unavailable" :level vim.log.levels.ERROR}])))

(tset live "uncommitted changes downgrade the link with a warning"
  (fn []
    (local expected (expected-link :L1))
    (child.fn.writefile [:six] (child.fn.expand "%:p") :a)
    (copy-link)
    (local message (last-message))
    (eq message.level vim.log.levels.WARN)
    (eq (not= (message.msg:find "uncommitted changes" 1 true) nil) true)
    (eq (child.fn.getreg "+") expected)))

(tset live "errors are reported, not thrown"
  (fn []
    (child.lua_func record-messages)
    (copy-link)
    (eq (last-message) {:msg "buffer has no file" :level vim.log.levels.ERROR})
    (fn open-file [name init?]
      "Open an untracked file with or without a surrounding repository."
      (local dir (child.fn.tempname))
      (child.fn.mkdir dir :p)
      (when init? (child.fn.systemlist [:git "-C" dir :init "-q"]))
      (local file (vim.fs.joinpath dir name))
      (child.fn.writefile [:x] file)
      (child.cmd (.. "edit " (child.fn.fnameescape file))))
    (open-file "plain.txt" false)
    (copy-link)
    (eq (. (last-message) :msg) "not in a git repository")
    (open-file "a.txt" true)
    (copy-link)
    (eq (. (last-message) :msg) "no 'origin' remote")))

T
