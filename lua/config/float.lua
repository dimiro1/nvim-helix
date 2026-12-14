-- Generated from fnl/config/float.fnl by make fennel. Edit the Fennel source.
local function open(buf)
  local height = math.floor((vim.o.lines * 0.8))
  local width = math.floor((vim.o.columns * 0.8))
  return vim.api.nvim_open_win(buf, true, {relative = "editor", row = math.max((math.floor(((vim.o.lines - height) / 2)) - 1), 0), col = math.floor(((vim.o.columns - width) / 2)), width = width, height = height, border = "single"})
end
return {open = open}
