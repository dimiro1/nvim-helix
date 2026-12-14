-- Generated from fnl/config/lsp.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local references = require("config.document_highlight")
local languages = {gopls = require("config.languages.go"), ts_ls = require("config.languages.typescript"), pyright = require("config.languages.python"), jdtls = require("config.languages.java"), fennel_ls = require("config.languages.fennel"), lua_ls = require("config.languages.lua")}
local servers
do
  local tbl_21_ = {}
  for name, language in pairs(languages) do
    local k_22_, v_23_ = name, language.server
    if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
      tbl_21_[k_22_] = v_23_
    else
    end
  end
  servers = tbl_21_
end
local names
do
  local tbl_26_ = {}
  local i_27_ = 0
  for name in vim.spairs(languages) do
    local val_28_ = name
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  names = tbl_26_
end
local function dismiss_float(buf)
  local win = vim.b[(buf or api.nvim_get_current_buf())].lsp_floating_preview
  if (win and api.nvim_win_is_valid(win)) then
    api.nvim_win_close(win, true)
    return true
  else
    return false
  end
end
local function arm_dismiss(buf)
  local group = ("config.lsp.hover." .. buf)
  local function clear(owner)
    api.nvim_del_augroup_by_name(group)
    if (owner == vim.fn.maparg("<Esc>", "n", false, true).callback) then
      return vim.keymap.del("n", "<Esc>", {buffer = buf})
    else
      return nil
    end
  end
  local function dismiss()
    clear(dismiss)
    if not dismiss_float(buf) then
      return api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
    else
      return nil
    end
  end
  vim.keymap.set("n", "<Esc>", dismiss, {buffer = buf, nowait = true, desc = "Dismiss hover docs"})
  local group_6_ = vim.api.nvim_create_augroup(group, {clear = true})
  local function _7_()
    clear(dismiss)
    return nil
  end
  vim.api.nvim_create_autocmd({"CursorMoved", "CursorMovedI", "BufLeave", "BufWipeout"}, {buf = buf, callback = _7_, group = group_6_})
  return nil
end
local function hover()
  local buf = api.nvim_get_current_buf()
  vim.lsp.buf.hover()
  if (buf == api.nvim_get_current_buf()) then
    return arm_dismiss(buf)
  else
    return nil
  end
end
local function setup()
  for _, name in ipairs(names) do
    local language = languages[name]
    vim.lsp.config(name, language.server)
    if language.setup then
      language.setup(name)
    else
    end
  end
  vim.lsp.enable(names)
  local group_10_ = vim.api.nvim_create_augroup("config.lsp", {clear = true})
  local function _11_()
    if (vim.w.lsp_floating_bufnr ~= nil) then
      vim.keymap.set("n", "<Esc>", "<Cmd>bdelete<CR>", {buffer = 0, nowait = true, silent = true, desc = "Close docs"})
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinEnter", {callback = _11_, group = group_10_})
  local function _13_(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, ev.buf)
    else
    end
    if client:supports_method("textDocument/documentHighlight", ev.buf) then
      references.attach(ev.buf)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("LspAttach", {callback = _13_, group = group_10_})
  return nil
end
return {servers = servers, setup = setup, hover = hover, dismiss_float = dismiss_float, go_format = languages.gopls.format, open_jdt_class = languages.jdtls.open_jdt_class, venv_python = languages.pyright.venv_python, use_project_venv = languages.pyright.use_project_venv}
