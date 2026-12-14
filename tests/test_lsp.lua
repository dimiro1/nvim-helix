-- Verify server settings, attachment and buffer-local language features.
local T, child = dofile('tests/helpers/editor.lua')

local eq = MiniTest.expect.equality

T['the six servers are configured as system binaries'] = function()
  local cmds = child.lua_get([[(function()
    return {
      gopls = vim.lsp.config['gopls'].cmd[1],
      ts_ls = vim.lsp.config['ts_ls'].cmd[1],
      pyright = vim.lsp.config['pyright'].cmd[1],
      jdtls = vim.lsp.config['jdtls'].cmd[1],
      lua_ls = vim.lsp.config['lua_ls'].cmd[1],
      fennel_ls = vim.lsp.config['fennel_ls'].cmd[1],
    }
  end)()]])
  eq(cmds, {
    gopls = 'gopls',
    ts_ls = 'typescript-language-server',
    pyright = 'pyright-langserver',
    jdtls = 'jdtls',
    lua_ls = 'lua-language-server',
    fennel_ls = 'fennel-ls',
  })
end

T['servers are enabled'] = function()
  for _, name in ipairs({ 'gopls', 'ts_ls', 'pyright', 'jdtls', 'lua_ls', 'fennel_ls' }) do
    eq(child.lua_get(([[vim.lsp.is_enabled('%s')]]):format(name)), true)
  end
end

T['setup registers each complete server once in a stable order before enabling them'] = function()
  local observed = child.lua([[
    local lsp = require('config.lsp')
    local config, enable = vim.lsp.config, vim.lsp.enable
    local calls = {}
    vim.lsp.config = function(name, server)
      assert(server == lsp.servers[name])
      if name == 'pyright' then assert(server.on_init == lsp.use_project_venv) end
      table.insert(calls, name)
    end
    vim.lsp.enable = function(names) table.insert(calls, names) end
    lsp.setup()
    vim.lsp.config, vim.lsp.enable = config, enable
    return calls
  ]])
  local names = { 'fennel_ls', 'gopls', 'jdtls', 'lua_ls', 'pyright', 'ts_ls' }
  eq(observed, vim.list_extend(vim.deepcopy(names), { names }))
end

