(local server
  {:cmd [:pyright-langserver "--stdio"]
   :filetypes [:python]
   :root_markers ["pyproject.toml" "pyrightconfig.json" "setup.py" "requirements.txt" ".git"]})

(fn venv-python [root]
  "Find the project's executable .venv interpreter, if present."
  (when root
    (local python (vim.fs.joinpath root ".venv" :bin :python))
    (when (= 1 (vim.fn.executable python)) python)))

(fn use-project-venv [client]
  "Send Pyright the project interpreter while preserving its existing analysis settings."
  (local python (venv-python client.root_dir))
  (when python
    (set client.settings
         (vim.tbl_deep_extend :force client.settings {:python {:pythonPath python}}))
    (client:notify :workspace/didChangeConfiguration {:settings client.settings}))
  nil)

(fn setup [name]
  "Configure Pyright on init because Neovim copies client settings before before_init runs."
  (vim.lsp.config name {:on_init use-project-venv}))

{: server : setup :venv_python venv-python :use_project_venv use-project-venv}
