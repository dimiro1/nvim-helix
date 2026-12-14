;; Point Pyright at the project's virtual environment when one exists.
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

(local helpers {:venv_python venv-python :use_project_venv use-project-venv})

{:name :pyright
 :server {:cmd [:pyright-langserver "--stdio"]
          :filetypes [:python]
          :root_markers ["pyproject.toml" "pyrightconfig.json" "setup.py" "requirements.txt" ".git"]
          ;; Neovim copies client settings before before_init runs.
          :on_init use-project-venv}
 :legacy helpers
 :venv_python venv-python :use_project_venv use-project-venv}