T['the core registers each language module and keeps the original helper entry points'] = function()
  child.lua([[
    local lsp = require('config.lsp')
    local modules = {
      gopls = 'go', pyright = 'python', ts_ls = 'typescript',
      jdtls = 'java', lua_ls = 'lua', fennel_ls = 'fennel',
    }
    for name, language in pairs(modules) do
      local server = require('config.languages.' .. language).server
      assert(server == lsp.servers[name])
      assert(vim.deep_equal(server.cmd, vim.lsp.config[name].cmd))
      assert(vim.deep_equal(server.filetypes, vim.lsp.config[name].filetypes))
      assert(vim.deep_equal(server.root_markers, vim.lsp.config[name].root_markers))
    end
    local python = require('config.languages.python')
    assert(lsp.venv_python == python.venv_python and lsp.use_project_venv == python.use_project_venv)
    assert(lsp.open_jdt_class == require('config.languages.java').open_jdt_class)
    assert(lsp.go_format == require('config.languages.go').format)
  ]])
  eq(child.lua_get([[vim.lsp.config.ts_ls.filetypes]]),
    { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' })
end

T['lua_ls knows the neovim runtime'] = function()
  local lua_settings = child.lua_get([[vim.lsp.config['lua_ls'].settings.Lua]])
  eq(lua_settings.runtime.version, 'LuaJIT')
  eq(lua_settings.workspace.checkThirdParty, false)
  eq(lua_settings.diagnostics.globals, { 'MiniTest' })
  local has_vimruntime = child.lua_get(
    [[vim.tbl_contains(vim.lsp.config['lua_ls'].settings.Lua.workspace.library, vim.env.VIMRUNTIME)]]
  )
  eq(has_vimruntime, true)
end

T['every server roots on project markers plus .git'] = function()
  -- Only send data across RPC. Native callbacks stay in the child.
  local servers = child.lua_get([[vim.tbl_map(function(server)
    return { filetypes = server.filetypes, root_markers = server.root_markers }
  end, require('config.lsp').servers)]])
  for name, cfg in pairs(servers) do
    eq(cfg.root_markers[#cfg.root_markers], '.git')
    eq(#cfg.filetypes > 0, true, name)
  end
  eq(vim.tbl_contains(servers.gopls.filetypes, 'go'), true)
  eq(vim.tbl_contains(servers.ts_ls.filetypes, 'typescriptreact'), true)
  eq(vim.tbl_contains(servers.pyright.filetypes, 'python'), true)
  eq(vim.tbl_contains(servers.jdtls.filetypes, 'java'), true)
  eq(vim.tbl_contains(servers.lua_ls.filetypes, 'lua'), true)
  eq(servers.fennel_ls.filetypes, { 'fennel' })
  eq(servers.fennel_ls.root_markers, { 'flsproject.fnl', '.git' })
end

T['venv_python finds an executable .venv interpreter under the root'] = function()
  local result = child.lua_get([[(function()
    local lsp = require('config.lsp')
    local with_venv = vim.fn.tempname()
    vim.fn.mkdir(with_venv .. '/.venv/bin', 'p')
    local python = with_venv .. '/.venv/bin/python'
    vim.fn.writefile({ '#!/bin/sh' }, python)
    vim.fn.setfperm(python, 'rwxr-xr-x')
    local not_executable = vim.fn.tempname()
    vim.fn.mkdir(not_executable .. '/.venv/bin', 'p')
    vim.fn.writefile({ '' }, not_executable .. '/.venv/bin/python')
    local without_venv = vim.fn.tempname()
    vim.fn.mkdir(without_venv, 'p')
    return {
      found = lsp.venv_python(with_venv) == python,
      not_executable = lsp.venv_python(not_executable) == nil,
      missing = lsp.venv_python(without_venv) == nil,
      no_root = lsp.venv_python(nil) == nil,
    }
  end)()]])
  eq(result, { found = true, not_executable = true, missing = true, no_root = true })
end

T['use_project_venv pushes the venv interpreter to the live client'] = function()
  local result = child.lua_get([[(function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/.venv/bin', 'p')
    local python = root .. '/.venv/bin/python'
    vim.fn.writefile({ '#!/bin/sh' }, python)
    vim.fn.setfperm(python, 'rwxr-xr-x')
    local sent = {}
    local client = {
      root_dir = root,
      settings = { python = { analysis = { typeCheckingMode = 'basic' } } },
      notify = function(_, method, params) table.insert(sent, { method, params }) end,
    }
    require('config.lsp').use_project_venv(client)
    return {
      settings = client.settings,
      sent = sent,
      expected = python,
    }
  end)()]])
  local expected_settings = {
    python = { analysis = { typeCheckingMode = 'basic' }, pythonPath = result.expected },
  }
  eq(result.settings, expected_settings)
  eq(result.sent, { { 'workspace/didChangeConfiguration', { settings = expected_settings } } })
end

T['use_project_venv leaves a client without a venv untouched'] = function()
  local result = child.lua_get([[(function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, 'p')
    local sent = 0
    local client = {
      root_dir = root,
      settings = {},
      notify = function() sent = sent + 1 end,
    }
    require('config.lsp').use_project_venv(client)
    return { settings = client.settings, sent = sent }
  end)()]])
  eq(result, { settings = {}, sent = 0 })
end

T['pyright points at the project venv on init'] = function()
  eq(
    child.lua_get([[vim.lsp.config['pyright'].on_init == require('config.lsp').use_project_venv]]),
    true
  )
end

T['jdtls roots on the gradle and maven build files'] = function()
  local markers = child.lua_get([[require('config.lsp').servers.jdtls.root_markers]])
  for _, marker in ipairs({ 'build.gradle', 'settings.gradle', 'pom.xml' }) do
    eq(vim.tbl_contains(markers, marker), true, marker)
  end
end

T['jdtls advertises class-file contents support for library gotos'] = function()
  eq(
    child.lua_get(
      [[vim.lsp.config['jdtls'].init_options.extendedClientCapabilities.classFileContentsSupport]]
    ),
    true
  )
end

T['jdt:// class files route through the jdtls reader'] = function()
  -- gotos into the JDK / Maven deps open jdt:// URIs; a BufReadCmd is the
  -- only way Neovim can fill a buffer for a scheme it cannot read from disk
  child.lua([[require('config.lsp').setup()]])
  local patterns = child.lua_get([[vim.tbl_map(
    function(a) return a.pattern end,
    vim.api.nvim_get_autocmds({ group = 'config.lsp.java', event = 'BufReadCmd' })
  )]])
  eq(patterns, { 'jdt://*' })
end

T['the jdt:// reader is a no-op when jdtls is not running'] = function()
  -- the reader must never error on a stray jdt:// buffer with no server;
  -- it returns having left the buffer empty rather than throwing
  local result = child.lua_get([[(function()
    local buf = vim.api.nvim_create_buf(false, true)
    local uri = 'jdt://contents/java.base/java.lang/String.class'
    vim.api.nvim_buf_set_name(buf, uri)
    local ok = pcall(require('config.lsp').open_jdt_class, buf, uri)
    return ok and table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '')
  end)()]])
  eq(result, '')
end

T['the Java reader requests class contents and reattaches to the read-only buffer'] = function()
  child.lua([[
    local buf = vim.api.nvim_create_buf(false, true)
    local uri = 'jdt://contents/java.base/java.lang/String.class'
    local client = { id = 42 }
    function client:request_sync(method, params, timeout, target)
      assert(method == 'java/classFileContents' and params.uri == uri)
      assert(timeout == 5000 and target == buf)
      return { result = 'class String {\n}' }
    end
    vim.lsp.get_clients = function(opts)
      if opts.name == 'jdtls' then return { client } end
      return {}
    end
    local attached = false
    vim.lsp.buf_attach_client = function(target, id)
      attached = target == buf and id == client.id
    end
    local reader = vim.api.nvim_get_autocmds({ group = 'config.lsp.java', event = 'BufReadCmd' })[1]
    reader.callback({ buf = buf, match = uri })
    assert(attached and vim.bo[buf].filetype == 'java')
    assert(not vim.bo[buf].modifiable and not vim.bo[buf].modified)
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { 'class String {', '}' }))
  ]])
end

T['dismiss_float closes the doc preview and reports whether one was open'] = function()
  local result = child.lua_get([[(function()
    local lsp = require('config.lsp')
    local buf = vim.api.nvim_get_current_buf()
    local none = lsp.dismiss_float(buf)
    -- record an open float the way open_floating_preview does, then dismiss it
    local fbuf = vim.api.nvim_create_buf(false, true)
    local win = vim.api.nvim_open_win(fbuf, false, {
      relative = 'editor', width = 10, height = 1, row = 1, col = 1,
    })
    vim.b[buf].lsp_floating_preview = win
    local closed = lsp.dismiss_float(buf)
    return { none, closed, vim.api.nvim_win_is_valid(win) }
  end)()]])
  eq(result, { false, true, false })
end

T['space-k hover wires a single Esc to dismiss the float'] = function()
  -- normal-mode <Esc> is otherwise unmapped: only <Esc><Esc> is bound
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n')]]), '')
  child.lua([[require('config.lsp').hover()]])
  -- hover installs a buffer-local <Esc> dismiss mapping (read scalar fields
  -- only; the dict form carries the callback, which is not RPC-serializable)
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n', false, true).buffer]]), 1)
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n', false, true).desc]]), 'Dismiss hover docs')
  -- pressing it closes an open preview float and removes itself
  child.lua([[(function()
    local fbuf = vim.api.nvim_create_buf(false, true)
    _G._win = vim.api.nvim_open_win(fbuf, false, {
      relative = 'editor', width = 10, height = 1, row = 1, col = 1,
    })
    vim.b[vim.api.nvim_get_current_buf()].lsp_floating_preview = _G._win
  end)()]])
  child.type_keys('<Esc>')
  eq(child.lua_get([[vim.api.nvim_win_is_valid(_G._win)]]), false)
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n')]]), '')
end

T['the hover dismiss mapping tears down with the float on cursor move'] = function()
  child.lua([[require('config.lsp').hover()]])
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n', false, true).buffer]]), 1)
  -- moving the cursor closes the float natively; the dismiss map goes with it
  -- so <Esc><Esc> search-clear is not left shadowed
  child.lua([[
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'one', 'two' })
    vim.cmd('doautocmd CursorMoved')
  ]])
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n')]]), '')
end

