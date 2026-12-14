-- Generated from fnl/tests/test_editing.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local eventually = _local_1_.eventually
local function set_lines(text, col)
  child.api.nvim_buf_set_lines(0, 0, -1, false, text)
  return child.api.nvim_win_set_cursor(0, {1, (col or 0)})
end
local function lines()
  return child.api.nvim_buf_get_lines(0, 0, -1, false)
end
local function _2_()
  local original = "call(alpha, nested(beta, gamma), \"a,b\")"
  set_lines({original}, 6)
  child.type_keys("gS")
  eq(lines(), {"call(", "\talpha,", "\tnested(beta, gamma),", "\t\"a,b\"", ")"})
  child.type_keys("gS")
  eq(lines(), {original})
  return nil
end
T["gS splits and rejoins arguments while respecting nested commas"] = _2_
local function _3_()
  local removed = child.api.nvim_get_current_buf()
  child.cmd("vsplit")
  local windows = child.api.nvim_list_wins()
  child.type_keys("<Space>q")
  eq(child.api.nvim_list_wins(), windows)
  eq(child.fn.buflisted(removed), 0)
  eq((child.api.nvim_get_current_buf() ~= removed), true)
  return nil
end
T["Space q removes a buffer and keeps its windows"] = _3_
local function _4_()
  set_lines({"a = 1", "long_name = 2"})
  child.type_keys("Vj<Space>oa=<CR>")
  eq(lines(), {"a         = 1", "long_name = 2"})
  return nil
end
T["alignment previews assignments on a visual selection"] = _4_
local function _5_()
  local original = {"a = 1", "long_name = 2"}
  set_lines(original)
  child.type_keys("Vj<Space>oa=<Esc>")
  eq(lines(), original)
  return nil
end
T["alignment can be canceled without changing the selection text"] = _5_
local function move_and_undo(keys)
  local original = {"alpha", "beta", "gamma"}
  set_lines(original)
  child.type_keys(keys)
  eq(lines(), {"beta", "gamma", "alpha"})
  eq(child.fn.mode(), "V")
  child.type_keys("<Esc>u")
  return eq(lines(), original)
end
local function _6_()
  move_and_undo("V<M-j><M-j>")
  return nil
end
T["Alt movement preserves the selection and groups moves for undo"] = _6_
local function _7_()
  set_lines({"alpha", "beta", "gamma"})
  child.type_keys("<Space>omj")
  eq(lines(), {"beta", "alpha", "gamma"})
  child.type_keys("<Space>omk")
  eq(lines(), {"alpha", "beta", "gamma"})
  return nil
end
T["Space o m moves lines without Alt keys"] = _7_
local function _8_()
  set_lines({"abcde"}, 1)
  child.type_keys("vl<Space>oml")
  eq(lines(), {"adbce"})
  eq(child.fn.mode(), "v")
  child.type_keys("<Space>omh")
  eq(lines(), {"abcde"})
  return nil
end
T["Space o m moves a selection horizontally and keeps it selected"] = _8_
local function _9_()
  move_and_undo("V<Space>omj<Space>omj")
  return nil
end
T["Space o m groups consecutive selection moves into one undo step"] = _9_
local function _10_()
  set_lines({"one two"})
  child.type_keys("<Space>oxiw", "w", "<Space>oxiw")
  eq(lines(), {"two one"})
  return nil
end
T["exchange swaps two text objects"] = _10_
local function _11_()
  set_lines({"one two"})
  child.type_keys("<Space>odiw")
  eq(lines(), {"oneone two"})
  child.type_keys(".")
  eq(lines(), {"oneoneoneone two"})
  return nil
end
T["duplication composes with text objects and dot-repeat"] = _11_
local function _12_()
  set_lines({"one", "two"})
  child.type_keys("<Space>odd")
  eq(lines(), {"one", "one", "two"})
  return nil
end
T["the doubled duplicate operator acts on a line"] = _12_
local function _13_()
  set_lines({"old name"})
  child.fn.setreg("a", "new")
  child.type_keys("\"a<Space>oriw")
  eq(lines(), {"new name"})
  return nil
end
T["replace uses the selected register"] = _13_
local function _14_()
  set_lines({"(charlie, alpha, bravo)"}, 3)
  child.type_keys("<Space>osi(")
  eq(lines(), {"(alpha, bravo, charlie)"})
  return nil
end
T["sort handles comma-separated items inside a text object"] = _14_
local function _15_()
  set_lines({"6 * 7"})
  child.type_keys("v$<Space>o=")
  eq(lines(), {"42"})
  return nil
end
T["evaluate replaces a selected Lua expression with its result"] = _15_
local function _16_()
  for _, lhs in ipairs({"ga", "gm", "gs", "gX"}) do
    eq(child.fn.maparg(lhs, "n"), "", lhs)
  end
  local desc
  local function _17_()
    return vim.fn.maparg("gx", "n", false, true).desc
  end
  desc = child.lua_func(_17_)
  eq((nil ~= desc:find("Opens filepath or URI", 1, true)), true)
  return nil
end
T["new text operations preserve native ga, gm, gs and gx"] = _16_
local function _18_()
  set_lines({"TODO TODOING MYTODO FIXME HACK NOTE #87c3ff"})
  local function _19_()
    return require("mini.hipatterns").update()
  end
  child.lua_func(_19_)
  local function highlighters()
    local patterns = require("mini.hipatterns")
    local names
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for _, hit in ipairs(patterns.get_matches()) do
        local val_28_ = hit.highlighter
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      names = tbl_26_
    end
    table.sort(names)
    return names
  end
  local function _21_()
    return child.lua_func(highlighters)
  end
  eventually(_21_, {"fixme", "hack", "hex_color", "note", "todo"}, 1000)
  return nil
end
T["pattern highlighting matches whole markers and previews hex colors"] = _18_
return T
