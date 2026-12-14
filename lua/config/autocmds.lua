-- Generated from fnl/config/autocmds.fnl by make fennel. Edit the Fennel source.
local function lsp(server)
  local references = require("config.document_highlight")
  local group_1_ = vim.api.nvim_create_augroup("config.lsp", {clear = true})
  local function _2_()
    if (vim.w.lsp_floating_bufnr ~= nil) then
      vim.keymap.set("n", "<Esc>", "<Cmd>bdelete<CR>", {buffer = 0, nowait = true, silent = true, desc = "Close docs"})
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinEnter", {callback = _2_, group = group_1_})
  local function _4_(ev)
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
  vim.api.nvim_create_autocmd("LspAttach", {callback = _4_, group = group_1_})
  local function _7_(ev)
    server.open_jdt_class(ev.buf, ev.match)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadCmd", {pattern = "jdt://*", callback = _7_, group = group_1_})
  return nil
end
local function annotate(render, unload, restore, persist)
  local group_8_ = vim.api.nvim_create_augroup("config.annotate", {clear = true})
  local function _9_(ev)
    if render.state[ev.buf] then
      render.refresh(0)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("CursorMoved", {callback = _9_, group = group_8_})
  local function _11_(ev)
    if ((ev.win ~= 0) and vim.api.nvim_win_is_valid(ev.win) and render.state[vim.api.nvim_win_get_buf(ev.win)]) then
      render.refresh(ev.win)
    else
    end
    return nil
  end
  vim.api.nvim_create_autocmd("WinScrolled", {callback = _11_, group = group_8_})
  local function _13_()
    render.highlights()
    return nil
  end
  vim.api.nvim_create_autocmd("ColorScheme", {callback = _13_, group = group_8_})
  local function _14_(ev)
    unload(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd({"BufUnload", "BufWipeout"}, {callback = _14_, group = group_8_})
  local function _15_(ev)
    unload(ev.buf)
    restore(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadPost", {callback = _15_, group = group_8_})
  local function _16_(ev)
    persist(ev.buf)
    return nil
  end
  vim.api.nvim_create_autocmd("BufWritePost", {callback = _16_, group = group_8_})
  return nil
end
local function statusline(line, paint, update_branch, zoomed_tabs)
  do
    local group_17_ = vim.api.nvim_create_augroup("config.statusline.modes", {clear = true})
    local function _18_()
      paint()
      return nil
    end
    vim.api.nvim_create_autocmd("ColorScheme", {callback = _18_, group = group_17_})
  end
  do
    local group_19_ = vim.api.nvim_create_augroup("config.statusline", {clear = true})
    local function _20_(ev)
      update_branch(ev.buf)
      return nil
    end
    vim.api.nvim_create_autocmd({"BufEnter", "FocusGained", "DirChanged"}, {callback = _20_, group = group_19_})
  end
  local group_21_ = vim.api.nvim_create_augroup("config.statusline.redraw", {clear = true})
  local function _22_(ev)
    line.track_progress(ev.data)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspProgress", {callback = _22_, group = group_21_})
  local function _23_(ev)
    line.forget_client(ev.data.client_id)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("LspDetach", {callback = _23_, group = group_21_})
  vim.api.nvim_create_autocmd("User", {pattern = "MiniDiffUpdated", command = "redrawstatus", group = group_21_})
  local function _24_(ev)
    zoomed_tabs[ev.data.tab] = (ev.data.zoomed or nil)
    vim.cmd.redrawstatus()
    return nil
  end
  vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _24_, group = group_21_})
  return nil
end
local function cmdline()
  local group_25_ = vim.api.nvim_create_augroup("config.cmdlinecomplete", {clear = true})
  local function _26_()
    vim.fn.wildtrigger()
    return nil
  end
  vim.api.nvim_create_autocmd("CmdlineChanged", {pattern = {":", "/", "\\?"}, callback = _26_, group = group_25_})
  return nil
end
local function treesitter(plugins)
  local group_27_ = vim.api.nvim_create_augroup("config.treesitter", {clear = true})
  local function _28_(ev)
    do
      local lang = plugins.treesitter_lang(ev.match)
      if lang then
        pcall(vim.treesitter.start, ev.buf, lang)
      else
      end
    end
    return nil
  end
  vim.api.nvim_create_autocmd("FileType", {callback = _28_, group = group_27_})
  return nil
end
return {lsp = lsp, annotate = annotate, statusline = statusline, cmdline = cmdline, treesitter = treesitter}