T['a dismissed hover leaves later buffer-local Esc mappings alone'] = function()
  child.lua([[
    local lsp = require('config.lsp')
    vim.lsp.buf.hover = function() end
    lsp.hover()
    lsp.hover()
    vim.fn.maparg('<Esc>', 'n', false, true).callback()
    vim.keymap.set('n', '<Esc>', '<Nop>', { buffer = 0, desc = 'New action' })
    vim.cmd('doautocmd CursorMoved')
  ]])
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n', false, true).desc]]), 'New action')
end

T['a replacement mapping survives movement while a hover is pending'] = function()
  child.lua([[
    vim.lsp.buf.hover = function() end
    require('config.lsp').hover()
    vim.keymap.set('n', '<Esc>', '<Nop>', { buffer = 0, desc = 'Replacement' })
    vim.cmd('doautocmd CursorMoved')
  ]])
  eq(child.lua_get([[vim.fn.maparg('<Esc>', 'n', false, true).desc]]), 'Replacement')
end

T['a focused doc float closes on Esc as well as q'] = function()
  -- focusing a preview float (a second <Leader>k) fires WinEnter on a window
  -- tagged with lsp_floating_bufnr; that arms a buffer-local Esc-to-close
  local result = child.lua_get([[(function()
    local src = vim.api.nvim_get_current_buf()
    local fbuf = vim.api.nvim_create_buf(false, true)
    local win = vim.api.nvim_open_win(fbuf, false, {
      relative = 'editor', width = 10, height = 1, row = 1, col = 1,
    })
    vim.w[win].lsp_floating_bufnr = src
    vim.lsp.buf.hover = function() vim.api.nvim_set_current_win(win) end
    require('config.lsp').hover()
    local map = vim.fn.maparg('<Esc>', 'n', false, true)
    assert(map.desc == 'Close docs')
    return map.buffer
  end)()]])
  eq(result, 1)
  child.type_keys('<Esc>')
  eq(child.lua_get([[#vim.api.nvim_list_wins()]]), 1)
end

T['completion hooks into LspAttach'] = function()
  local count = child.lua_get(
    [[#vim.api.nvim_get_autocmds({ group = 'config.lsp', event = 'LspAttach' })]]
  )
  eq(count, 1)
end

T['reattaching replaces only the current buffer highlight group'] = function()
  child.lua([[
    local api = vim.api
    local attach = api.nvim_get_autocmds({ group = 'config.lsp', event = 'LspAttach' })[1].callback
    local first, second = api.nvim_get_current_buf(), api.nvim_create_buf(false, true)
    vim.lsp.get_client_by_id = function()
      return { supports_method = function(_, method) return method == 'textDocument/documentHighlight' end }
    end
    for _, buf in ipairs({ first, second, first }) do
      attach({ buf = buf, data = { client_id = 1 } })
    end
    for _, buf in ipairs({ first, second }) do
      local group = 'config.lsp.highlight.' .. buf
      local hooks = api.nvim_get_autocmds({ group = group })
      assert(#hooks == 5)
      for _, hook in ipairs(hooks) do
        assert(hook.buf == buf)
      end
    end
    assert(#api.nvim_get_autocmds({ group = 'config.lsp' }) == 2)
    assert(#api.nvim_get_autocmds({ group = 'config.lsp.java' }) == 1)
  ]])
end

T['document highlights toggle per buffer and stay off when another client attaches'] = function()
  child.lua([[
    local api = vim.api
    local attach = api.nvim_get_autocmds({ group = 'config.lsp', event = 'LspAttach' })[1].callback
    local first, second = api.nvim_get_current_buf(), api.nvim_create_buf(false, true)
    local refs = require('config.document_highlight')
    local cleared, requested = {}, 0
    vim.lsp.util.buf_clear_references = function(buf) table.insert(cleared, buf) end
    vim.lsp.buf.document_highlight = function() requested = requested + 1 end
    vim.lsp.get_client_by_id = function(id)
      return { supports_method = function(_, method)
        return id ~= 3 and method == 'textDocument/documentHighlight'
      end }
    end
    attach({ buf = first, data = { client_id = 3 } })
    assert(vim.fn.exists(':DocumentHighlightToggle') == 0)
    attach({ buf = first, data = { client_id = 1 } })
    attach({ buf = second, data = { client_id = 1 } })
    assert(refs.enabled(first) and refs.enabled(second))
    assert(vim.fn.exists(':DocumentHighlightToggle') == 2)
    assert(not api.nvim_get_commands({}).DocumentHighlightToggle)
    vim.cmd.DocumentHighlightToggle()
    attach({ buf = first, data = { client_id = 2 } })
    assert(not refs.enabled(first) and refs.enabled(second))
    assert(vim.deep_equal(cleared, { first }))
    assert(vim.fn.exists('#config.lsp.highlight.' .. first) == 0)
    assert(#api.nvim_get_autocmds({ group = 'config.lsp.highlight.' .. second }) == 5)
    vim.cmd.DocumentHighlightToggle()
    api.nvim_exec_autocmds('CursorHold', { group = 'config.lsp.highlight.' .. first, buf = first })
    assert(requested == 1)
    api.nvim_buf_delete(second, { force = true })
    assert(vim.fn.exists('#config.lsp.highlight.' .. second) == 0)
    assert(refs.enabled(first))
  ]])
end

T['document highlights follow the last provider and remember a manual opt-out'] = function()
  child.lua([[
    local api = vim.api
    local buf = api.nvim_get_current_buf()
    local refs = require('config.document_highlight')
    local clients = { { id = 1 }, { id = 2 } }
    local get_clients = vim.lsp.get_clients
    vim.lsp.get_clients = function(opts)
      assert(opts.bufnr == buf and opts.method == 'textDocument/documentHighlight')
      return clients
    end
    local function detach(id)
      api.nvim_exec_autocmds('LspDetach', {
        group = 'config.lsp.providers.' .. buf, buf = buf, data = { client_id = id },
      })
    end
    refs.attach(buf)
    detach(1)
    assert(refs.enabled(buf))
    clients = { { id = 2 } }
    detach(2)
    assert(not refs.enabled(buf) and vim.fn.exists(':DocumentHighlightToggle') == 0)
    refs.attach(buf)
    assert(refs.enabled(buf))
    vim.cmd.DocumentHighlightToggle()
    detach(2)
    refs.attach(buf)
    assert(not refs.enabled(buf) and vim.fn.exists(':DocumentHighlightToggle') == 2)
    vim.lsp.get_clients = get_clients
  ]])
end

T['go buffers format on save, others do not'] = function()
  child.lua([[
    local api = vim.api
    assert(#api.nvim_get_autocmds({ group = 'config.lsp', event = 'BufWritePre' }) == 0)
    vim.bo.filetype = 'go'
    local buf = api.nvim_get_current_buf()
    local group = 'config.go.format.' .. buf
    local hooks = api.nvim_get_autocmds({ group = group, event = 'BufWritePre' })
    assert(#hooks == 1 and hooks[1].buf == buf)
    vim.bo.filetype = 'text'
    assert(vim.fn.exists('#' .. group) == 0)
  ]])
end

T['lua_ls actually attaches to a lua buffer'] = function()
  if child.lua_get([[vim.fn.executable('lua-language-server')]]) ~= 1 then
    MiniTest.skip('lua-language-server not on PATH')
  end
  child.lua([[vim.cmd.edit('init.lua')]])
  local attached = child.lua_get([[vim.wait(15000, function()
    return #vim.lsp.get_clients({ bufnr = 0, name = 'lua_ls' }) > 0
  end, 100)]])
  eq(attached, true)
end

T['fennel-ls attaches to the keymap source and offers completion'] = function()
  if child.lua_get([[vim.fn.executable('fennel-ls')]]) ~= 1 then
    MiniTest.skip('fennel-ls not on PATH')
  end
  child.cmd('edit fnl/config/keymap_specs.fnl')
  local attached = child.lua_get([[vim.wait(10000, function()
    local client = vim.lsp.get_clients({ bufnr = 0, name = 'fennel_ls' })[1]
    return client and client:supports_method('textDocument/completion')
  end, 100)]])
  eq(attached, true)
end

T['fennel-ls shows a shared module docstring at the calling site'] = function()
  if child.lua_get([[vim.fn.executable('fennel-ls')]]) ~= 1 then
    MiniTest.skip('fennel-ls not on PATH')
  end
  child.cmd('edit fnl/config/review/github.fnl')
  eq(child.lua([[
    local client
    assert(vim.wait(10000, function()
      client = vim.lsp.get_clients({ bufnr = 0, name = 'fennel_ls' })[1]
      return client and client:supports_method('textDocument/hover')
    end))
    assert(vim.fn.search('github[.]\\zsgraphql', 'w') > 0)
    local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
    local reply = assert(client:request_sync('textDocument/hover', params, 5000, 0))
    return vim.inspect(reply.result):find('Send a GraphQL query', 1, true) ~= nil
  ]]), true)
end

T['gopls actually attaches to a go buffer'] = function()
  if child.lua_get([[vim.fn.executable('gopls')]]) ~= 1 then
    MiniTest.skip('gopls not on PATH')
  end
  child.lua([[(function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, 'p')
    vim.fn.writefile({ 'module example.com/demo', '', 'go 1.22' }, root .. '/go.mod')
    vim.fn.writefile(
      { 'package main', '', 'func main(){fmt.Println(42)}' },
      root .. '/main.go'
    )
    vim.cmd.edit(root .. '/main.go')
  end)()]])
  local attached = child.lua_get([[vim.wait(15000, function()
    return #vim.lsp.get_clients({ bufnr = 0, name = 'gopls' }) > 0
  end, 100)]])
  eq(attached, true)
  -- attach wires document highlight on cursor hold
  local highlight_hooks = child.lua_get(
    [[#vim.api.nvim_get_autocmds({ event = 'CursorHold', buf = 0 })]]
  )
  eq(highlight_hooks > 0, true)
  child.cmd('silent write')
  eq(child.lua_get([[vim.fn.readfile(vim.api.nvim_buf_get_name(0))]]), {
    'package main', '', 'import "fmt"', '', 'func main() { fmt.Println(42) }',
  })
end

T['pyright attaches with the project venv as its interpreter'] = function()
  if child.lua_get([[vim.fn.executable('pyright-langserver')]]) ~= 1 then
    MiniTest.skip('pyright-langserver not on PATH')
  end
  local python = child.lua_get([[(function()
    local root = vim.fn.resolve(vim.fn.tempname())
    vim.fn.mkdir(root .. '/.venv/bin', 'p')
    local python = root .. '/.venv/bin/python'
    vim.fn.writefile({ '#!/bin/sh' }, python)
    vim.fn.setfperm(python, 'rwxr-xr-x')
    vim.fn.writefile({ '[project]', 'name = "demo"' }, root .. '/pyproject.toml')
    vim.fn.writefile({ 'x = 1' }, root .. '/main.py')
    vim.cmd.edit(root .. '/main.py')
    return python
  end)()]])
  local configured = child.lua_get([[vim.wait(15000, function()
    local client = vim.lsp.get_clients({ bufnr = 0, name = 'pyright' })[1]
    return client ~= nil and client.initialized
      and vim.tbl_get(client.settings, 'python', 'pythonPath') ~= nil
  end, 100)]])
  eq(configured, true)
  eq(
    child.lua_get(
      [[vim.lsp.get_clients({ bufnr = 0, name = 'pyright' })[1].settings.python.pythonPath]]
    ),
    python
  )
end

T['jdtls actually attaches to a java buffer'] = function()
  if child.lua_get([[vim.fn.executable('jdtls')]]) ~= 1 then
    MiniTest.skip('jdtls not on PATH')
  end
  child.lua([[(function()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, 'p')
    vim.fn.writefile({
      '<project>',
      '  <modelVersion>4.0.0</modelVersion>',
      '  <groupId>com.example</groupId>',
      '  <artifactId>demo</artifactId>',
      '  <version>1.0</version>',
    }, root .. '/pom.xml')
    vim.fn.mkdir(root .. '/src', 'p')
    vim.fn.writefile(
      { 'public class Demo {', '  public static void main(String[] a) {}', '}' },
      root .. '/src/Demo.java'
    )
    vim.cmd.edit(root .. '/src/Demo.java')
  end)()]])
  local attached = child.lua_get([[vim.wait(30000, function()
    return #vim.lsp.get_clients({ bufnr = 0, name = 'jdtls' }) > 0
  end, 100)]])
  eq(attached, true)
end

return T
