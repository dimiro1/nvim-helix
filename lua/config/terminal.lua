-- Generated from fnl/config/terminal.fnl by make fennel. Edit the Fennel source.
local _local_1_ = require("config.float")
local open = _local_1_.open
local state = {}
local function keys(buf)
  local function _2_()
    vim.api.nvim_chan_send(vim.bo[buf].channel, "\15")
    return vim.cmd.startinsert()
  end
  return vim.keymap.set("n", "<C-o>", _2_, {buffer = buf, desc = "Send Ctrl-o to the terminal"})
end
local function setup()
  local group_3_ = vim.api.nvim_create_augroup("config.terminal", {clear = true})
  local function _4_(ev)
    keys(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("TermOpen", {callback = _4_, group = group_3_})
  return nil
end
local function toggle()
  if (state.win and vim.api.nvim_win_is_valid(state.win)) then
    vim.api.nvim_win_close(state.win, true)
    state.win = nil
  else
    if (not state.buf or not vim.api.nvim_buf_is_valid(state.buf)) then
      state.buf = vim.api.nvim_create_buf(false, true)
    else
    end
    state.win = open(state.buf)
    if (vim.bo[state.buf].buftype ~= "terminal") then
      vim.fn.jobstart(vim.o.shell, {term = true})
    else
    end
    vim.cmd.startinsert()
  end
  return nil
end
return {setup = setup, toggle = toggle, open = open, keys = keys, state = state}
