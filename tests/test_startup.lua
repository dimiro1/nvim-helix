-- Generated from fnl/tests/test_startup.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local eq = test.expect.equality
local T = test.new_set({hooks = {post_case = child.stop}})
local function trace_startup()
  local loaded = {}
  local configured = {}
  local leaders = {}
  local function feature(name)
    if (name == "config.options") then
      leaders = {vim.g.mapleader, vim.g.maplocalleader}
      return {}
    else
      assert((#leaders == 2), ("options must run before " .. name))
      assert((#loaded == #configured), ("loaded " .. name .. " before previous setup"))
      table.insert(loaded, name)
      local function _1_()
        return table.insert(configured, name)
      end
      return {setup = _1_}
    end
  end
  local function _3_(name)
    if name:match("^config%.") then
      return feature
    else
      return nil
    end
  end
  table.insert(rawget(package, "loaders"), 1, _3_)
  dofile("init.lua")
  return {leaders = leaders, loaded = loaded, configured = configured}
end
local function _5_()
  child.start({"-u", "NONE"})
  local result = child.lua_func(trace_startup)
  eq(result.leaders, {" ", " "})
  eq(result.loaded[1], "config.plugins")
  return eq(result.configured, result.loaded)
end
T["leaders and options precede plugins, then features load and set up one at a time"] = _5_
local function _6_()
  local cwd = (vim.fn.tempname() .. " other directory")
  vim.fn.mkdir(cwd, "p")
  local init = vim.fn.fnamemodify("init.lua", ":p")
  child.start({"--cmd", ("cd " .. vim.fn.fnameescape(cwd)), "-u", init})
  local function _7_()
    return vim.uv.cwd()
  end
  eq(child.lua_func(_7_), vim.uv.fs_realpath(cwd))
  eq(child.g.colors_name, "redshift-midnight")
  eq(child.fn.exists(":TermBackgroundToggle"), 2)
  local function _8_()
    return vim.treesitter.language.add("go")
  end
  eq(child.lua_func(_8_), true)
  child.cmd("setfiletype go")
  eq(child.fn.exists(":GoAlternate"), 2)
  local function _9_()
    return vim.fn.maparg(" t", "n", false, true).buffer
  end
  return eq(child.lua_func(_9_), 1)
end
T["an absolute -u finds the checkout, plugins, parsers and after files from another directory"] = _6_
return T
