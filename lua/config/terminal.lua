-- Generated from fnl/config/terminal.fnl by make fennel. Edit the Fennel source.
local state = {}
local function keys(buf)
  local function _1_()
    vim.api.nvim_chan_send(vim.bo[buf].channel, "\15")
    return vim.cmd.startinsert()
  end
  return vim.keymap.set("n", "<C-o>", _1_, {buffer = buf, desc = "Send Ctrl-o to the terminal"})
end
local function setup()
  local group_2_ = vim.api.nvim_create_augroup("config.terminal", {clear = true})
  local function _3_(ev)
    keys(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("TermOpen", {callback = _3_, group = group_2_})
  return nil
end
local function open(buf)
  local height = math.floor((vim.o.lines * 0.8))
  local width = math.floor((vim.o.columns * 0.8))
  return vim.api.nvim_open_win(buf, true, {relative = "editor", row = math.max((math.floor(((vim.o.lines - height) / 2)) - 1), 0), col = math.floor(((vim.o.columns - width) / 2)), width = width, height = height, border = "single"})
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
