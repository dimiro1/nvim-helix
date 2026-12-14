-- Generated from fnl/tests/test_go.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local eq = test.expect.equality
local function restart()
  child.restart({"-u", "init.lua"})
  local function _1_()
    return vim.lsp.enable("gopls", false)
  end
  return child.lua_func(_1_)
end
local T = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
local function _2_()
  local alternate = require("config.go").alternate_path
  eq(alternate("/a_test/one.go"), "/a_test/one_test.go")
  eq(alternate("/a_test/one_test.go"), "/a_test/one.go")
  eq(alternate("one_test_linux.go"), "one_test_linux_test.go")
  eq(alternate("one.go.bak"), nil)
  eq(alternate(""), nil)
  return nil
end
T["source and test names differ only by a final _test suffix"] = _2_
local function _3_()
  local dir = (child.fn.tempname() .. " go #1")
  child.fn.mkdir(dir, "p")
  for _, name in ipairs({"main.go", "main_test.go"}) do
    child.fn.writefile({"package main"}, vim.fs.joinpath(dir, name))
  end
  child.cmd(("edit " .. child.fn.fnameescape((dir .. "/main.go"))))
  child.api.nvim_buf_set_lines(0, -1, -1, false, {"// unsaved"})
  local function _4_()
    local mapping = vim.fn.maparg("<LocalLeader>t", "n", false, true)
    return assert(((mapping.buffer == 1) and mapping.desc))
  end
  child.lua_func(_4_)
  child.type_keys(" ", "t")
  eq(child.fn.expand("%:t"), "main_test.go")
  child.cmd("GoAlternate")
  eq(child.fn.expand("%:t"), "main.go")
  eq(child.api.nvim_buf_get_lines(0, 1, 2, false), {"// unsaved"})
  eq(child.bo.modified, true)
  return nil
