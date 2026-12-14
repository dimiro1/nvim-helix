-- Generated from fnl/config/keymap_actions.fnl by make fennel. Edit the Fennel source.
local function move_text(direction)
  local function _1_()
    local move = require("mini.move")
    if (vim.fn.mode() == "n") then
      return move.move_line(direction)
    else
      return move.move_selection(direction)
    end
  end
  return _1_
end
local function pair_textobject(kind, id)
  local function _3_()
    local opts = {n_times = vim.v.count1}
    local mode = vim.fn.mode(1)
    if (mode:sub(1, 2) == "no") then
      local forced = mode:sub(3)
      opts.operator_pending = true
      if (forced == "") then
        opts.vis_mode = "v"
      else
        opts.vis_mode = forced
      end
    else
    end
    return require("mini.ai").select_textobject(kind, id, opts)
  end
  return _3_
end
local function width_resize_cmd(key, has_right, count)
  local grow = ((key == ">") == has_right)
  local _6_
  if grow then
    _6_ = "+"
  else
    _6_ = "-"
  end
  return string.format("vertical resize %s%d", _6_, count)
end
local function resize_width(key)
  local function _8_()
    local has_right = (vim.fn.winnr("l") ~= vim.fn.winnr())
    return vim.cmd(width_resize_cmd(key, has_right, vim.v.count1))
  end
  return _8_
end
local function before_3f(a, b)
  local _local_9_ = vim.api.nvim_win_get_position(a)
  local row_a = _local_9_[1]
  local col_a = _local_9_[2]
  local _local_10_ = vim.api.nvim_win_get_position(b)
  local row_b = _local_10_[1]
  local col_b = _local_10_[2]
  if (row_a == row_b) then
    return (col_a < col_b)
  else
    return (row_a < row_b)
  end
end
local function window_number(index)
  local function _12_()
    local windows
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local val_28_
        if ("" == vim.api.nvim_win_get_config(win).relative) then
          val_28_ = win
        else
          val_28_ = nil
        end
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      windows = tbl_26_
    end
    table.sort(windows, before_3f)
    if windows[index] then
      return vim.api.nvim_set_current_win(windows[index])
    else
      return nil
    end
  end
  return _12_
end
local function selected()
  return vim.fn.complete_info({"selected"}).selected
end
local function tab()
  if (1 == vim.fn.pumvisible()) then
    if (-1 == selected()) then
      return "<C-n><C-y>"
    else
      return "<C-y>"
    end
  elseif vim.snippet.active({direction = 1}) then
    return "<Cmd>lua vim.snippet.jump(1)<CR>"
  else
    return "<Tab>"
  end
end
local function enter()
  if ((1 == vim.fn.pumvisible()) and (selected() >= 0)) then
    return vim.keycode("<C-y>")
  else
    return require("mini.pairs").cr()
  end
end
local function cmdline_keys(menu, plain)
  local function _19_()
    if (1 == vim.fn.wildmenumode()) then
      return menu
    else
      return plain
    end
  end
  return _19_
end
local function delete_to_end()
  vim.fn.setcmdline(string.sub(vim.fn.getcmdline(), 1, (vim.fn.getcmdpos() - 1)))
  return ""
end
return {move_text = move_text, pair_textobject = pair_textobject, width_resize_cmd = width_resize_cmd, resize_width = resize_width, window_number = window_number, tab = tab, enter = enter, cmdline_keys = cmdline_keys, delete_to_end = delete_to_end}
