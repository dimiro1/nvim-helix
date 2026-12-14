;; Check when workflows need external tools, then verify arguments and errors with scripted replies.
(var calls [])
(var replies [])
(var closed false)

(fn script [...]
  "Start a new command trace and queue the replies in invocation order."
  (set calls [])
  (set replies [...]))

(fn system [argv opts done]
  "Record each command, checking its working directory, and return a scripted response."
  (case (. argv 1)
    :pending {:close (fn [_ on-close] (set closed true) (on-close))}
    command
    (do
      (when (vim.tbl_contains [:git :gh :rg] command)
        (assert (= opts.cwd "/workspace")))
      (table.insert calls argv)
      (local [code stdout stderr] (assert (table.remove replies 1)
                                         (.. "Unexpected command: " (vim.inspect argv))))
      (done {: code :signal 0 : stdout : stderr}))))

(fn load-feature [name overrides]
  "Allow the standalone tasks to use only Neovim and the shared async helper."
  (local editor (setmetatable overrides {:__index vim}))
  (fn dependency [module]
    "Reject accidental imports of another feature or the compatibility module."
    (assert (= module :config.async) (.. name " unexpectedly required " module))
    (require module))
  (local env (setmetatable {:vim editor :require dependency} {:__index _G}))
  ((_G.setfenv (assert (loadfile (.. "lua/config/" name ".lua"))) env)))

(local async (load-feature :async {: system}))
(tset package.loaded :config.async async)
(local pending (vim.async.run async.system [:pending]))
(pending:close)
(local (completed reason) (pending:pwait 2000))
(assert (and closed (not completed) (= reason :closed)))

;; A supplied remote and commit are enough to format a link in clean Neovim.
(local permalink (dofile "lua/config/permalink.lua"))
(permalink.setup)
(assert (= 2 (vim.fn.exists ":Permalink")))
(assert (= (permalink.build "git@gitlab.com:team/demo.git"
                           {:commit :abc123 :path "src/a #1.lua" :range [9 3]})
           "https://gitlab.com/team/demo/-/blob/abc123/src/a%20%231.lua#L3-9"))
(local (unnamed unnamed-error) (permalink.get))
(assert (and (not unnamed) (= unnamed-error "buffer has no file")))
(local plain (vim.fn.tempname))
(vim.fn.mkdir plain :p)
(vim.api.nvim_buf_set_name 0 (.. plain "/file.txt"))
(local (outside outside-error) (permalink.get))
(assert (and (not outside) (= outside-error "not in a git repository")))
(vim.cmd.enew)
(assert (not (. package.loaded :config.git)) "Permalinks loaded Git before finding a repository")

(local github (dofile "lua/config/github.lua"))
(local fork {:host "code.example.org" :name "team/fork"})
(local query "query($id: ID!) { node(id: $id) { id } }")
(fn lookup [repo]
  "Use the saved repository for both REST and GraphQL without consulting Git."
  (assert (= 17 (. (github.api repo "pulls/17" "/workspace") :number)))
  (. (github.graphql repo "/workspace" query {:id "a=b"}) :node :id))

(script [0 "{\"number\":17}"] [0 "{\"data\":{\"node\":{\"id\":\"a=b\"}}}"])
(assert (= (: (vim.async.run lookup fork) :wait 2000) "a=b"))
(assert (not (. package.loaded :config.git)) "Known GitHub repository triggered a Git lookup")
(assert (= (length calls) 2))
(assert (= (. calls 1 4) fork.host))
(assert (= (. calls 1 9) "repos/team/fork/pulls/17"))
(assert (vim.deep_equal (. calls 2)
         [:gh :api "--hostname" fork.host :graphql "-f" (.. "query=" query) "-f" "id=a=b"]))

(tset package.loaded :config.git (dofile "lua/config/git.lua"))
(tset package.loaded :config.github github)
(local git (dofile "lua/config/review/git.lua"))

