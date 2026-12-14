-- Generated from fnl/tests/test_lsp.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local T, child = dofile("tests/helpers/editor.lua")
local eq = test.expect.equality
local function _1_()
  local cmds
  local function _2_()
    return {gopls = vim.lsp.config.gopls.cmd[1], ts_ls = vim.lsp.config.ts_ls.cmd[1], pyright = vim.lsp.config.pyright.cmd[1], jdtls = vim.lsp.config.jdtls.cmd[1], lua_ls = vim.lsp.config.lua_ls.cmd[1], fennel_ls = vim.lsp.config.fennel_ls.cmd[1]}
  end
  cmds = child.lua_func(_2_)
  eq(cmds, {gopls = "gopls", ts_ls = "typescript-language-server", pyright = "pyright-langserver", jdtls = "jdtls", lua_ls = "lua-language-server", fennel_ls = "fennel-ls"})
  return nil
end
T["the six servers are configured as system binaries"] = _1_
local function _3_()
  for _, name in ipairs({"gopls", "ts_ls", "pyright", "jdtls", "lua_ls", "fennel_ls"}) do
    local function _4_(name0)
      return vim.lsp.is_enabled(name0)
    end
    eq(child.lua_func(_4_, name), true)
  end
  return nil
end
T["servers are enabled"] = _3_
local function _5_()
  local observed
  local function _6_()
    local lsp = require("config.lsp")
    local config = vim.lsp.config
    local enable = vim.lsp.enable
    local calls = {}
    local function _7_(name, server)
      assert((server == lsp.servers[name]))
      if (name == "pyright") then
        assert((server.on_init == lsp.use_project_venv))
      else
      end
      table.insert(calls, name)
      return nil
    end
    vim.lsp.config = _7_
    local function _9_(names)
      table.insert(calls, names)
      return nil
    end
    vim.lsp.enable = _9_
    lsp.setup()
    vim.lsp.config = config
    vim.lsp.enable = enable
    return calls
  end
  observed = child.lua_func(_6_)
  local names = {"fennel_ls", "gopls", "jdtls", "lua_ls", "pyright", "ts_ls"}
  eq(observed, vim.list_extend(vim.deepcopy(names), {names}))
  return nil
end
T["setup registers each complete server once in a stable order before enabling them"] = _5_
local function _10_()
  local function _11_()
    local lsp = require("config.lsp")
    local modules = {gopls = "go", pyright = "python", ts_ls = "typescript", jdtls = "java", lua_ls = "lua", fennel_ls = "fennel"}
    for name, language in pairs(modules) do
      local server = require(("config.languages." .. language)).server
      assert((server == lsp.servers[name]))
      assert(vim.deep_equal(server.cmd, vim.lsp.config[name].cmd))
      assert(vim.deep_equal(server.filetypes, vim.lsp.config[name].filetypes))
      assert(vim.deep_equal(server.root_markers, vim.lsp.config[name].root_markers))
    end
    local python = require("config.languages.python")
    assert(((lsp.venv_python == python.venv_python) and (lsp.use_project_venv == python.use_project_venv)))
    assert((lsp.open_jdt_class == require("config.languages.java").open_jdt_class))
    assert((lsp.go_format == require("config.languages.go").format))
    return nil
  end
  child.lua_func(_11_)
  local function _12_()
    return vim.lsp.config.ts_ls.filetypes
  end
  eq(child.lua_func(_12_), {"javascript", "javascriptreact", "typescript", "typescriptreact"})
  return nil
end
T["the core registers each language module and keeps the original helper entry points"] = _10_
local function _13_()
  local lua_settings
  local function _14_()
    return vim.lsp.config.lua_ls.settings.Lua
  end
  lua_settings = child.lua_func(_14_)
  eq(lua_settings.runtime.version, "LuaJIT")
  eq(lua_settings.workspace.checkThirdParty, false)
  eq(lua_settings.diagnostics.globals, {"MiniTest"})
  local has_vimruntime
  local function _15_()
    return vim.tbl_contains(vim.lsp.config.lua_ls.settings.Lua.workspace.library, vim.env.VIMRUNTIME)
  end
  has_vimruntime = child.lua_func(_15_)
  eq(has_vimruntime, true)
  return nil
