-- Generated from fnl/config/languages/python.fnl by make fennel. Edit the Fennel source.
local function venv_python(root)
  if root then
    local python = vim.fs.joinpath(root, ".venv", "bin", "python")
    if (1 == vim.fn.executable(python)) then
      return python
    else
      return nil
    end
  else
    return nil
  end
end
local function use_project_venv(client)
  local python = venv_python(client.root_dir)
  if python then
    client.settings = vim.tbl_deep_extend("force", client.settings, {python = {pythonPath = python}})
    client:notify("workspace/didChangeConfiguration", {settings = client.settings})
  else
  end
  return nil
end
local helpers = {venv_python = venv_python, use_project_venv = use_project_venv}
return {name = "pyright", server = {cmd = {"pyright-langserver", "--stdio"}, filetypes = {"python"}, root_markers = {"pyproject.toml", "pyrightconfig.json", "setup.py", "requirements.txt", ".git"}, on_init = use_project_venv}, legacy = helpers, venv_python = venv_python, use_project_venv = use_project_venv}