(script [0 "https://github.com/example/fork.git\n"] [0 "repo metadata"])
(assert (= (: (git.resolve_origin "/workspace") :wait 2000) "repo metadata"))
(assert (vim.deep_equal calls
         [[:git :remote :get-url :origin]
          [:gh :repo :view "https://github.com/example/fork.git" "--json" "nameWithOwner,url"]]))

(script [0 "git@code.example.org:team/fork.git\n"]
        [0 "{\"url\":\"https://code.example.org/team/fork\",\"nameWithOwner\":\"team/fork\"}"])
(assert (vim.deep_equal (: (vim.async.run github.repository "/workspace") :wait 2000) fork))
(assert (= (. calls 2 4) "git@code.example.org:team/fork.git"))

(script [0 "url"] [0 "{\"nameWithOwner\":\"incomplete\"}"])
(local (valid message) (: (vim.async.run github.repository "/workspace") :pwait 2000))
(assert (and (not valid) (= message "invalid GitHub repository response") (= 2 (length calls))))

(local snapshot {:head_sha :head :base_sha :base})
(script [0 ""] [0 "common\n"])
(local task (git.fetch_snapshot "/workspace" snapshot))
(assert (not (task:completed)))
(assert (= (task:wait 2000) :common))
(assert (vim.deep_equal calls
         [[:git :fetch "--no-tags" "--no-write-fetch-head" :origin :head :base]
          [:git :merge-base :base :head]]))

(script [1 "" "network unavailable\n"])
(local (ok err) (: (git.fetch_snapshot "/workspace" snapshot) :pwait 2000))
(assert (and (not ok) (= err "git: network unavailable") (= 1 (length calls))))

(local explorer (load-feature :explorer {}))
(script [1 ""] [0 "src/b\000a\nb/c\000src/a\000"])
(assert (= 0 (length (: (explorer.directory_entries "/workspace") :wait 2000))))
(assert (vim.deep_equal (: (explorer.directory_entries "/workspace") :wait 2000) ["a\nb" :src]))
(assert (vim.deep_equal (. calls 1) [:rg "--files" "--hidden" "-g" "!.git" "-0"]))

;; A socket can appear twice and a listener can exit during lookup.
(var selected 0)
(var confirmed 0)
(var killed 0)
(local notices [])
(local processes
  (load-feature :processes
    {: system
     :ui {:select (fn [_ _ choose] (set selected (+ selected 1)) (choose nil))}
     :fn {:confirm (fn [] (set confirmed (+ confirmed 1)))}
     :uv {:kill (fn [] (set killed (+ killed 1)))}
     :notify (fn [msg level] (table.insert notices [msg level]))}))

(script [0 "13\n13\n24\n"] [0 "/bin/server\n"] [1 ""])
(local listeners (: (processes.processes_on_port 8080) :wait 2000))
(assert (= 3 (length calls)))
(assert (vim.deep_equal listeners [{:pid 13 :name :server} {:pid 24 :name "?"}]))

;; Cancel the picker and fail a lookup without ever reaching confirmation.
(script [0 "13\n24\n"] [0 "one"] [0 "two"])
(: (processes.kill 8080) :wait 2000)
(assert (and (= selected 1) (= 0 (length notices))))
(script [2 "" "lookup failed"])
(assert (not (: (processes.kill 8080) :pwait 2000)))
(assert (vim.deep_equal notices [["lsof: lookup failed" vim.log.levels.ERROR]]))
(assert (= confirmed killed 0))

;; The previous Lua entry points still return tasks and accept a custom PID parser.
(tset package.loaded :config.explorer explorer)
(tset package.loaded :config.processes processes)
(local workflows (dofile "lua/config/workflows.lua"))
(script [0 "dir/file\000"] [0 "pid=7"] [0 "test"])
(assert (vim.deep_equal (: (workflows.directory_entries "/workspace") :wait 2000) [:dir]))
(local legacy (workflows.listeners 8080 (fn [[line]] [(tonumber (line:match "%d+"))])))
(assert (vim.deep_equal (legacy:wait 2000) [{:pid 7 :name :test}]))
(print "Generated workflows verified")
