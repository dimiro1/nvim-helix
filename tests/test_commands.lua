-- Generated from fnl/tests/test_commands.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local commands = require("config.commands")
local T = test.new_set()
local eq = test.expect.equality
local function _1_()
  local lines = {"                    *:restart*", ":restart [+cmd] [command]", "Restarts Nvim. See also |ZR|.", "", "", "A later paragraph that should not appear."}
  return eq(commands.extract_help(lines, ":restart"), {":restart [+cmd] [command]", "Restarts Nvim. See also |ZR|."})
end
T["extract_help takes the prose after an anchor-only line"] = _1_
local function _2_()
  local lines = {"                    *:w* *:write*", "                    *E502* *E503*", ":w[rite] [++opt]  Write the whole buffer.", ""}
  return eq(commands.extract_help(lines, ":write"), {":w[rite] [++opt]  Write the whole buffer."})
end
T["extract_help skips stacked tag/error lines before the prose"] = _2_
local function _3_()
  local lines = {":[N]sp[lit] [++opt]\t\t\t*:sp* *:split*", "Split current window in two.", ""}
  return eq(commands.extract_help(lines, ":split"), {":[N]sp[lit] [++opt]", "Split current window in two."})
end
T["extract_help keeps content sharing the anchor line, strips the tags"] = _3_
local function _4_()
  return eq(commands.extract_help({"nothing here"}, ":nope"), nil)
end
T["extract_help returns nil when the tag is absent"] = _4_
local function _5_()
  local lines = {"                    *:restart*", ":restart", "Restarts Nvim.", "", string.rep("-", 78), "A new section heading"}
  return eq(commands.extract_help(lines, ":restart"), {":restart", "Restarts Nvim."})