end
T["lua_ls knows the neovim runtime"] = _13_
local function _16_()
  local servers
  local function _17_()
    local function _18_(server)
      return {filetypes = server.filetypes, root_markers = server.root_markers}
    end
    return vim.tbl_map(_18_, require("config.lsp").servers)
  end
  servers = child.lua_func(_17_)
  for name, cfg in pairs(servers) do
    eq(cfg.root_markers[#cfg.root_markers], ".git")
    eq((#cfg.filetypes > 0), true, name)
  end
  eq(vim.tbl_contains(servers.gopls.filetypes, "go"), true)
  eq(vim.tbl_contains(servers.ts_ls.filetypes, "typescriptreact"), true)
  eq(vim.tbl_contains(servers.pyright.filetypes, "python"), true)
  eq(vim.tbl_contains(servers.jdtls.filetypes, "java"), true)
  eq(vim.tbl_contains(servers.lua_ls.filetypes, "lua"), true)
  eq(servers.fennel_ls.filetypes, {"fennel"})
  eq(servers.fennel_ls.root_markers, {"flsproject.fnl", ".git"})
  return nil
end
T["every server roots on project markers plus .git"] = _16_
local function _19_()
  local result
  local function _20_()
    local lsp = require("config.lsp")
    local with_venv = vim.fn.tempname()
    vim.fn.mkdir((with_venv .. "/.venv/bin"), "p")
    local python = (with_venv .. "/.venv/bin/python")
    vim.fn.writefile({"#!/bin/sh"}, python)
    vim.fn.setfperm(python, "rwxr-xr-x")
    local not_executable = vim.fn.tempname()
    vim.fn.mkdir((not_executable .. "/.venv/bin"), "p")
    vim.fn.writefile({""}, (not_executable .. "/.venv/bin/python"))
    local without_venv = vim.fn.tempname()
    vim.fn.mkdir(without_venv, "p")
    return {found = (lsp.venv_python(with_venv) == python), not_executable = (lsp.venv_python(not_executable) == nil), missing = (lsp.venv_python(without_venv) == nil), no_root = (lsp.venv_python(nil) == nil)}
  end
  result = child.lua_func(_20_)
  eq(result, {found = true, not_executable = true, missing = true, no_root = true})
  return nil
end
T["venv_python finds an executable .venv interpreter under the root"] = _19_
local function _21_()
  local result
  local function _22_()
    local root = vim.fn.tempname()
    vim.fn.mkdir((root .. "/.venv/bin"), "p")
    local python = (root .. "/.venv/bin/python")
    vim.fn.writefile({"#!/bin/sh"}, python)
    vim.fn.setfperm(python, "rwxr-xr-x")
    local sent = {}
    local client
    local function _23_(_, method, params)
      table.insert(sent, {method, params})
      return nil
    end
    client = {root_dir = root, settings = {python = {analysis = {typeCheckingMode = "basic"}}}, notify = _23_}
    require("config.lsp").use_project_venv(client)
    return {settings = client.settings, sent = sent, expected = python}
  end
  result = child.lua_func(_22_)
  local expected_settings = {python = {analysis = {typeCheckingMode = "basic"}, pythonPath = result.expected}}
  eq(result.settings, expected_settings)
  eq(result.sent, {{"workspace/didChangeConfiguration", {settings = expected_settings}}})
  return nil
end
T["use_project_venv pushes the venv interpreter to the live client"] = _21_
local function _24_()
  local result
  local function _25_()
    local root = vim.fn.tempname()
    vim.fn.mkdir(root, "p")
    local sent = 0
    local client
    local function _26_()
      sent = (sent + 1)
      return nil
    end
    client = {root_dir = root, settings = {}, notify = _26_}
    require("config.lsp").use_project_venv(client)
    return {settings = client.settings, sent = sent}
  end
  result = child.lua_func(_25_)
  eq(result, {settings = {}, sent = 0})
  return nil
end
T["use_project_venv leaves a client without a venv untouched"] = _24_
local function _27_()
  local function _28_()
    return (vim.lsp.config.pyright.on_init == require("config.lsp").use_project_venv)
  end
  eq(child.lua_func(_28_), true)
  return nil
end
T["pyright points at the project venv on init"] = _27_
local function _29_()
  local markers
  local function _30_()
    return require("config.lsp").servers.jdtls.root_markers
  end
  markers = child.lua_func(_30_)
  for _, marker in ipairs({"build.gradle", "settings.gradle", "pom.xml"}) do
    eq(vim.tbl_contains(markers, marker), true, marker)
  end
  return nil
end
T["jdtls roots on the gradle and maven build files"] = _29_
local function _31_()
  local function _32_()
    return vim.lsp.config.jdtls.init_options.extendedClientCapabilities.classFileContentsSupport
  end
  eq(child.lua_func(_32_), true)
  return nil
end
T["jdtls advertises class-file contents support for library gotos"] = _31_
local function _33_()
  local function _34_()
    require("config.lsp").setup()
    return nil
  end
  child.lua_func(_34_)
  local patterns
  local function _35_()
    local function _36_(a)
      return a.pattern
    end
    return vim.tbl_map(_36_, vim.api.nvim_get_autocmds({group = "config.lsp.java", event = "BufReadCmd"}))
  end
  patterns = child.lua_func(_35_)
  eq(patterns, {"jdt://*"})
  return nil
end
T["jdt:// class files route through the jdtls reader"] = _33_
local function _37_()
  local result
  local function _38_()
    local buf = vim.api.nvim_create_buf(false, true)
    local uri = "jdt://contents/java.base/java.lang/String.class"
    vim.api.nvim_buf_set_name(buf, uri)
    local ok = pcall(require("config.lsp").open_jdt_class, buf, uri)
    return (ok and table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), ""))
  end
  result = child.lua_func(_38_)
  eq(result, "")
  return nil
end
T["the jdt:// reader is a no-op when jdtls is not running"] = _37_
local function _39_()
  local function _40_()
    local buf = vim.api.nvim_create_buf(false, true)
    local uri = "jdt://contents/java.base/java.lang/String.class"
    local client = {id = 42}
    local function _41_(_self, method, params, timeout, target)
      assert(((method == "java/classFileContents") and (params.uri == uri)))
      assert(((timeout == 5000) and (target == buf)))
      return {result = "class String {\n}"}
    end
    client.request_sync = _41_
    local function _42_(opts)
      if (opts.name == "jdtls") then
        return {client}
      else
        return {}
      end
    end
    rawset(vim.lsp, "get_clients", _42_)
    local attached = false
    local function _44_(target, id)
      attached = ((target == buf) and (id == client.id))
      return nil
    end
    vim.lsp.buf_attach_client = _44_
    local reader = vim.api.nvim_get_autocmds({group = "config.lsp.java", event = "BufReadCmd"})[1]
    reader.callback({buf = buf, match = uri})
    assert((attached and (vim.bo[buf].filetype == "java")))
    assert((not vim.bo[buf].modifiable and not vim.bo[buf].modified))
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), {"class String {", "}"}))
    return nil
  end
  child.lua_func(_40_)
  return nil
