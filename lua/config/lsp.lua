-- Generated from fnl/config/lsp.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local references = require("config.document_highlight")
local servers = {gopls = {cmd = {"gopls"}, filetypes = {"go", "gomod", "gowork", "gotmpl"}, root_markers = {"go.work", "go.mod", ".git"}}, ts_ls = {cmd = {"typescript-language-server", "--stdio"}, filetypes = {"javascript", "javascriptreact", "typescript", "typescriptreact"}, root_markers = {"tsconfig.json", "jsconfig.json", "package.json", ".git"}}, pyright = {cmd = {"pyright-langserver", "--stdio"}, filetypes = {"python"}, root_markers = {"pyproject.toml", "pyrightconfig.json", "setup.py", "requirements.txt", ".git"}}, jdtls = {cmd = {"jdtls"}, filetypes = {"java"}, root_markers = {"settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts", "pom.xml", "mvnw", "gradlew", ".git"}, init_options = {extendedClientCapabilities = {classFileContentsSupport = true}}}, fennel_ls = {cmd = {"fennel-ls"}, filetypes = {"fennel"}, root_markers = {"flsproject.fnl", ".git"}}, lua_ls = {cmd = {"lua-language-server"}, filetypes = {"lua"}, root_markers = {".luarc.json", ".luarc.jsonc", ".git"}, settings = {Lua = {runtime = {version = "LuaJIT"}, workspace = {library = {vim.env.VIMRUNTIME, "${3rd}/luv/library"}, checkThirdParty = false}, diagnostics = {globals = {"MiniTest"}}}}}}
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
local function go_format(buf)
  return require("config.languages.go").format((buf or api.nvim_get_current_buf()))
end
local function class_contents(client, uri, buf)
  local reply = client:request_sync("java/classFileContents", {uri = uri}, 5000, buf)
  return ((reply and reply.result) or "")
end
local function open_jdt_class(buf, uri)
  local client = vim.lsp.get_clients({name = "jdtls"})[1]
  if client then
    local lines = vim.split(class_contents(client, uri, buf), "\n", {plain = true})
    local opts = vim.bo[buf]
    opts.modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    opts.filetype = "java"
    opts.modifiable = false
    opts.modified = false
    return vim.lsp.buf_attach_client(buf, client.id)
  else
    return nil
  end
end
local function dismiss_float(buf)
  local win = vim.b[(buf or api.nvim_get_current_buf())].lsp_floating_preview
  if (win and api.nvim_win_is_valid(win)) then
    api.nvim_win_close(win, true)
    return true
  else
    return false
  end
end
local function arm_dismiss(buf)
  local group = ("config.lsp.hover." .. buf)
  local function clear(owner)
    api.nvim_del_augroup_by_name(group)
    if (owner == vim.fn.maparg("<Esc>", "n", false, true).callback) then
      return vim.keymap.del("n", "<Esc>", {buffer = buf})
    else
      return nil
    end
  end
  local function dismiss()
    clear(dismiss)
    if not dismiss_float(buf) then
      return api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
    else
      return nil
    end
  end
  vim.keymap.set("n", "<Esc>", dismiss, {buffer = buf, nowait = true, desc = "Dismiss hover docs"})
  local group_8_ = vim.api.nvim_create_augroup(group, {clear = true})
  local function _9_()
    clear(dismiss)
    return nil
  end
  vim.api.nvim_create_autocmd({"CursorMoved", "CursorMovedI", "BufLeave", "BufWipeout"}, {buf = buf, callback = _9_, group = group_8_})
  return nil
end
local function hover()
  local buf = api.nvim_get_current_buf()
  vim.lsp.buf.hover()
  if (buf == api.nvim_get_current_buf()) then
    return arm_dismiss(buf)
  else
    return nil
  end
end
local function setup()
  for name, config in pairs(servers) do
    vim.lsp.config(name, config)
  end
  vim.lsp.config("pyright", {on_init = use_project_venv})
  vim.lsp.enable(vim.tbl_keys(servers))
  local group_11_ = vim.api.nvim_create_augroup("config.lsp", {clear = true})
  local function _12_()
    if (vim.w.lsp_floating_bufnr ~= nil) then
      vim.keymap.set("n", "<Esc>", "<Cmd>bdelete<CR>", {buffer = 0, nowait = true, silent = true, desc = "Close docs"})
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinEnter", {callback = _12_, group = group_11_})
  local function _14_(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, ev.buf)
    else
    end
    if client:supports_method("textDocument/documentHighlight", ev.buf) then
      references.attach(ev.buf)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("LspAttach", {callback = _14_, group = group_11_})
  local function _17_(ev)
    open_jdt_class(ev.buf, ev.match)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadCmd", {pattern = "jdt://*", callback = _17_, group = group_11_})
  return nil
end
return {servers = servers, setup = setup, hover = hover, dismiss_float = dismiss_float, go_format = go_format, venv_python = venv_python, use_project_venv = use_project_venv, open_jdt_class = open_jdt_class}
