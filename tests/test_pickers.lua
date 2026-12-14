-- Generated from fnl/tests/test_pickers.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local eventually = _local_1_.eventually
local function expect_picker(header, result)
  local function visible(mode, item)
    if ((vim.bo.filetype == "fzf") and (vim.fn.mode() == "t")) then
      local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
      local tbl_26_ = {}
      local i_27_ = 0
      for _, label in ipairs({mode, item}) do
        local val_28_
        if screen:find(label, 1, true) then
          val_28_ = label
        else
          val_28_ = nil
        end
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      return tbl_26_
    else
      return nil
    end
  end
  local function _5_()
    return child.lua_func(visible, header, result)
  end
  return eventually(_5_, {header, result})
end
local function _6_()
  child.o.columns = 140
  child.o.lines = 35
  local root = (child.fn.tempname() .. "/test project")
  child.fn.mkdir((root .. "/.git"), "p")
  child.fn.mkdir((root .. "/lib"), "p")
  child.fn.writefile({"Start here"}, (root .. "/TODO.md"))
  child.fn.writefile({"first line", "function example()"}, (root .. "/lib/example.txt"))
  child.cmd(("edit " .. child.fn.fnameescape((root .. "/TODO.md"))))
  child.type_keys("<Space>/")
  expect_picker("Fuzzy Search", "0/0")
  vim.wait(300)
  child.type_keys("func")
  expect_picker("Fuzzy Search", "example.txt")
  child.type_keys("<C-g>")
  expect_picker("Regex Search", "example.txt")
  child.type_keys("<C-g>")
  expect_picker("Fuzzy Search", "example.txt")
  child.type_keys("<CR>")
  local function _7_()
    return {child.fn.expand("%:t"), child.fn.line(".")}
  end
  eventually(_7_, {"example.txt", 2})
  return nil
end
T["Space / accepts input after an empty search and Ctrl-g switches modes"] = _6_
local function preview_paths(dir, file)
  local preview, close = require("config.pickers").path_preview()
  local buf = preview(file).buf
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local filetype = vim.bo[buf].filetype
  assert((buf == preview(dir).buf))
  local entries = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  assert(("" == vim.bo[buf].filetype))
  assert((nil == preview((dir .. "/missing")).buf))
  close()
  return {lines = lines, filetype = filetype, entries = entries, closed = not vim.api.nvim_buf_is_valid(buf)}
end
local function _8_()
  local dir = child.fn.tempname()
  local file = (dir .. "/entry.lua")
  child.fn.mkdir(dir, "p")
  child.fn.writefile({"return true"}, file)
  eq(child.lua_func(preview_paths, dir, file), {lines = {"return true"}, filetype = "lua", entries = {"entry.lua"}, closed = true})
  return nil
end
T["path_preview reuses its scratch buffer and disposes of it on close"] = _8_
local function _9_()
  local function _10_()
    local file = vim.fn.tempname()
    local preview, close = require("config.pickers").path_preview()
    vim.fn.writefile({"a\nb"}, file, "b")
    assert((nil == preview(file).buf))
    vim.fn.writefile({"plain text"}, file)
    local first = preview(file).buf
    vim.api.nvim_buf_delete(first, {force = true})
    local second = preview(file).buf
    assert(((first ~= second) and vim.api.nvim_buf_is_loaded(second)))
    close()
    close()
    return assert(not vim.api.nvim_buf_is_valid(second))
  end
  child.lua_func(_10_)
  return nil
end
T["path_preview skips binary files and recovers after the scratch buffer is wiped"] = _9_
local function picker_roots()
  local pickers = require("config.pickers")
  local project = require("config.project")
  local fzf = require("fzf-lua")
  local root = "/first"
  local function _11_()
    return root
  end
  project.root = _11_
  local function record(opts)
    return {opts.cwd, (opts.hidden or false)}
  end
  fzf.files = record
  fzf.live_grep = record
  fzf.git_status = record
  local function open(name)
    return pickers[name]()
  end
  local first = open("files")
  root = "/second"
  return {first, open("files"), open("global_search"), open("changed_files"), open("files_cwd")}
end
local function _12_()
  local function _13_()
    return vim.uv.cwd()
  end
  eq(child.lua_func(picker_roots), {{"/first", true}, {"/second", true}, {"/second", false}, {"/second", false}, {child.lua_func(_13_), true}})
  return nil
end
T["project pickers resolve roots on each call and files_cwd follows the editor"] = _12_
local providers = {files = "files", files_cwd = "files", buffers = "buffers", jumps = "jumps", changed_files = "git_status", global_search = "live_grep", document_symbols = "lsp_document_symbols", workspace_symbols = "lsp_live_workspace_symbols", diagnostics_buffer = "diagnostics_document", diagnostics_workspace = "diagnostics_workspace", definitions = "lsp_definitions", type_definitions = "lsp_typedefs", implementations = "lsp_implementations", references = "lsp_references"}
local function missing(module, names)
  local exports = require(module)
  local absent
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, name in ipairs(names) do
      local val_28_
      if ("function" ~= type(exports[name])) then
        val_28_ = name
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    absent = tbl_26_
  end
  table.sort(absent)
  return absent
end
local function _16_()
  local names = vim.list_extend(vim.tbl_keys(providers), {"command_palette", "resume"})
  eq(child.lua_func(missing, "config.pickers", names), {})
  return nil
end
T["the core picker set is wired"] = _16_
local function _17_()
  local names = {"directories", "explorer_buffer_dir", "zoxide", "worktrees"}
  eq(child.lua_func(missing, "config.pickers", names), {})
  return nil
end
T["the module-backed pickers are re-exported through the registry"] = _17_
local function _18_()
  local prompts
  local function _19_()
    return require("config.pickers").PROMPTS
  end
  prompts = child.lua_func(_19_)
  local names = vim.list_extend(vim.tbl_keys(providers), {"command_palette", "zoxide", "worktrees"})
  for _, name in ipairs(names) do
    eq(type(prompts[name]), "string", name)
  end
  for name, prompt in pairs(prompts) do
    eq((nil ~= prompt:match("^%u.*> $")), true, name)
  end
  return nil
end
T["PROMPTS labels every name-driven picker with a uniform Name> standard"] = _18_
local function picker_calls(expected)
  local pickers = require("config.pickers")
  local fzf = require("fzf-lua")
  for _, method in pairs(expected) do
    local function _20_(opts)
      return {method, opts.prompt}
    end
    fzf[method] = _20_
  end
  local tbl_21_ = {}
  for name in pairs(expected) do
    local k_22_, v_23_ = name, pickers[name]()
    if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
      tbl_21_[k_22_] = v_23_
    else
    end
  end
  return tbl_21_
end
local function _22_()
  local prompts
  local function _23_()
    return require("config.pickers").PROMPTS
  end
  prompts = child.lua_func(_23_)
  local calls = child.lua_func(picker_calls, providers)
  for name, method in pairs(providers) do
    eq(calls[name], {method, prompts[name]}, name)
  end
  return nil
end
T["each core picker emits its standard prompt"] = _22_
local function _24_()
  local names = vim.list_extend(vim.tbl_values(providers), {"resume"})
  eq(child.lua_func(missing, "fzf-lua", names), {})
  return nil
end
T["fzf-lua provides every picker the wiring calls"] = _24_
return T
