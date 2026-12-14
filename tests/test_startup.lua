-- Generated from fnl/tests/test_startup.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local eq = test.expect.equality
local T = test.new_set({hooks = {post_case = child.stop}})
local function trace_startup()
  local loaded = {}
  local configured = {}
  local themes = {}
  local visits = {}
  local leaders = {}
  local function feature(name)
    if (name == "config.options") then
      leaders = {vim.g.mapleader, vim.g.maplocalleader}
      return {}
    else
      assert((#leaders == 2), ("options must run before " .. name))
      assert((#loaded == #configured), ("loaded " .. name .. " before previous setup"))
      table.insert(loaded, name)
      local function _1_(opts)
        table.insert(configured, name)
        local _3_
        do
          local t_2_ = opts
          if (nil ~= t_2_) then
            t_2_ = t_2_.on_first_visit
          else
          end
          _3_ = t_2_
        end
        if _3_ then
          visits[name] = opts.on_first_visit
          return nil
        else
          return nil
        end
      end
      return {setup = _1_}
    end
  end
  local function _7_(name)
    if (name:match("^config%.") and not name:match("^config%.themes%.")) then
      return feature
    else
      return nil
    end
  end
  table.insert(rawget(package, "loaders"), 1, _7_)
  local function _9_(ev)
    return table.insert(themes, {ev.match, configured[#configured]})
  end
  vim.api.nvim_create_autocmd("ColorScheme", {callback = _9_})
  dofile("init.lua")
  assert(not package.loaded["config.pickers"], "Startup loaded the picker registry")
  local calls = {}
  local function _10_()
    return table.insert(calls, "files")
  end
  local function _11_()
    return table.insert(calls, "changed_files")
  end
  package.loaded["config.pickers"] = {files = _10_, changed_files = _11_}
  visits["config.worktrees"]()
  visits["config.review"]()
  return {leaders = leaders, loaded = loaded, configured = configured, themes = themes, calls = calls}
end
local function _12_()
  child.start({"-u", "NONE"})
  local result = child.lua_func(trace_startup)
  eq(result.leaders, {" ", " "})
  eq(result.loaded[1], "config.plugins")
  eq(result.configured, result.loaded)
  eq(result.themes, {{"redshift-midnight", "config.plugins"}})
  eq(result.calls, {"files", "changed_files"})
  return nil
end
T["leaders and options precede plugins, then features load and set up one at a time"] = _12_
local function _13_()
  local cwd = (vim.fn.tempname() .. " other directory")
  vim.fn.mkdir(cwd, "p")
  local init = vim.fn.fnamemodify("init.lua", ":p")
  child.start({"--cmd", ("cd " .. vim.fn.fnameescape(cwd)), "-u", init})
  local function _14_()
    return vim.uv.cwd()
  end
  eq(child.lua_func(_14_), vim.uv.fs_realpath(cwd))
  eq(child.g.colors_name, "redshift-midnight")
  for _, name in ipairs({"config.go", "config.pickers", "config.worktree_picker", "config.picker_ui", "config.project"}) do
    local function _15_(module)
      return not package.loaded[module]
    end
    eq(child.lua_func(_15_, name), true, name)
  end
  eq(child.fn.exists(":TermBackgroundToggle"), 2)
  local function _16_()
    return vim.treesitter.language.add("go")
  end
  eq(child.lua_func(_16_), true)
  child.cmd("setfiletype go")
  local function _17_()
    return (nil ~= package.loaded["config.go"])
  end
  eq(child.lua_func(_17_), true)
  eq(child.fn.exists(":GoAlternate"), 2)
  local function _18_()
    return vim.fn.maparg(" t", "n", false, true).buffer
  end
  eq(child.lua_func(_18_), 1)
  return nil
end
T["an absolute -u finds the checkout, plugins, parsers and after files from another directory"] = _13_
return T