end
T["the Java reader requests class contents and reattaches to the read-only buffer"] = _39_
local function _45_()
  local result
  local function _46_()
    local lsp = require("config.lsp")
    local buf = vim.api.nvim_get_current_buf()
    local none = lsp.dismiss_float(buf)
    local fbuf = vim.api.nvim_create_buf(false, true)
    local win = vim.api.nvim_open_win(fbuf, false, {relative = "editor", width = 10, height = 1, row = 1, col = 1})
    vim.b[buf]["lsp_floating_preview"] = win
    local closed = lsp.dismiss_float(buf)
    return {none, closed, vim.api.nvim_win_is_valid(win)}
  end
  result = child.lua_func(_46_)
  eq(result, {false, true, false})
  return nil
end
T["dismiss_float closes the doc preview and reports whether one was open"] = _45_
local function _47_()
  local function _48_()
    return vim.fn.maparg("<Esc>", "n")
  end
  eq(child.lua_func(_48_), "")
  local function _49_()
    require("config.lsp").hover()
    return nil
  end
  child.lua_func(_49_)
  local function _50_()
    return vim.fn.maparg("<Esc>", "n", false, true).buffer
  end
  eq(child.lua_func(_50_), 1)
  local function _51_()
    return vim.fn.maparg("<Esc>", "n", false, true).desc
  end
  eq(child.lua_func(_51_), "Dismiss hover docs")
  local function _52_()
    local function _53_()
      local fbuf = vim.api.nvim_create_buf(false, true)
      _G._win = vim.api.nvim_open_win(fbuf, false, {relative = "editor", width = 10, height = 1, row = 1, col = 1})
      vim.b[vim.api.nvim_get_current_buf()]["lsp_floating_preview"] = _G._win
      return nil
    end
    _53_()
    return nil
  end
  child.lua_func(_52_)
  child.type_keys("<Esc>")
  local function _54_()
    return vim.api.nvim_win_is_valid(_G._win)
  end
  eq(child.lua_func(_54_), false)
  local function _55_()
    return vim.fn.maparg("<Esc>", "n")
  end
  eq(child.lua_func(_55_), "")
  return nil
