-- Generated from fnl/config/windows.fnl by make fennel. Edit the Fennel source.
local function width_resize_cmd(key, has_right, count)
  local grow = ((key == ">") == has_right)
  local _1_
  if grow then
    _1_ = "+"
  else
    _1_ = "-"
  end
  return string.format("vertical resize %s%d", _1_, count)
end
local function resize_width(key, count)
  local has_right = (vim.fn.winnr("l") ~= vim.fn.winnr())
  return vim.cmd(width_resize_cmd(key, has_right, (count or vim.v.count1)))
end
local function before_3f(a, b)
  local _local_3_ = vim.api.nvim_win_get_position(a)
  local row_a = _local_3_[1]
  local col_a = _local_3_[2]
  local _local_4_ = vim.api.nvim_win_get_position(b)
  local row_b = _local_4_[1]
  local col_b = _local_4_[2]
  if (row_a == row_b) then
    return (col_a < col_b)
  else
    return (row_a < row_b)
  end
end
local function focus(index)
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
return {focus = focus, resize_width = resize_width, width_resize_cmd = width_resize_cmd}
