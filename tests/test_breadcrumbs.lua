-- Generated from fnl/tests/test_breadcrumbs.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local T = test.new_set()
local eq = test.expect.equality
local bc = require("config.breadcrumbs")
local live, child = dofile("tests/helpers/editor.lua")
local build = test.new_set()
T.build = build
local function _1_()
  eq(bc.build({}), "")
  eq(bc.build({"alpha"}), "alpha")
  eq(bc.build({"config", "render"}), "config \226\128\186 render")
  return nil
end
build["joins scopes with the separator"] = _1_
local scope = test.new_set()
T.is_scope = scope
local function _2_()
  for _, kind in ipairs({"function_declaration", "method_declaration", "type_spec", "class_definition", "fn_form", "lambda_form", "macro_form"}) do
    eq(bc.is_scope(kind), true, kind)
  end
  for _, kind in ipairs({"list", "function_call", "call_expression", "identifier"}) do
    eq(bc.is_scope(kind), false, kind)
  end
  return nil
end
scope["accepts declarations, rejects calls"] = _2_
local standalone
local function _3_()
  return child.restart({"-u", "NONE", "-n"})
end
standalone = test.new_set({hooks = {pre_case = _3_, post_once = child.stop}})
T.standalone = standalone
local function _4_()
  local function _5_()
    local trail = dofile("lua/config/breadcrumbs.lua")
    local ts = vim.treesitter
    local original = ts.get_parser
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"local function greet() end"})
    vim.bo.filetype = "lua"
    local function _6_()
      return nil
    end
    ts.get_parser = _6_
    assert(((trail.trail() == "") and (#trail.scope_names() == 0)))
    local function _7_()
      local function _8_()
        return error("temporarily unavailable")
      end
      return {parse = _8_}
    end
    ts.get_parser = _7_
    assert(((trail.trail() == "") and (#trail.scope_names() == 0)))
    ts.get_parser = original
    return assert((trail.trail() == "greet"))
  end
  child.lua_func(_5_)
  return nil
end
standalone["a missing or failing parser leaves the statusline usable and can recover"] = _4_
local function _9_()
  local function _10_()
    local trail = dofile("lua/config/breadcrumbs.lua")
    local api = vim.api
    local parser = vim.treesitter.get_parser
    local line = "local function one() end local function two() end"
    api.nvim_buf_set_lines(0, 0, -1, false, {line})
    vim.bo.filetype = "lua"
    local count = 0
    local function _11_(...)
      count = (count + 1)
      return parser(...)
    end
    vim.treesitter.get_parser = _11_
    api.nvim_win_set_cursor(0, {1, (line:find("one", 1, true) - 1)})
    assert((trail.trail() == "one"))
    trail.scope_names()[1] = "changed by caller"
    local before = count
    assert(((before > 0) and (trail.trail() == "one") and (count == before)))
    local col = (line:find("two", 1, true) - 1)
    api.nvim_win_set_cursor(0, {1, col})
    assert((trail.trail() == "two"))
    api.nvim_buf_set_text(0, 0, col, 0, (col + 3), {"new"})
    api.nvim_win_set_cursor(0, {1, col})
    assert((trail.trail() == "new"))
    vim.bo.filetype = "no_such_parser"
    return assert((trail.trail() == ""))
  end
  child.lua_func(_10_)
  return nil
end
standalone["redraws reuse the same lookup until the cursor or text changes"] = _9_
local function _12_()
  local function _13_()
    local trail = dofile("lua/config/breadcrumbs.lua")
    for _, name in ipairs({"left", "right"}) do
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_set_current_buf(buf)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, {("local function " .. name .. "() end")})
      vim.bo.filetype = "lua"
      vim.api.nvim_win_set_cursor(0, {1, 0})
      assert((trail.trail() == name))
    end
    return nil
  end
  child.lua_func(_13_)
  return nil
end
standalone["buffers at the same cursor position have independent trails"] = _12_
T["in a live instance"] = live
local function scopes(line, col)
  child.api.nvim_win_set_cursor(0, {line, col})
  local function _14_()
    return require("config.breadcrumbs").scope_names()
  end
  return child.lua_func(_14_)
end
local function rendered()
  return child.api.nvim_eval_statusline(child.o.statusline, {maxwidth = 180}).str
end
local function need_parser(lang)
  local function available_3f(name)
    local ok, loaded = pcall(vim.treesitter.language.add, name)
    return (ok and (loaded == true))
  end
  if not child.lua_func(available_3f, lang) then
    return test.skip((lang .. " parser not installed"))
  else
    return nil
  end
end
local function _16_()
  local lines = {"(async-fn fetch [id]", "  (fn parse% [x]", "    (print x))", "  (parse% id))", "(defcommand Review \"Review\" [] (run))", "(fn setup [] (command! :Refresh \"Refresh\" (fn [] (run))))", "(lambda greet [x] (print x))", "(macro echo [x] x)", "(fn [x] (run x))"}
  child.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  child.bo.filetype = "fennel"
  local function at(line, word)
    return scopes(line, (string.find(lines[line], word, 1, true) - 1))
  end
  eq(at(3, "print"), {"fetch", "parse%"})
  local function _17_()
    return require("config.breadcrumbs").trail()
  end
  eq(child.lua_func(_17_), "fetch \226\128\186 parse%%")
  assert(string.find(rendered(), "\226\128\186 fetch \226\128\186 parse%", 1, true))
  local function _18_()
    require("config.breadcrumbs")["separator"] = " / "
    return nil
  end
  child.lua_func(_18_)
  local function _19_()
    return require("config.breadcrumbs").trail()
  end
  eq(child.lua_func(_19_), "fetch / parse%%")
  eq(at(4, "parse%"), {"fetch"})
  eq(at(5, "run"), {"Review"})
  eq(at(6, "run"), {"setup", "Refresh"})
  eq(at(7, "print"), {"greet"})
  eq(at(8, "echo"), {"echo"})
  eq(at(9, "run"), {})
  return nil
end
live["Fennel declarations nest without adding anonymous functions or calls"] = _16_
local function _20_()
  need_parser("go")
  child.api.nvim_buf_set_lines(0, 0, -1, false, {"package main", "", "func alpha(count int) {", "\tprintln(count)", "}"})
  child.bo.filetype = "go"
  eq(scopes(4, 2), {"alpha"})
  assert(string.find(rendered(), "\226\128\186 alpha", 1, true))
  return nil
end
live["names the enclosing go function"] = _20_
local function _21_()
  need_parser("lua")
  child.cmd("enew")
  child.api.nvim_buf_set_lines(0, 0, -1, false, {"local function greet(name)", "  print(name)", "end"})
  child.bo.filetype = "lua"
  eq(scopes(2, 4), {"greet"})
  return nil
end
live["excludes lua calls from the trail"] = _21_
local function _22_()
  child.cmd("enew")
  child.bo.filetype = "go"
  eq(child.wo.winbar, "")
  return nil
end
live["no winbar is set \226\128\148 the trail lives in the statusline"] = _22_
return T
