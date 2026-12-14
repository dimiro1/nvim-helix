-- Generated from fnl/config/lsp.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local servers = {}
local disabled = {completion = false, document_highlight = false}
local settings = {languages = {}, completion = true, document_highlight = true, hover = true}
local active = nil
local function select_languages(languages)
  assert(vim.islist(languages), "Expected a list of LSP languages")
  local selected = {}
  for _, key in ipairs(languages) do
    local language = require(("config.languages." .. key))
    local name = assert(language.name, ("Missing server name for " .. key))
    assert(language.server, ("Missing server config for " .. key))
    assert(not selected[name], ("Duplicate LSP server " .. name))
    selected[name] = language
  end
  return selected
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
  local group_4_ = vim.api.nvim_create_augroup(group, {clear = true})
  local function _5_()
    clear(dismiss)
    return nil
  end
  vim.api.nvim_create_autocmd({"CursorMoved", "CursorMovedI", "BufLeave", "BufWipeout"}, {buf = buf, callback = _5_, group = group_4_})
  return nil
end
local function hover()
  local buf = api.nvim_get_current_buf()
  vim.lsp.buf.hover()
  if (settings.hover and (buf == api.nvim_get_current_buf())) then
    return arm_dismiss(buf)
  else
    return nil
  end
end
local function configure_buffer(client, buf, previous)
  if ((settings.completion ~= previous.completion) and client:supports_method("textDocument/completion", buf)) then
    vim.lsp.completion.enable(settings.completion, client.id, buf)
  else
  end
  if ((settings.document_highlight ~= previous.document_highlight) and client:supports_method("textDocument/documentHighlight", buf)) then
    local references = require("config.document_highlight")
    if settings.document_highlight then
      return references.attach(buf)
    else
      return references.detach(buf)
    end
  else
    return nil
  end
end
local function setup_hooks(previous)
  do
    local group_10_ = vim.api.nvim_create_augroup("config.lsp", {clear = true})
    if settings.hover then
      local function _11_()
        if (vim.w.lsp_floating_bufnr ~= nil) then
          vim.keymap.set("n", "<Esc>", "<Cmd>bdelete<CR>", {buffer = 0, nowait = true, silent = true, desc = "Close docs"})
        else
        end
        return nil
      end
      vim.api.nvim_create_autocmd("WinEnter", {callback = _11_, group = group_10_})
    else
    end
    if (settings.completion or settings.document_highlight) then
      local function _14_(ev)
        local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
        configure_buffer(client, ev.buf, disabled)
        return nil
      end
      vim.api.nvim_create_autocmd("LspAttach", {callback = _14_, group = group_10_})
    else
    end
  end
  for _, client in ipairs(vim.lsp.get_clients()) do
    for buf in pairs(client.attached_buffers) do
      configure_buffer(client, buf, previous)
    end
  end
  return nil
end
local function legacy_helper(_, key)
  local found = nil
  for _0, language in pairs((active or {})) do
    found = (found or (language.legacy and language.legacy[key]))
  end
  return found
end
local function setup(opts)
  local options = vim.tbl_extend("force", settings, (opts or {}))
  local selected = select_languages(options.languages)
  local previous
  if active then
    previous = settings
  else
    previous = disabled
  end
  for name, language in pairs((active or {})) do
    if not selected[name] then
      vim.lsp.enable(name, false)
      if language.teardown then
        language.teardown()
      else
      end
      servers[name] = nil
    else
    end
  end
  settings = options
  active = selected
  setup_hooks(previous)
  local names = {}
  for name, language in vim.spairs(selected) do
    table.insert(names, name)
    servers[name] = language.server
    vim.lsp.config(name, language.server)
    if language.setup then
      language.setup()
    else
    end
  end
  if next(names) then
    return vim.lsp.enable(names)
  else
    return nil
  end
end
return setmetatable({servers = servers, setup = setup, hover = hover, dismiss_float = dismiss_float}, {__index = legacy_helper})
