;; Exercise picker, Worktrunk and review entry points with only declared imports.
(local root (assert (vim.uv.cwd)))
(local base (vim.fn.tempname))
(set vim.env.XDG_STATE_HOME (.. base "/state"))

(fn directory [name]
  "Create an isolated workspace with no Git metadata or previous session."
  (local path (vim.fs.joinpath base name))
  (vim.fn.mkdir path :p)
  (assert (vim.uv.fs_realpath path)))

(fn load-feature [name dependencies]
  "Allow a feature to require only its declared dependencies, including inside callbacks."
  (fn dependency [module]
    "Identify the caller and missing dependency if a new import slips in."
    (assert (. dependencies module) (.. name " unexpectedly required " module)))
  (local env (setmetatable {:require dependency} {:__index _G}))
  (local path (vim.fs.joinpath root "lua/config" (.. name ".lua")))
  ((_G.setfenv (assert (loadfile path)) env)))

(local first (directory :first))
(local second (directory :second))
(vim.cmd.cd (vim.fn.fnameescape first))
(local workspaces (load-feature :worktrees {}))
(workspaces.setup)
(assert (workspaces.switch second))
(assert (= second (vim.uv.cwd)))
(assert (= 1 (vim.fn.filereadable (workspaces.session_file first))))

;; Reading command descriptions and native help needs no picker or preview buffer.
(local palette (load-feature :commands {}))
(fn probe-docs []
  "Look up the visible command again after a buffer-local override changes."
  (local probe (assert (: (vim.iter (palette.list)) :find #(= $1.name :PaletteProbe))))
  (palette.docs probe.name probe.definition))
(vim.api.nvim_create_user_command :PaletteProbe "" {:desc "Describe all buffers"})
(vim.api.nvim_buf_create_user_command 0 :PaletteProbe "" {:desc "Describe this buffer"})
(assert (vim.deep_equal (probe-docs) ["Describe this buffer"]))
(vim.api.nvim_buf_del_user_command 0 :PaletteProbe)
(assert (vim.deep_equal (probe-docs) ["Describe all buffers"]))
(vim.api.nvim_del_user_command :PaletteProbe)
(assert (> (length (palette.docs :split)) 0))

(local ui (load-feature :picker_ui {}))
(local (preview close) (ui.path_preview))
(local buf (. (preview first) :buf))
(assert (vim.api.nvim_buf_is_loaded buf))
(close)
(assert (not (vim.api.nvim_buf_is_valid buf)))

;; Keep two native selections outstanding to check that each owns its preview.
(local original-select vim.ui.select)
(local menus [])
(local options {:kind :test :prompt "Test> " :format_item tostring :contents ui.path_contents})
(set vim.ui.select
  (fn [items opts choose]
    (assert (and (= opts.kind :test) (= opts.prompt options.prompt) (= opts.format_item tostring)))
    (table.insert menus {:buf (. (opts.preview_item (. items 1)) :buf) : choose})))
(fn cancelled []
  "Fail if a dismissed or failed menu triggers its action."
  (error "Unexpected selection"))
(ui.select_with_preview [first] options cancelled)
(var accepted false)
(ui.select_with_preview [second] options
  (fn [item index]
    (assert (not (vim.api.nvim_buf_is_valid (. menus 2 :buf))))
    (assert (and (= second item) (= index 1)))
    (set accepted true)))
(assert (not= (. menus 1 :buf) (. menus 2 :buf)))
((. menus 1 :choose) nil)
(assert (not (vim.api.nvim_buf_is_valid (. menus 1 :buf))))
(assert (vim.api.nvim_buf_is_valid (. menus 2 :buf)))
((. menus 2 :choose) second 1)
(assert accepted)

(var failed-preview nil)
(set vim.ui.select
  (fn [items opts]
    (set failed-preview (. (opts.preview_item (. items 1)) :buf))
    (error "menu failed" 0)))
(local (ok err) (pcall ui.select_with_preview [first] options cancelled))
(set vim.ui.select original-select)
(assert (and (not ok) (= err "menu failed") (not (vim.api.nvim_buf_is_valid failed-preview))))

(local deps {:config.picker_ui ui})
(local collision {:config.picker_ui {:PROMPTS {:files "Other files> "}}})
(local (loaded message) (pcall load-feature :pickers collision))
(assert (and (not loaded) (message:find "Duplicate picker files" 1 true)))
(local pickers (load-feature :pickers deps))
(assert (= ui.PROMPTS.worktrees pickers.PROMPTS.worktrees "Worktrees> "))
(assert (not ui.PROMPTS.files))

;; Local pickers work without sessions or the worktree menu. A provider can mutate its options.
(fn capture [opts]
  "Return the exact options passed to a stubbed fzf-lua method."
  opts)
(set deps.fzf-lua {:buffers capture :lsp_definitions capture :lsp_references capture})
(assert (vim.deep_equal (pickers.buffers) {:prompt "Buffers> "}))
(local definition (pickers.definitions))
(assert (vim.deep_equal definition {:prompt "Definitions> " :jump1 true}))
(set definition.jump1 false)
(assert (. (pickers.definitions) :jump1))
(assert (vim.deep_equal (pickers.references) {:prompt "References> " :jump1 false}))

;; The focused file belongs to a linked checkout outside the active session.
(local project (load-feature :project {}))
(tset deps :config.project project)
(set deps.fzf-lua {:files capture :live_grep capture :git_status capture})
(local checkout (directory "project #1"))
(local src (directory "project #1/src"))
(vim.fn.writefile ["gitdir: ../metadata"] (.. checkout "/.git"))
(vim.api.nvim_buf_set_name 0 (.. src "/main.txt"))
(assert (= (project.buffer_dir) src))
(assert (= (project.root) checkout))
(assert (= (. (pickers.files) :cwd) checkout))
(assert (= (. (pickers.global_search) :cwd) checkout))
(assert (= (. (pickers.changed_files) :cwd) checkout))
(assert (= (. (pickers.files_cwd) :cwd) second))

(fn scan [_ opts]
  "Check the root passed to ripgrep and return one matching directory."
  (assert (= opts.cwd checkout))
  {:stdout "src/main.txt\0"})
(tset deps :config.explorer
      (load-feature :explorer {:config.project project :config.picker_ui ui
                               :config.async {:checked scan} :config.git {:ignored (fn [] {})}}))
(local prompts {})
(set vim.ui.select
  (fn [_ opts choose]
    (tset prompts opts.kind opts.prompt)
    (choose nil)))
(pickers.explorer_buffer_dir)
(: (pickers.directories) :wait 2000)
(set vim.ui.select original-select)
(assert (= prompts.explorer (.. (vim.fn.fnamemodify src ":~") "/")))
(assert (= prompts.directories (.. (vim.fn.fnamemodify checkout ":~") "/**/")))
(assert (= (workspaces.current_root) second))

;; Outside Git, ordinary files use the cwd and directory buffers search themselves.
(local plain (directory :plain))
(vim.api.nvim_buf_set_name 0 (.. plain "/file.txt"))
(assert (= (project.root) second))
(vim.api.nvim_buf_set_name 0 plain)
(set vim.bo.filetype :directory)
(assert (= (project.root) plain))
(vim.cmd.enew)
(set deps.fzf-lua nil)

(tset deps :config.worktrees workspaces)
(pickers.setup)
(assert (= workspaces.on_first_visit pickers.files))
;; A saved session must restore without loading fzf-lua or Worktrunk.
(assert (workspaces.switch first))
(assert (= first (vim.uv.cwd)))

(local calls [])
(set deps.fzf-lua {:files #(table.insert calls $1.cwd)})
(local third (directory "new checkout"))
(assert (workspaces.switch third))
(assert (vim.deep_equal calls [third]))

(fn custom-visit []
  "Record an explicit first-visit preference across repeated setup calls."
  (table.insert calls :custom))
(workspaces.setup {:on_first_visit custom-visit})
(workspaces.setup)
(pickers.setup)
(assert (workspaces.switch (directory :fourth)))
(assert (workspaces.switch (directory :fifth) #(table.insert calls :override)))
(assert (vim.deep_equal calls [third :custom :override]))

;; The commands use native windows and selection without the shell or picker registry.
(local float (load-feature :float {}))
(local window (float.open (vim.api.nvim_create_buf false true)))
(assert (= :editor (. (vim.api.nvim_win_get_config window) :relative)))
(vim.api.nvim_win_close window true)

;; Saved Worktrunk output can be parsed and formatted with Neovim alone.
(local adapter (load-feature :worktrunk {}))
(local report {:items [{:branch :main :worktree {:path "/a" :changes {:diff {:added 3}}}}
                       {:branch :unattached}
                       {:head {:short_sha :abc123} :worktree {:path "/long"}}]})
(local rows (adapter.parse_list (vim.json.encode report)))
(local (result hook-error)
  (adapter.switch_result {:code 1 :stdout (vim.json.encode {:path "/new tree"}) :stderr "hook failed\n"}))
(assert (= result.path "/new tree"))
(assert (= hook-error "Worktrunk failed: hook failed"))
(set adapter.available (fn [] false))
(local (created missing) (adapter.create first {:branch :topic}))
(assert (and (not created) (= missing adapter.missing)))

;; Completing an existing checkout only needs the Git registry.
(fn checkouts [cwd timeout]
  "Supply a detached checkout and a primary branch within the completion time limit."
  (assert (and (= cwd first) (= timeout 150)))
  (values [{:path second} {:path first :branch :main}] first))
(local completion (load-feature :worktrunk {:config.git {: checkouts}}))
(set completion.available (fn [] true))
(assert (vim.deep_equal (completion.complete first [:switch ""]) [second :main]))

(local menu-deps {})
(local menu (load-feature :worktree_picker menu-deps))
(assert (= "+3 uncommitted" (menu.status (. rows 1))))
(assert (vim.deep_equal (menu.labels rows "/long")
                        ["main    /a     +3 uncommitted" "abc123  /long  (current)"]))
(assert (= "abc123  /long" (. (menu.labels rows) 2)))
(tset deps :config.worktree_picker menu)
(assert (= "+3 uncommitted" (pickers.worktree_status {:added 3})))

;; The menu must recognize the active checkout while preserving Worktrunk's spelling.
(local active (assert (vim.uv.cwd)))
(local alias (vim.fs.joinpath base "linked checkout"))
(assert (vim.uv.fs_symlink active alias))
(local wt {:list (fn [cwd]
                   (assert (= cwd active))
                   [{:path first :branch :other} {:path alias :branch :main}])})
(tset menu-deps :config.worktrees workspaces)
(tset menu-deps :config.picker_ui ui)
(tset menu-deps :config.worktrunk wt)
(local command-deps {:config.worktrunk wt :config.worktrees workspaces :config.float float})
(local commands (load-feature :worktrunk_command command-deps))
(commands.setup)
(tset command-deps :config.worktree_picker menu)
(local select vim.ui.select)
(var menu-count 0)
(set vim.ui.select
  (fn [items opts choose]
    (assert (and (= :worktree opts.kind) (= ui.PROMPTS.worktrees opts.prompt)))
    (assert (not (vim.endswith (opts.format_item (. items 1)) "(current)")))
    (assert (= alias (. items 2 :path)))
    (assert (vim.endswith (opts.format_item (. items 2)) "linked checkout  (current)"))
    (set menu-count (+ menu-count 1))
    (choose nil)))
(vim.cmd.Worktrees)
(vim.cmd.Wt)
(vim.cmd.Wt :switch)
(set vim.ui.select select)
(assert (= 3 menu-count))

;; Saved reviews and stack navigation need no GitHub client, Worktrunk or picker.
(local check (load-feature "review/check" {}))
(local stack (load-feature "review/stack" {:config.review.check check}))
(assert (= 2 (stack.adjacent_pr [{:number 1 :state :OPEN} {:number 2 :state :OPEN}] 1 1)))
(local common (directory :common))
(var branch :review)
(local git
  {:sync (fn [_ _ flag]
           (case flag
             "--path-format=absolute" common
             "--abbrev-ref" branch
             _ (error (.. "Unexpected Git argument " flag))))})
(local state (load-feature "review/state"
               {:config.git git :config.worktrees workspaces :config.review.check check}))
(local data (state.read (state.root)))
(local pr1 (directory :pr1))
(local pr2 (directory :pr2))
(local head (string.rep "a" 40))
(local base-sha (string.rep "b" 40))
(set data.github {:host "code.example.org" :name "team/project"})
(set data.reviews {"1" {:path pr1 :number 1 :branch :review :ready true}
                   "2" {:path pr2 :number 2 :branch :review :ready true
                        :head_sha head :base_sha base-sha}})
(state.save data)
(local checkout-deps {:config.review.state state :config.git git :config.worktrees workspaces})
(local worktree (load-feature "review/worktree" checkout-deps))
(local review-deps {:config.review.state state :config.review.stack stack
                    :config.review.worktree worktree})
(local review (load-feature :review review-deps))

(fn visit [number path]
  "Wait for the review command to finish switching into the expected checkout."
  (vim.cmd.ReviewPR (tostring number))
  (assert (vim.wait 2000 #(not review.busy)))
  (assert (= path (vim.uv.cwd))))

(review.setup)
(visit 1 pr1)
(assert (= :custom (. calls 4)))
(review.setup {:on_first_visit #(table.insert calls (vim.uv.cwd))})
(review.setup)
(visit 2 pr2)
(assert (= pr2 (. calls 5)))
(local browser vim.ui.open)
(var opened nil)
(set vim.ui.open (fn [url] (set opened url)))
(vim.cmd.ReviewOpen)
(set vim.ui.open browser)
(assert (= opened "https://code.example.org/team/project/pull/2"))

;; Only the explicitly supplied fake API handles requests. No checkout tools are present.
(local requests [])
(fn request [repo endpoint path ...]
  "Record snapshot reads and check that approval names the reviewed commit."
  (assert (and (= repo.name "team/project") (= path pr2)))
  (table.insert requests endpoint)
  (case endpoint
    "pulls/2" {:number 2 :head {:sha head} :base {:sha base-sha}}
    "pulls/2/reviews"
    (do
      (assert (vim.deep_equal [...] ["--method" :POST "-f" "event=APPROVE" "-f" (.. "commit_id=" head)]))
      {:state :APPROVED :commit_id head})))
(local remote (load-feature "review/github"
                {:config.github {:api request} :config.review.check check :config.review.stack stack}))
(tset review-deps :config.review.github remote)
(local refs (load-feature "review/git" {:config.git git}))
(tset review-deps :config.review.refresh
      (load-feature "review/refresh"
        {:config.git git :config.review.git refs :config.review.state state :config.review.github remote}))
(local notices [])
(local notify vim.notify)
(set vim.notify #(table.insert notices $1))
(fn command [name]
  "Run one review task and return its final notification."
  (vim.cmd name)
  (assert (vim.wait 2000 #(not review.busy)))
  (table.remove notices))
(assert (= "PR #2 is already up to date" (command :ReviewRefresh)))
(set branch :unrelated)
(assert (string.find (command :ReviewApprove) "different branch" 1 true))
(assert (vim.deep_equal requests ["pulls/2"]))
(set branch :review)
(assert (= "Approved PR #2" (command :ReviewApprove)))
(assert (vim.deep_equal requests ["pulls/2" "pulls/2" "pulls/2/reviews"]))

;; Missing Worktrunk must stop cleanup before the editor leaves the review.
(tset checkout-deps :config.worktrunk {:check #(values nil "missing wt")})
(assert (string.find (command :ReviewDone) "missing wt" 1 true))
(assert (and (= pr2 (vim.uv.cwd)) (= 2 (. (state.current) :number))))
(set vim.notify notify)
(print "Picker, Worktrunk and review dependencies verified")