end
T["space-k hover wires a single Esc to dismiss the float"] = _47_
local function _56_()
  local function _57_()
    require("config.lsp").hover()
    return nil
  end
  child.lua_func(_57_)
  local function _58_()
    return vim.fn.maparg("<Esc>", "n", false, true).buffer
  end
  eq(child.lua_func(_58_), 1)
  local function _59_()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"one", "two"})
    vim.cmd("doautocmd CursorMoved")
    return nil
  end
  child.lua_func(_59_)
  local function _60_()
    return vim.fn.maparg("<Esc>", "n")
  end
  eq(child.lua_func(_60_), "")
  return nil
end
T["the hover dismiss mapping tears down with the float on cursor move"] = _56_
local function _61_()
  local function _62_()
    local lsp = require("config.lsp")
    local function _63_()
      return nil
    end
    vim.lsp.buf.hover = _63_
    lsp.hover()
    lsp.hover()
    vim.fn.maparg("<Esc>", "n", false, true).callback()
    vim.keymap.set("n", "<Esc>", "<Nop>", {buffer = 0, desc = "New action"})
    vim.cmd("doautocmd CursorMoved")
    return nil
  end
  child.lua_func(_62_)
  local function _64_()
    return vim.fn.maparg("<Esc>", "n", false, true).desc
  end
  eq(child.lua_func(_64_), "New action")
  return nil
end
T["a dismissed hover leaves later buffer-local Esc mappings alone"] = _61_
local function _65_()
  local function _66_()
    local function _67_()
      return nil
    end
    vim.lsp.buf.hover = _67_
    require("config.lsp").hover()
    vim.keymap.set("n", "<Esc>", "<Nop>", {buffer = 0, desc = "Replacement"})
    vim.cmd("doautocmd CursorMoved")
    return nil
  end
  child.lua_func(_66_)
  local function _68_()
    return vim.fn.maparg("<Esc>", "n", false, true).desc
  end
  eq(child.lua_func(_68_), "Replacement")
  return nil
end
T["a replacement mapping survives movement while a hover is pending"] = _65_
local function _69_()
  local result
  local function _70_()
    local src = vim.api.nvim_get_current_buf()
    local fbuf = vim.api.nvim_create_buf(false, true)
    local win = vim.api.nvim_open_win(fbuf, false, {relative = "editor", width = 10, height = 1, row = 1, col = 1})
    vim.w[win]["lsp_floating_bufnr"] = src
    local function _71_()
      vim.api.nvim_set_current_win(win)
      return nil
    end
    vim.lsp.buf.hover = _71_
    require("config.lsp").hover()
    local map = vim.fn.maparg("<Esc>", "n", false, true)
    assert((map.desc == "Close docs"))
    return map.buffer
  end
  result = child.lua_func(_70_)
  eq(result, 1)
  child.type_keys("<Esc>")
  local function _72_()
    return #vim.api.nvim_list_wins()
  end
  eq(child.lua_func(_72_), 1)
  return nil
