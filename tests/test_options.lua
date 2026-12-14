-- Generated from fnl/tests/test_options.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local eq = require("mini.test").expect.equality
local function options(description, expected)
  local function _1_()
    for name, value in pairs(expected) do
      eq(child.o[name], value, name)
    end
    return nil
  end
  T[description] = _1_
  return nil
end
local function _2_()
  eq(child.g.mapleader, " ")
  return nil
end
T["leader is space"] = _2_
local function _3_()
  for _, side in ipairs({"top", "bottom", "left", "right"}) do
    eq(child.g[("neovide_padding_" .. side)], 15, side)
  end
  return nil
end
T["neovide pads the grid on every side"] = _3_
local function _4_()
  eq(child.g.neovide_input_macos_option_key_is_meta, "both")
  return nil
end
T["both macOS Option keys send Meta in Neovide"] = _4_
options("line numbers are relative with absolute cursor line", {number = true, relativenumber = true})
options("soft wrap is on", {wrap = true, linebreak = true, breakindent = true})
options("floats get single borders", {winborder = "single"})
options("tabs are four columns wide", {tabstop = 4, shiftwidth = 4, expandtab = false})
options("sessions restore the layout without terminal jobs", {sessionoptions = "blank,buffers,curdir,folds,help,tabpages,winsize"})
options("native as-you-type completion is on", {autocomplete = true, complete = "o^10,.^5,w^5,b^5"})
local function _5_()
  local flags = vim.split(child.o.completeopt, ",")
  for _, flag in ipairs({"menuone", "noselect", "fuzzy", "popup"}) do
    eq(vim.tbl_contains(flags, flag), true, flag)
  end
  return nil
end
T["completion uses a fuzzy menu without preselection"] = _5_
local function prompts()
  local function _6_()
    local hooks = vim.api.nvim_get_autocmds({group = "config.cmdlinecomplete", event = "CmdlineChanged"})
    local tbl_26_ = {}
    local i_27_ = 0
    for _, hook in ipairs(hooks) do
      local val_28_ = hook.pattern
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
  return child.lua_func(_6_)
end
local function _8_()
  eq(child.o.wildmode, "noselect:lastused,full")
  eq(child.o.wildcharm, 26)
  eq(vim.tbl_contains(vim.split(child.o.wildoptions, ","), "fuzzy"), true)
  eq((#prompts() > 0), true)
  return nil
end
T["cmdline completes as you type (cmdline autocompletion)"] = _8_
local function _9_()
  child.type_keys(":", "ech")
  eq(child.fn.wildmenumode(), 1)
  eq(child.fn.getcmdline(), "ech")
  child.type_keys("<Esc>")
  return nil
end
T["typing a command pops the completion menu unselected"] = _9_
local function _10_()
  child.o.wildoptions = "pum,fuzzy"
  child.cmd("luafile lua/config/options.lua")
  eq(child.o.wildoptions, "pum,fuzzy")
  local patterns = prompts()
  table.sort(patterns)
  eq(patterns, {"/", ":", "\\?"})
  for _, flag in ipairs({"c", "S"}) do
    local _0, count = string.gsub(child.o.shortmess, flag, "")
    eq(count, 1, flag)
  end
  return nil
end
T["reloading options preserves one completion hook per prompt and unique flags"] = _10_
local function _11_()
  child.api.nvim_buf_set_lines(0, 0, -1, false, {"alpha", "alpine"})
  child.type_keys("/", "alp")
  eq(child.fn.wildmenumode(), 1)
  child.type_keys("<Esc>")
  return nil
end
T["typing a search pattern pops buffer-word completion"] = _11_
local function _12_()
  local function count_hooks()
    return #vim.api.nvim_get_autocmds({group = "nvim.ui2"})
  end
  eq(child.lua_func(count_hooks), 0)
  child.api.nvim_ui_attach(80, 24, {})
  local function _13_()
    return require("config.options").enable_ui2()
  end
  child.lua_func(_13_)
  eq((child.lua_func(count_hooks) > 0), true)
  return nil
end
T["experimental ui2 message layer activates with a UI"] = _12_
options("search is smart-case", {ignorecase = true, smartcase = true})
options("splits open right and below", {splitright = true, splitbelow = true})
options("the built-in mode message is off (the statusline badge replaces it)", {showmode = false})
local function _14_()
  eq(child.o.showtabline, 0)
  child.cmd("edit a.txt | edit b.txt | tabnew")
  eq(child.o.showtabline, 0)
  eq(#child.api.nvim_list_tabpages(), 2)
  return nil
end
T["the tab bar never shows, even with several buffers and tab pages"] = _14_
local function _15_()
  eq((nil ~= string.find(child.o.shortmess, "S", 1, true)), true)
  return nil
end
T["the built-in search count is off (the statusline renders it)"] = _15_
local function _16_()
  local config
  local function _17_()
    local d = assert(vim.diagnostic.config())
    return {d.severity_sort, d.signs, d.virtual_text.current_line, d.virtual_lines.current_line}
  end
  config = child.lua_func(_17_)
  eq(config, {true, true, false, true})
  return nil
end
T["diagnostics: eol text off the cursor line, expanded on it"] = _16_
options("gutter is always visible", {signcolumn = "yes"})
options("cursorhold is snappy for document highlight", {updatetime = 250})
return T
