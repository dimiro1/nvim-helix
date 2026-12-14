-- Generated from fnl/config/languages/go.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local name = "gopls"
local server = {cmd = {name}, filetypes = {"go", "gomod", "gowork", "gotmpl"}, root_markers = {"go.work", "go.mod", ".git"}}
local function organize_imports(client, buf)
  local params = vim.tbl_extend("force", vim.lsp.util.make_range_params(0, client.offset_encoding), {context = {only = {"source.organizeImports"}, diagnostics = {}}})
  local reply = client:request_sync("textDocument/codeAction", params, 2000, buf)
  for _, action in ipairs(((reply and reply.result) or {})) do
    if action.edit then
      vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
    else
    end
  end
  return nil
end
local function format(target)
  local buf = (target or api.nvim_get_current_buf())
  for _, client in ipairs(vim.lsp.get_clients({bufnr = buf, name = name})) do
    organize_imports(client, buf)
  end
  if next(vim.lsp.get_clients({bufnr = buf, method = "textDocument/formatting"})) then
    return vim.lsp.buf.format({bufnr = buf, timeout_ms = 2000})
  else
    return nil
  end
end
local function format_group(buf)
  return ("config.go.format." .. buf)
end
local function clear_format(buf)
  local group = format_group(buf)
  if (1 == vim.fn.exists(("#" .. group))) then
    return api.nvim_del_augroup_by_name(group)
  else
    return nil
  end
end
local function setup_format(buf)
  if vim.b[buf].config_go_format_disabled then
    return clear_format(buf)
  else
    local group_4_ = vim.api.nvim_create_augroup(format_group(buf), {clear = true})
    local function _5_()
      format(buf)
      return nil
    end
    vim.api.nvim_create_autocmd("BufWritePre", {buf = buf, callback = _5_, group = group_4_})
    return nil
  end
end
local function toggle_format(buf)
  local vars = vim.b[buf]
  vars.config_go_format_disabled = not vars.config_go_format_disabled
  return setup_format(buf)
end
local function toggle_current()
  return toggle_format(api.nvim_get_current_buf())
end
local function alternate_path(path)
  local stem = path:match("^(.*)%.go$")
  if stem then
    return ((stem:match("^(.*)_test$") or (stem .. "_test")) .. ".go")
  else
    return nil
  end
end
local function alternate()
  local target = alternate_path(api.nvim_buf_get_name(0))
  if not target then
    return vim.notify("Open a named Go file first", vim.log.levels.WARN)
  elseif (0 == vim.fn.filereadable(target)) then
    return vim.notify(("No matching Go file: " .. target), vim.log.levels.WARN)
  else
    return vim.cmd.edit(vim.fn.fnameescape(target))
  end
end
local alternate_key = "<LocalLeader>t"
local function undo(buf)
  local vars = vim.b[buf]
  if vars.config_go_cleanup then
    api.nvim_del_autocmd(vars.config_go_cleanup)
    vars.config_go_cleanup = nil
    clear_format(buf)
    local commands = api.nvim_buf_get_commands(buf, {})
    local _10_
    do
      local t_9_ = commands.GoFormatOnSaveToggle
      if (nil ~= t_9_) then
        t_9_ = t_9_.callback
      else
      end
      _10_ = t_9_
    end
    if (_10_ == toggle_current) then
      api.nvim_buf_del_user_command(buf, "GoFormatOnSaveToggle")
    else
    end
    local _14_
    do
      local t_13_ = commands.GoAlternate
      if (nil ~= t_13_) then
        t_13_ = t_13_.callback
      else
      end
      _14_ = t_13_
    end
    if (_14_ == alternate) then
      api.nvim_buf_del_user_command(buf, "GoAlternate")
    else
    end
    local lhs = vim.keycode(alternate_key)
    for _, map in ipairs(api.nvim_buf_get_keymap(buf, "n")) do
      if ((map.lhsraw == lhs) and (map.callback == alternate)) then
        vim.keymap.del("n", alternate_key, {buffer = buf})
      else
      end
    end
    return nil
  else
    return nil
  end
end
local function attach(buf)
  local vars = vim.b[buf]
  if not vars.config_go_cleanup then
    local desc = "Switch between the Go source and its test"
    vim.api.nvim_buf_create_user_command(buf, "GoFormatOnSaveToggle", toggle_current, {desc = "Toggle organizing imports and formatting on save in this Go buffer"})
    api.nvim_buf_create_user_command(buf, "GoAlternate", alternate, {desc = desc})
    vim.keymap.set("n", alternate_key, alternate, {buffer = buf, desc = desc})
    setup_format(buf)
    local function _19_()
      return undo(buf)
    end
    vars.config_go_cleanup = api.nvim_create_autocmd("BufUnload", {buf = buf, callback = _19_})
    return nil
  else
    return nil
  end
end
return {name = name, server = server, legacy = {go_format = format}, format = format, setup_format = setup_format, toggle_format = toggle_format, alternate_path = alternate_path, alternate = alternate, attach = attach, undo = undo}