end
T["extract_help stops at a section rule"] = _5_
local function _6_()
  local lines = {"*:Demo*", "First paragraph", ""}
  for n = 1, 50 do
    table.insert(lines, ("Line " .. n))
  end
  local result = assert(commands.extract_help(lines, ":Demo"))
  eq(#result, 25)
  eq(result[2], "")
  return eq(result[25], "Line 23")
end
T["extract_help preserves a paragraph break and caps long entries at 25 lines"] = _6_
local function _7_()
  local rows = commands.normalize({{Z = {definition = "jump to dir"}}}, {"Z", "edit"})
  local _8_
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, row in ipairs(rows) do
      local val_28_ = {row.cmd_name, (row.definition or false)}
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    _8_ = tbl_26_
  end
  return eq(_8_, {{"Z", "jump to dir"}, {"edit", false}})
end
T["normalize keeps a defined command over a bare built-in of the same name"] = _7_
local live, child = dofile("tests/helpers/editor.lua")
T["in a live editor"] = live
local function _10_()
  local function missing()
    local palette = require("config.commands")
    local names = {"extract_help", "help_text", "docs", "normalize", "list", "pick", "prefill"}
    local tbl_26_ = {}
    local i_27_ = 0
    for _, name in ipairs(names) do
      local val_28_
      if ("function" ~= type(palette[name])) then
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
    return tbl_26_
  end
  return eq(child.lua_func(missing), {})
end
live["config.commands is wired"] = _10_
local function _13_()
  local function prompt()
    local label = nil
    local function _14_(_, opts, choose)
      label = opts.prompt
      return choose(nil)
    end
    vim.ui.select = _14_
    require("config.commands").pick()
    return label
  end
  local function _15_()
    return require("config.pickers").PROMPTS.command_palette
  end
  return eq(child.lua_func(prompt), child.lua_func(_15_))
end
live["the command palette reads its prompt from the shared standard"] = _13_
local function preview(accept_3f)
  local palette = require("config.commands")
  local result = {}
  local function _16_()
    return {{name = "TestZulu", definition = "Zulu body"}, {name = "TestAlpha", definition = "Alpha body"}}
  end
  palette.list = _16_
  local function _17_(name)
    assert(accept_3f, "Command prefilled on cancel")
    result.chosen = name
    return nil
  end
  palette.prefill = _17_
  local function _19_(_18_, opts, choose)
    local first = _18_[1]
    local second = _18_[2]
    result.displayed = opts.format_item(first)
    local buf = opts.preview_item(first).buf
    result.text = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    assert((buf == opts.preview_item(second).buf))
    assert((vim.bo[buf].filetype == "help"))
    assert((vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == "Zulu body"))
    local function _20_()
      if accept_3f then
        return second
      else
        return nil
      end
    end
    choose(_20_())
    result.closed = not vim.api.nvim_buf_is_valid(buf)
    return nil
  end
  vim.ui.select = _19_
  palette.pick()
  return result
end
local function _21_()
  return eq(child.lua_func(preview, true), {displayed = "TestAlpha", text = {"Alpha body"}, chosen = "TestZulu", closed = true})
end
live["the command palette previews help and prefills the chosen command"] = _21_
local function _22_()
  local result = child.lua_func(preview, false)
  eq(result.closed, true)
  eq(result.chosen, nil)
  return eq(child.fn.getcmdline(), "")
end
live["cancelling the command palette cleans up its preview and preserves the cmdline"] = _22_
local function visible_preview_3f(text)
  local function _23_()
    local function _24_(win)
      local buf = vim.api.nvim_win_get_buf(win)
      return ((vim.bo[buf].filetype == "help") and (vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == text))
    end
    return vim.iter(vim.api.nvim_tabpage_list_wins(0)):any(_24_)
  end
  return vim.wait(5000, _23_, 20)
end
local function _25_()
  child.o.columns = 120
  child.o.lines = 35
  local item = {name = "TestPalettePreview", definition = "Preview integration fixture"}
  local function _26_(entry)
    local function _27_()
      return {entry}
    end
    require("config.commands")["list"] = _27_
    return nil
  end
  child.lua_func(_26_, item)
  child.type_keys("<Space>?")
  eq(child.lua_func(visible_preview_3f, item.definition), true)
  child.type_keys("<CR>")
  local function _28_()
    return (child.fn.getcmdline() == item.name)
  end
  eq(vim.wait(5000, _28_, 20), true)
  return eq(child.fn.mode(), "c")
end
live["Space ? displays a command preview and accepts the choice"] = _25_
local function docs(name, definition)
  local function _29_(cmd, fallback)
    return require("config.commands").docs(cmd, fallback)
  end
  return child.lua_func(_29_, name, definition)
end
local function _30_()
  local text = string.lower(table.concat(docs("split"), "\n"))
  return assert(text:find("split", 1, true))
end
live["docs resolves a real built-in command via :help"] = _30_
local function _31_()
  local function check_guide(guide)
    vim.cmd.help(guide)
    assert(((vim.bo.filetype == "help") and (vim.fn.expand("%:t") == (guide .. ".txt"))))
    local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    for link in text:gmatch("|([^|%s]+)|") do
      vim.cmd.help(link)
      assert(vim.api.nvim_get_current_line():find(("*" .. link .. "*"), 1, true), link)
    end
    return nil
  end
  child.lua_func(check_guide, "config-guide")
  return child.lua_func(check_guide, "config-fennel")
end
live["both guides open in help and their links reach the documented sections"] = _31_
local function _32_()
  local done = table.concat(docs("ReviewDone"), "\n")
  assert(done:find("will be lost", 1, true))
  assert(done:find("Space W", 1, true))
  eq(done:find("ReviewStack", 1, true), nil)
  return assert(string.find(table.concat(docs("ReviewApprove"), "\n"), "sends an approval", 1, true))
end
live["the palette previews only the selected review entry"] = _32_
local function _33_()
  eq(docs("NoHelpTagCmdXyz", "my definition"), {"my definition"})
  return eq(docs("NoHelpTagCmdXyz"), {})
end
live["docs falls back to the definition, then to empty"] = _33_
local function _34_()
  local function _35_()
    return require("config.commands").prefill("echo")
  end
  child.lua_func(_35_)
  eq(child.fn.mode(), "c")
  return eq(child.fn.getcmdline(), "echo")
end
live["prefill puts the command on the cmdline without running it"] = _34_
local function command(name)
  local function _36_(target)
    local palette = require("config.commands")
    local function _37_(_241)
      return (_241.cmd_name == target)
    end
    return vim.iter(palette.list()):find(_37_)
  end
  return child.lua_func(_36_, name)
end
local function _38_()
  local item = command("KillPort")
  return eq(docs(item.name, item.definition), {"Kill the process listening on a TCP port"})
end
live["the command palette previews the Fennel command docstring"] = _38_
local function _39_()
  child.api.nvim_create_user_command("CommandsProbe", "", {})
  return eq(command("CommandsProbe").name, "CommandsProbe")
end
live["list picks up registered user commands"] = _39_
return T