end
T["a focused doc float closes on Esc as well as q"] = _69_
local function _73_()
  local count
  local function _74_()
    return #vim.api.nvim_get_autocmds({group = "config.lsp", event = "LspAttach"})
  end
  count = child.lua_func(_74_)
  eq(count, 1)
  return nil
end
T["completion hooks into LspAttach"] = _73_
local function _75_()
  local function _76_()
    local api = vim.api
    local attach = assert(api.nvim_get_autocmds({group = "config.lsp", event = "LspAttach"})[1].callback)
    local first = api.nvim_get_current_buf()
    local second = api.nvim_create_buf(false, true)
    local function _77_()
      local function _78_(_, method)
        return (method == "textDocument/documentHighlight")
      end
      return {supports_method = _78_}
    end
    vim.lsp.get_client_by_id = _77_
    for _, buf in ipairs({first, second, first}) do
      attach({buf = buf, data = {client_id = 1}})
    end
    for _, buf in ipairs({first, second}) do
      local group = ("config.lsp.highlight." .. buf)
      local hooks = api.nvim_get_autocmds({group = group})
      assert((#hooks == 5))
      for _0, hook in ipairs(hooks) do
        assert((hook.buf == buf))
      end
    end
    assert((#api.nvim_get_autocmds({group = "config.lsp"}) == 2))
    assert((#api.nvim_get_autocmds({group = "config.lsp.java"}) == 1))
    return nil
  end
  child.lua_func(_76_)
  return nil
end
T["reattaching replaces only the current buffer highlight group"] = _75_
local function _79_()
  local function _80_()
    local api = vim.api
    local attach = assert(api.nvim_get_autocmds({group = "config.lsp", event = "LspAttach"})[1].callback)
    local first = api.nvim_get_current_buf()
    local second = api.nvim_create_buf(false, true)
    local refs = require("config.document_highlight")
    local cleared = {}
    local requested = 0
    local function _81_(buf)
      table.insert(cleared, buf)
      return nil
    end
    vim.lsp.util.buf_clear_references = _81_
    local function _82_()
      requested = (requested + 1)
      return nil
    end
    vim.lsp.buf.document_highlight = _82_
    local function _83_(id)
      local function _84_(_, method)
        return ((id ~= 3) and (method == "textDocument/documentHighlight"))
      end
      return {supports_method = _84_}
    end
    vim.lsp.get_client_by_id = _83_
    attach({buf = first, data = {client_id = 3}})
    assert((vim.fn.exists(":DocumentHighlightToggle") == 0))
    attach({buf = first, data = {client_id = 1}})
    attach({buf = second, data = {client_id = 1}})
    assert((refs.enabled(first) and refs.enabled(second)))
    assert((vim.fn.exists(":DocumentHighlightToggle") == 2))
    assert(not api.nvim_get_commands({}).DocumentHighlightToggle)
    vim.cmd.DocumentHighlightToggle()
    attach({buf = first, data = {client_id = 2}})
    assert((not refs.enabled(first) and refs.enabled(second)))
    assert(vim.deep_equal(cleared, {first}))
    assert((vim.fn.exists(("#config.lsp.highlight." .. first)) == 0))
    assert((#api.nvim_get_autocmds({group = ("config.lsp.highlight." .. second)}) == 5))
    vim.cmd.DocumentHighlightToggle()
    api.nvim_exec_autocmds("CursorHold", {group = ("config.lsp.highlight." .. first), buf = first})
    assert((requested == 1))
    api.nvim_buf_delete(second, {force = true})
    assert((vim.fn.exists(("#config.lsp.highlight." .. second)) == 0))
    assert(refs.enabled(first))
    return nil
  end
  child.lua_func(_80_)
  return nil
end
T["document highlights toggle per buffer and stay off when another client attaches"] = _79_
local function _85_()
  local function _86_()
    local api = vim.api
    local buf = api.nvim_get_current_buf()
    local refs = require("config.document_highlight")
    local clients = {{id = 1}, {id = 2}}
    local get_clients = vim.lsp.get_clients
    local function _87_(opts)
      assert(((opts.bufnr == buf) and (opts.method == "textDocument/documentHighlight")))
      return clients
    end
    rawset(vim.lsp, "get_clients", _87_)
    local function detach(id)
      api.nvim_exec_autocmds("LspDetach", {group = ("config.lsp.providers." .. buf), buf = buf, data = {client_id = id}})
      return nil
    end
    refs.attach(buf)
    detach(1)
    assert(refs.enabled(buf))
    clients = {{id = 2}}
    detach(2)
    assert((not refs.enabled(buf) and (vim.fn.exists(":DocumentHighlightToggle") == 0)))
    refs.attach(buf)
    assert(refs.enabled(buf))
    vim.cmd.DocumentHighlightToggle()
    detach(2)
    refs.attach(buf)
    assert((not refs.enabled(buf) and (vim.fn.exists(":DocumentHighlightToggle") == 2)))
    rawset(vim.lsp, "get_clients", get_clients)
    return nil
  end
  child.lua_func(_86_)
  return nil
end
T["document highlights follow the last provider and remember a manual opt-out"] = _85_
local function _88_()
  local function _89_()
    local api = vim.api
    assert((#api.nvim_get_autocmds({group = "config.lsp", event = "BufWritePre"}) == 0))
    vim.bo.filetype = "go"
    local buf = api.nvim_get_current_buf()
    local group = ("config.go.format." .. buf)
    local hooks = api.nvim_get_autocmds({group = group, event = "BufWritePre"})
    assert(((#hooks == 1) and (hooks[1].buf == buf)))
    vim.bo.filetype = "text"
    assert((vim.fn.exists(("#" .. group)) == 0))
    return nil
  end
  child.lua_func(_89_)
  return nil
end
T["go buffers format on save, others do not"] = _88_
local function _90_()
  if (child.fn.executable("lua-language-server") ~= 1) then
    test.skip("lua-language-server not on PATH")
  else
  end
  local function _92_()
    vim.cmd.edit("init.lua")
    return nil
  end
  child.lua_func(_92_)
  local attached
  local function _93_()
    local function _94_()
      return (#vim.lsp.get_clients({bufnr = 0, name = "lua_ls"}) > 0)
    end
    return vim.wait(15000, _94_, 100)
  end
  attached = child.lua_func(_93_)
  eq(attached, true)
  return nil
end
T["lua_ls actually attaches to a lua buffer"] = _90_
local function _95_()
  if (child.fn.executable("fennel-ls") ~= 1) then
    test.skip("fennel-ls not on PATH")
  else
  end
  child.cmd("edit fnl/config/keymap_specs.fnl")
  local attached
  local function _97_()
    local function _98_()
      local client = vim.lsp.get_clients({bufnr = 0, name = "fennel_ls"})[1]
      return (client and client:supports_method("textDocument/completion"))
    end
    return vim.wait(10000, _98_, 100)
  end
  attached = child.lua_func(_97_)
  eq(attached, true)
  return nil
end
T["fennel-ls attaches to the keymap source and offers completion"] = _95_
local function _99_()
  if (child.fn.executable("fennel-ls") ~= 1) then
    test.skip("fennel-ls not on PATH")
  else
  end
  child.cmd("edit fnl/config/review/github.fnl")
  local function _101_()
    local client = nil
    local function _102_()
      client = vim.lsp.get_clients({bufnr = 0, name = "fennel_ls"})[1]
      return (client and client:supports_method("textDocument/hover"))
    end
    assert(vim.wait(10000, _102_))
    assert((vim.fn.search("github[.]\\zsgraphql", "w") > 0))
    assert(client)
    local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
    local reply = assert(client:request_sync("textDocument/hover", params, 5000, 0))
    return (string.find(vim.inspect(reply.result), "Send a GraphQL query", 1, true) ~= nil)
  end
  eq(child.lua_func(_101_), true)
  return nil
end
T["fennel-ls shows a shared module docstring at the calling site"] = _99_
local function _103_()
  if (child.fn.executable("gopls") ~= 1) then
    test.skip("gopls not on PATH")
  else
  end
  local function _105_()
    local function _106_()
      local root = vim.fn.tempname()
      vim.fn.mkdir(root, "p")
      vim.fn.writefile({"module example.com/demo", "", "go 1.22"}, (root .. "/go.mod"))
      vim.fn.writefile({"package main", "", "func main(){fmt.Println(42)}"}, (root .. "/main.go"))
      vim.cmd.edit((root .. "/main.go"))
      return nil
    end
    _106_()
    return nil
  end
  child.lua_func(_105_)
  local attached
  local function _107_()
    local function _108_()
      return (#vim.lsp.get_clients({bufnr = 0, name = "gopls"}) > 0)
    end
    return vim.wait(15000, _108_, 100)
  end
  attached = child.lua_func(_107_)
  eq(attached, true)
  local highlight_hooks
  local function _109_()
    return #vim.api.nvim_get_autocmds({event = "CursorHold", buf = 0})
  end
  highlight_hooks = child.lua_func(_109_)
  eq((highlight_hooks > 0), true)
  child.cmd("silent write")
  local function _110_()
    return vim.fn.readfile(vim.api.nvim_buf_get_name(0))
  end
  eq(child.lua_func(_110_), {"package main", "", "import \"fmt\"", "", "func main() { fmt.Println(42) }"})
  return nil
end
T["gopls actually attaches to a go buffer"] = _103_
local function _111_()
  if (child.fn.executable("pyright-langserver") ~= 1) then
    test.skip("pyright-langserver not on PATH")
  else
  end
  local python
  local function _113_()
    local root = vim.fn.resolve(vim.fn.tempname())
    vim.fn.mkdir((root .. "/.venv/bin"), "p")
    local python0 = (root .. "/.venv/bin/python")
    vim.fn.writefile({"#!/bin/sh"}, python0)
    vim.fn.setfperm(python0, "rwxr-xr-x")
    vim.fn.writefile({"[project]", "name = \"demo\""}, (root .. "/pyproject.toml"))
    vim.fn.writefile({"x = 1"}, (root .. "/main.py"))
    vim.cmd.edit((root .. "/main.py"))
    return python0
  end
  python = child.lua_func(_113_)
  local configured
  local function _114_()
    local function _115_()
      local client = vim.lsp.get_clients({bufnr = 0, name = "pyright"})[1]
      return ((client ~= nil) and client.initialized and (vim.tbl_get(client.settings, "python", "pythonPath") ~= nil))
    end
    return vim.wait(15000, _115_, 100)
  end
  configured = child.lua_func(_114_)
  eq(configured, true)
  local function _116_()
    return vim.tbl_get(vim.lsp.get_clients({bufnr = 0, name = "pyright"}), 1, "settings", "python", "pythonPath")
  end
  eq(child.lua_func(_116_), python)
  return nil
end
T["pyright attaches with the project venv as its interpreter"] = _111_
local function _117_()
  if (child.fn.executable("jdtls") ~= 1) then
    test.skip("jdtls not on PATH")
  else
  end
  local function _119_()
    local function _120_()
      local root = vim.fn.tempname()
      vim.fn.mkdir(root, "p")
      vim.fn.writefile({"<project>", "  <modelVersion>4.0.0</modelVersion>", "  <groupId>com.example</groupId>", "  <artifactId>demo</artifactId>", "  <version>1.0</version>"}, (root .. "/pom.xml"))
      vim.fn.mkdir((root .. "/src"), "p")
      vim.fn.writefile({"public class Demo {", "  public static void main(String[] a) {}", "}"}, (root .. "/src/Demo.java"))
      vim.cmd.edit((root .. "/src/Demo.java"))
      return nil
    end
    _120_()
    return nil
  end
  child.lua_func(_119_)
  local attached
  local function _121_()
    local function _122_()
      return (#vim.lsp.get_clients({bufnr = 0, name = "jdtls"}) > 0)
    end
    return vim.wait(30000, _122_, 100)
  end
  attached = child.lua_func(_121_)
  eq(attached, true)
  return nil
end
T["jdtls actually attaches to a java buffer"] = _117_
return T
