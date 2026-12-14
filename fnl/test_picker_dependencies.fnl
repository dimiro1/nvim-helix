;; Exercise sessions, previews and first visits with only declared imports.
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
(assert (workspaces.switch second))
(assert (= second (vim.uv.cwd)))
(assert (= 1 (vim.fn.filereadable (workspaces.session_file first))))

(local ui (load-feature :picker_ui {}))
(local (preview close) (ui.path_preview))
(local buf (. (preview first) :buf))
(assert (vim.api.nvim_buf_is_loaded buf))
(close)
(assert (not (vim.api.nvim_buf_is_valid buf)))

(local deps {:config.worktrees workspaces :config.picker_ui ui})
(local pickers (load-feature :pickers deps))
(pickers.setup)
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
(set workspaces.on_first_visit custom-visit)
(pickers.setup)
(assert (workspaces.switch (directory :fourth)))
(assert (workspaces.switch (directory :fifth) #(table.insert calls :override)))
(assert (vim.deep_equal calls [third :custom :override]))
(print "Picker and workspace dependencies verified")
