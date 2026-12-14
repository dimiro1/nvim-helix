-- Generated from fnl/config/languages/go.fnl by make fennel. Edit the Fennel source.
local server = {cmd = {"gopls"}, filetypes = {"go", "gomod", "gowork", "gotmpl"}, root_markers = {"go.work", "go.mod", ".git"}}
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
  local buf = (target or vim.api.nvim_get_current_buf())
  for _, client in ipairs(vim.lsp.get_clients({bufnr = buf, name = "gopls"})) do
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
local function setup_format(buf)
  local vars = vim.b[buf]
  if not vars.config_go_format_disabled then
    local group_3_ = vim.api.nvim_create_augroup(format_group(buf), {clear = true})
    local function _4_()
      format(buf)
      return nil
    end
    vim.api.nvim_create_autocmd("BufWritePre", {buf = buf, callback = _4_, group = group_3_})
    return nil
  else
    return nil
  end
end
local function toggle_format(buf)
  local vars = vim.b[buf]
  vars.config_go_format_disabled = not vars.config_go_format_disabled
  if vars.config_go_format_disabled then
    return vim.api.nvim_del_augroup_by_name(format_group(buf))
  else
    return setup_format(buf)
  end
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
  local target = alternate_path(vim.api.nvim_buf_get_name(0))
  if not target then
    return vim.notify("Open a named Go file first", vim.log.levels.WARN)
  elseif (0 == vim.fn.filereadable(target)) then
    return vim.notify(("No matching Go file: " .. target), vim.log.levels.WARN)
  else
    return vim.cmd.edit(vim.fn.fnameescape(target))
  end
end
local function undo(buf)
  local vars = vim.b[buf]
  if vars.config_go_cleanup then
    vim.api.nvim_del_autocmd(vars.config_go_cleanup)
    vars.config_go_cleanup = nil
    if not vars.config_go_format_disabled then
      vim.api.nvim_del_augroup_by_name(format_group(buf))
    else
    end
    vim.api.nvim_buf_del_user_command(buf, "GoFormatOnSaveToggle")
    vim.api.nvim_buf_del_user_command(buf, "GoAlternate")
    return vim.keymap.del("n", "<LocalLeader>t", {buffer = buf})
  else
    return nil
  end
end
return {server = server, format = format, setup_format = setup_format, toggle_format = toggle_format, alternate_path = alternate_path, alternate = alternate, undo = undo}
