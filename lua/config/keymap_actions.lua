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
  return require("config.windows").width_resize_cmd(key, has_right, count)
end
local function resize_width(key)
  local function _6_()
    return require("config.windows").resize_width(key)
  end
  return _6_
end
local function window_number(index)
  local function _7_()
    return require("config.windows").focus(index)
  end
  return _7_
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
  local function _11_()
    if (1 == vim.fn.wildmenumode()) then
      return menu
    else
      return plain
    end
  end
  return _11_
end
local function delete_to_end()
  vim.fn.setcmdline(string.sub(vim.fn.getcmdline(), 1, (vim.fn.getcmdpos() - 1)))
  return ""
end
return {move_text = move_text, pair_textobject = pair_textobject, width_resize_cmd = width_resize_cmd, resize_width = resize_width, window_number = window_number, tab = tab, enter = enter, cmdline_keys = cmdline_keys, delete_to_end = delete_to_end}
