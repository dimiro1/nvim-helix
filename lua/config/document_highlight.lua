-- Generated from fnl/config/document_highlight.fnl by make fennel. Edit the Fennel source.
local function group_name(buf)
  return ("config.lsp.highlight." .. buf)
end
local function enabled(buf)
  return (true == vim.b[buf].config_document_highlight)
end
local function enable(buf)
  do
    local group_1_ = vim.api.nvim_create_augroup(group_name(buf), {clear = true})
    local function _2_()
      vim.lsp.buf.document_highlight()
      return nil
    end
    vim.api.nvim_create_autocmd({"CursorHold", "CursorHoldI"}, {buf = buf, callback = _2_, group = group_1_})
    local function _3_()
      vim.lsp.buf.clear_references()
      return nil
    end
    vim.api.nvim_create_autocmd({"CursorMoved", "CursorMovedI", "BufLeave"}, {buf = buf, callback = _3_, group = group_1_})
  end
  vim.b[buf]["config_document_highlight"] = true
  return nil
end
local function disable(buf, choice)
  vim.api.nvim_del_augroup_by_name(group_name(buf))
  vim.lsp.util.buf_clear_references(buf)
  vim.b[buf]["config_document_highlight"] = choice
  return nil
end
local function toggle(buf)
  if enabled(buf) then
    return disable(buf, false)
  else
    return enable(buf)
  end
end
local function another_provider_3f(buf, departing)
  local found = false
  for _, client in ipairs(vim.lsp.get_clients({bufnr = buf, method = "textDocument/documentHighlight"})) do
    found = (found or (client.id ~= departing))
  end
  return found
end
local function attach(buf)
  local function _5_()
    return toggle(buf)
  end
  vim.api.nvim_buf_create_user_command(buf, "DocumentHighlightToggle", _5_, {desc = "Toggle LSP reference highlights in this buffer"})
  if (nil == vim.b[buf].config_document_highlight) then
    enable(buf)
  else
  end
  local group = ("config.lsp.providers." .. buf)
  local group_7_ = vim.api.nvim_create_augroup(group, {clear = true})
  local function _8_(ev)
    if ((ev.event ~= "LspDetach") or not another_provider_3f(buf, ev.data.client_id)) then
      if enabled(buf) then
        disable(buf, nil)
      else
      end
      vim.api.nvim_buf_del_user_command(buf, "DocumentHighlightToggle")
      vim.api.nvim_del_augroup_by_name(group)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd({"LspDetach", "BufUnload", "BufWipeout"}, {buf = buf, callback = _8_, group = group_7_})
  return nil
end
local function for_buffer(action)
  local function _11_(buf)
    local function _12_()
      if ((buf == nil) or (buf == 0)) then
        return vim.api.nvim_get_current_buf()
      else
        return buf
      end
    end
    return action(_12_())
  end
  return _11_
end
return {attach = for_buffer(attach), enabled = for_buffer(enabled), toggle = for_buffer(toggle)}