end
T["Space t and GoAlternate switch between existing files without losing edits"] = _3_
local function _5_()
  local function _6_()
    local warnings = {}
    local function _7_(msg, level)
      assert((level == vim.log.levels.WARN))
      return table.insert(warnings, msg)
    end
    vim.notify = _7_
    local buf = vim.api.nvim_get_current_buf()
    vim.bo.filetype = "go"
    vim.cmd.GoAlternate()
    assert(((vim.api.nvim_get_current_buf() == buf) and (#warnings == 1)))
    local name = vim.fn.tempname()
    vim.api.nvim_buf_set_name(buf, (name .. ".go"))
    vim.cmd.GoAlternate()
    assert(((vim.api.nvim_get_current_buf() == buf) and (#warnings == 2)))
    assert(string.find(warnings[2], "_test.go", 1, true))
    return assert((vim.fn.bufnr((name .. "_test.go")) == -1))
  end
  child.lua_func(_6_)
  return nil
end
T["a missing counterpart or unnamed buffer never opens an empty file"] = _5_
local function _8_()
  local group = ("config.go.format." .. child.api.nvim_get_current_buf())
  eq(#child.api.nvim_get_runtime_file("ftplugin/go.lua", true), 1)
  child.bo.filetype = "go"
  child.bo.filetype = "go"
  eq(child.bo.expandtab, false)
  eq(child.bo.tabstop, 4)
  eq(child.fn.shiftwidth(), 4)
  eq(#child.api.nvim_get_autocmds({group = group, event = "BufWritePre"}), 1)
  eq(child.bo.commentstring, "// %s")
  child.cmd("GoFormatOnSaveToggle")
  child.bo.filetype = "go"
  eq(child.fn.exists(("#" .. group)), 0)
  child.bo.filetype = "text"
  eq((child.bo.commentstring ~= "// %s"), true)
  eq(child.fn.exists(":GoAlternate"), 0)
  eq(child.fn.exists(":GoFormatOnSaveToggle"), 0)
  eq(child.fn.maparg("<LocalLeader>t", "n"), "")
  local function _9_()
    return not vim.api.nvim_get_commands({}).GoAlternate
  end
  eq(child.lua_func(_9_), true)
  return nil
end
T["filetype changes undo the Go features alongside native settings"] = _8_
local function _10_()
  child.bo.filetype = "go"
  child.cmd("nnoremap <buffer> <LocalLeader>t <Cmd>echo 2<CR>")
  child.cmd("command! -buffer GoAlternate let b:replaced = v:true")
  child.bo.filetype = "text"
  eq(child.fn.maparg("<LocalLeader>t", "n"), "<Cmd>echo 2<CR>")
  child.cmd("GoAlternate")
  eq(child.b.replaced, true)
  eq(child.fn.exists(":GoFormatOnSaveToggle"), 0)
  return nil
end
T["changing filetype leaves replacement Go mappings and commands alone"] = _10_
local function _11_()
  child.bo.filetype = "go"
  child.cmd("nunmap <buffer> <LocalLeader>t")
  child.cmd("delcommand -buffer GoFormatOnSaveToggle")
  child.v.errmsg = ""
  child.bo.filetype = "text"
  eq(child.v.errmsg, "")
  eq(child.fn.exists(":GoAlternate"), 0)
  eq(child.fn.maparg("<LocalLeader>t", "n"), "")
  return nil
end
T["a missing local mapping or command does not interrupt filetype cleanup"] = _11_
local function _12_()
  local file = (child.fn.tempname() .. ".go")
  child.fn.writefile({"package main"}, file)
  child.cmd(("edit " .. child.fn.fnameescape(file)))
  local buf = child.api.nvim_get_current_buf()
  local group = ("config.go.format." .. buf)
  child.cmd("GoFormatOnSaveToggle")
  child.cmd("enew")
  child.cmd(("bunload " .. buf))
  eq(child.api.nvim_buf_is_loaded(buf), false)
  eq(child.fn.exists(("#" .. group)), 0)
  child.cmd(("buffer " .. buf))
  eq(child.fn.exists(":GoAlternate"), 2)
  eq(child.fn.exists(("#" .. group)), 0)
  child.cmd("GoFormatOnSaveToggle")
  eq(#child.api.nvim_get_autocmds({group = group, event = "BufWritePre"}), 1)
  return nil
end
T["unloading and reopening a Go buffer preserves its opt-out and restores one save hook on request"] = _12_
local function save_order()
  local api = vim.api
  local first = api.nvim_get_current_buf()
  vim.bo.filetype = "go"
  local other = api.nvim_create_buf(true, false)
  api.nvim_set_current_buf(other)
  vim.bo.filetype = "go"
  local calls = {}
  local function request(_, method, params, timeout, buf)
    assert(((buf == other) and (method == "textDocument/codeAction") and (timeout == 2000)))
    assert(vim.deep_equal(params.context, {only = {"source.organizeImports"}, diagnostics = {}}))
    table.insert(calls, "imports")
    return {result = {{edit = {changes = {}}}}}
  end
  local client = {offset_encoding = "utf-8", request_sync = request}
  local function _13_()
    return {}
  end
  vim.lsp.util.make_range_params = _13_
  local function _14_(edit, encoding)
    assert((edit.changes and (encoding == "utf-8")))
    return table.insert(calls, "edit")
  end
  vim.lsp.util.apply_workspace_edit = _14_
  local original = vim.lsp.get_clients
  local function _15_(opts)
    assert(((opts.bufnr == other) and ((opts.name == "gopls") or (opts.method == "textDocument/formatting"))))
    return {client}
  end
  vim.lsp.get_clients = _15_
  local function _16_(opts)
    assert(((opts.bufnr == other) and (opts.timeout_ms == 2000)))
    return table.insert(calls, "format")
  end
  vim.lsp.buf.format = _16_
  local function save()
    return api.nvim_exec_autocmds("BufWritePre", {buf = other})
  end
  save()
  vim.cmd.GoFormatOnSaveToggle()
  save()
  assert(vim.deep_equal(calls, {"imports", "edit", "format"}))
  assert((vim.fn.exists(("#config.go.format." .. first)) == 1))
  vim.cmd.GoFormatOnSaveToggle()
  save()
  vim.lsp.get_clients = original
  api.nvim_buf_delete(first, {force = true})
  assert((vim.fn.exists(("#config.go.format." .. first)) == 0))
  assert((vim.fn.exists(("#config.go.format." .. other)) == 1))
  assert((vim.fn.exists(":GoAlternate") == 2))
  return calls
end
local function _17_()
  eq(child.lua_func(save_order), {"imports", "edit", "format", "imports", "edit", "format"})
  return nil
end
T["save runs imports before formatting and the toggle affects only its own buffer"] = _17_
local function _18_()
  child.restart({"-u", "NONE", "-n"})
  local function _19_()
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.opt.runtimepath:append(vim.fs.joinpath(vim.fn.getcwd(), "after"))
    vim.cmd("filetype plugin on")
    vim.bo.filetype = "go"
    assert((2 == vim.fn.exists(":GoAlternate")))
    vim.api.nvim_exec_autocmds("BufWritePre", {buffer = 0})
    vim.cmd.GoFormatOnSaveToggle()
    vim.bo.filetype = "gomod"
    assert((0 == vim.fn.exists(":GoFormatOnSaveToggle")))
    assert((0 == vim.fn.exists(":GoAlternate")))
    return assert(not (package.loaded["config.lsp"] or package.loaded["config.languages.go"]))
  end
  child.lua_func(_19_)
  return nil
end
T["the Go ftplugin works without the LSP configuration"] = _18_
return T
