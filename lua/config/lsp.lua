-- Hand-rolled server configs: servers are system binaries on PATH;
-- no lspconfig, no Mason.
local M = {}

M.servers = {
  gopls = {
    cmd = { 'gopls' },
    filetypes = { 'go', 'gomod', 'gowork', 'gotmpl' },
    root_markers = { 'go.work', 'go.mod', '.git' },
  },
  ts_ls = {
    cmd = { 'typescript-language-server', '--stdio' },
    filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
    root_markers = { 'tsconfig.json', 'jsconfig.json', 'package.json', '.git' },
  },
  pyright = {
    cmd = { 'pyright-langserver', '--stdio' },
    filetypes = { 'python' },
    root_markers = { 'pyproject.toml', 'pyrightconfig.json', 'setup.py', 'requirements.txt', '.git' },
  },
  -- the jdtls launcher is a real PATH binary that derives a per-project
  -- workspace data dir from the cwd, so it slots in like the stdio servers
  -- with no extra wiring (no -data, no bootstrap classpath to assemble).
  jdtls = {
    cmd = { 'jdtls' },
    filetypes = { 'java' },
    root_markers = {
      'settings.gradle', 'settings.gradle.kts',
      'build.gradle', 'build.gradle.kts',
      'pom.xml', 'mvnw', 'gradlew', '.git',
    },
    init_options = {
      -- without this, gotos into the JDK and Maven/Gradle dependencies
      -- resolve to nothing: the server only emits jdt:// class-file URIs
      -- for symbols inside jars when the client advertises support for them.
      extendedClientCapabilities = { classFileContentsSupport = true },
    },
  },
  fennel_ls = {
    cmd = { 'fennel-ls' },
    filetypes = { 'fennel' },
    root_markers = { 'flsproject.fnl', '.git' },
  },
  -- tuned for editing this config: LuaJIT, the `vim` global and runtime
  -- type stubs. A project's own .luarc.json takes precedence, so non-nvim
  -- lua projects self-correct.
  lua_ls = {
    cmd = { 'lua-language-server' },
    filetypes = { 'lua' },
    root_markers = { '.luarc.json', '.luarc.jsonc', '.git' },
    settings = {
      Lua = {
        runtime = { version = 'LuaJIT' },
        workspace = {
          checkThirdParty = false,
          library = { vim.env.VIMRUNTIME, '${3rd}/luv/library' },
        },
        -- mini.test injects MiniTest into the test runtime
        diagnostics = { globals = { 'MiniTest' } },
      },
    },
  },
}

-- pyright resolves imports against the first `python` on PATH, which is
-- not the project's interpreter unless the shell had the venv activated.
function M.venv_python(root)
  if not root then
    return nil
  end
  local python = vim.fs.joinpath(root, '.venv', 'bin', 'python')
  return vim.fn.executable(python) == 1 and python or nil
end

function M.use_project_venv(client)
  local python = M.venv_python(client.root_dir)
  if not python then
    return
  end
  client.settings = vim.tbl_deep_extend('force', client.settings, {
    python = { pythonPath = python },
  })
  client:notify('workspace/didChangeConfiguration', { settings = client.settings })
end

-- Keep the existing Lua entry point for callers outside the Go ftplugin.
function M.go_format(bufnr)
  require('config.languages.go').format(bufnr or vim.api.nvim_get_current_buf())
end

-- jdtls hands back jdt:// URIs for class files that live inside jars (the
-- JDK stdlib, Maven/Gradle dependencies). Neovim has no reader for that
-- scheme, so a goto into library code lands on an empty buffer. Ask the
-- server for the source/decompiled text through its java/classFileContents
-- extension and fill the buffer read-only, then attach jdtls so gotos from
-- within the opened class keep working.
function M.open_jdt_class(bufnr, uri)
  local client = vim.lsp.get_clients({ name = 'jdtls' })[1]
  if not client then
    return
  end
  -- java/classFileContents is a jdtls server extension, outside the standard
  -- method enum the bundled type stubs know about
  ---@type any
  local method = 'java/classFileContents'
  local response = client:request_sync(method, { uri = uri }, 5000, bufnr)
  local content = response and response.result or ''
  vim.bo[bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.split(content, '\n', { plain = true }))
  vim.bo[bufnr].filetype = 'java'
  vim.bo[bufnr].modifiable = false
  vim.bo[bufnr].modified = false
  vim.lsp.buf_attach_client(bufnr, client.id)
end

-- Close the floating doc preview shown for `bufnr`, if one is open. The
-- window id is the one open_floating_preview records on the source buffer.
-- Returns true when a window was closed.
function M.dismiss_float(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local win = vim.b[bufnr].lsp_floating_preview
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
    return true
  end
  return false
end

-- Show docs and let a single <Esc> dismiss the float without first focusing
-- it (the float otherwise only closes on `q` once focused, or when the cursor
-- moves). The mapping is buffer-local and fires instantly — nowait keeps it
-- from stalling on the <Esc><Esc> search-clear chord — then tears itself down
-- on the first press or when the float goes away, so plain <Esc> is otherwise
-- untouched.
function M.hover()
  vim.lsp.buf.hover()
  local bufnr = vim.api.nvim_get_current_buf()
  local function clear()
    pcall(vim.keymap.del, 'n', '<Esc>', { buffer = bufnr })
  end
  vim.keymap.set('n', '<Esc>', function()
    clear()
    if not M.dismiss_float(bufnr) then
      vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'n', false)
    end
  end, { buffer = bufnr, nowait = true, desc = 'Dismiss hover docs' })
  vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI', 'BufLeave' }, {
    buf = bufnr,
    once = true,
    callback = clear,
  })
end

function M.setup()
  for name, cfg in pairs(M.servers) do
    vim.lsp.config(name, cfg)
  end
  -- client.settings is copied from the config before before_init runs, so
  -- the venv path has to be pushed to the live client once it is up
  vim.lsp.config('pyright', { on_init = M.use_project_venv })
  vim.lsp.enable(vim.tbl_keys(M.servers))

  require('config.autocmds').lsp(M)
end

return M
