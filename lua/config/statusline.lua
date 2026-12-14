-- Generated from fnl/config/statusline.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local git = require("config.git")
local crumbs = require("config.breadcrumbs")
local layout = require("config.statusline.layout")
local style = require("config.statusline.style")
local endings = {unix = "LF", dos = "CRLF", mac = "CR"}
local severity = vim.diagnostic.severity
local progress = {}
local progress_text = ""
local function detect_branch(path)
  local root = vim.fs.root(path, ".git")
  return (root and git.branch(root))
end
local function update_branch(buf)
  local root
  if ("" == vim.bo[buf].buftype) then
    root = vim.fs.root(buf, ".git")
  else
    root = nil
  end
  vim.b[buf]["config_branch"] = (root and git.branch(root))
  vim.b[buf]["config_worktree"] = (root and vim.fs.basename(root))
  return nil
end
local function progress_entries()
  local keys = vim.tbl_keys(progress)
  table.sort(keys)
  local tbl_26_ = {}
  local i_27_ = 0
  for _, key in ipairs(keys) do
    local val_28_ = progress[key]
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
local function update_progress()
  progress_text = layout.progress_segment(progress_entries())
  return nil
end
local function track_progress(data)
  local and_3_ = ((_G.type(data) == "table") and (nil ~= data.client_id) and ((_G.type(data.params) == "table") and (nil ~= data.params.token) and (nil ~= data.params.value)))
  if and_3_ then
    local client_id = data.client_id
    local token = data.params.token
    local value = data.params.value
    and_3_ = ("table" == type(value))
  end
  if and_3_ then
    local client_id = data.client_id
    local token = data.params.token
    local value = data.params.value
    local key = (client_id .. ":" .. token)
    local previous = progress[key]
    if (value.kind == "end") then
      progress[key] = nil
    else
      local client = vim.lsp.get_client_by_id(client_id)
      progress[key] = {name = ((client and client.name) or "lsp"), percentage = (value.percentage or (previous and previous.percentage))}
    end
    return update_progress()
  else
    return nil
  end
end
local function forget_client(id)
  local prefix = (id .. ":")
  for key in pairs(progress) do
    if vim.startswith(key, prefix) then
      progress[key] = nil
    else
    end
  end
  return update_progress()
end
local function search_count()
  if (vim.v.hlsearch == 1) then
    local case_8_, case_9_ = pcall(vim.fn.searchcount, {recompute = true, maxcount = 999})
    if ((case_8_ == true) and ((_G.type(case_9_) == "table") and (nil ~= case_9_.current) and (nil ~= case_9_.total))) then
      local current = case_9_.current
      local total = case_9_.total
      return layout.search_segment(current, total)
    else
      local _ = case_8_
      return ""
    end
  else
    return ""
  end
end
local function special_info(buf, win)
  local opts = vim.bo[buf]
  local buftype = opts.buftype
  local filetype = opts.filetype
  if (("" ~= buftype) or layout.filetype_kinds[filetype]) then
    local info = {buftype = buftype, filetype = filetype, name = api.nvim_buf_get_name(buf)}
    if (buftype == "quickfix") then
      local loc = (1 == (vim.fn.getwininfo(win)[1] or {}).loclist)
      local what = {title = 0, idx = 0, size = 0}
      local list
      if loc then
        list = vim.fn.getloclist(win, what)
      else
        list = vim.fn.getqflist(what)
      end
      info.list = {loc = loc, title = list.title, idx = list.idx, size = list.size}
    elseif (buftype == "terminal") then
      info.title = vim.b[buf].term_title
    else
    end
    return info
  else
    return nil
  end
end
local statusline = vim.tbl_extend("error", layout, style, {path_max_width = 40, parse_head = git.parse_head, detect_branch = detect_branch, progress = progress, track_progress = track_progress, forget_client = forget_client, progress_entries = progress_entries, search_count = search_count, special_info = special_info})
local function build(snapshot)
  return layout.build(snapshot, crumbs.separator, statusline.path_max_width)
end
local function file_state(buf, win, active)
  local name = api.nvim_buf_get_name(buf)
  local opts = vim.bo[buf]
  local vars = vim.b[buf]
  local counts = vim.diagnostic.count(buf)
  local workspace = vim.diagnostic.count(nil)
  return {branch = (active and vars.config_branch), worktree = (active and vars.config_worktree), diff = (active and vars.minidiff_summary), file = layout.file_label(name), dependency = layout.dependency_hint(name), modified = opts.modified, readonly = opts.readonly, crumbs = (active and crumbs.trail()), ws_errors = workspace[severity.ERROR], ws_warnings = workspace[severity.WARN], errors = counts[severity.ERROR], warnings = counts[severity.WARN], line = api.nvim_win_get_cursor(win)[1], col = vim.fn.virtcol(".", false, win), encoding = layout.encoding_label(opts.fileencoding, vim.o.encoding), line_ending = endings[opts.fileformat], filetype = opts.filetype, search = (active and search_count()), progress = (active and progress_text)}
end
local function render()
  local win = api.nvim_get_current_win()
  local buf = api.nvim_win_get_buf(win)
  local active = (win == (tonumber(vim.g.actual_curwin) or win))
  local info = special_info(buf, win)
  local snapshot
  if info then
    snapshot = {special = layout.special_label(info)}
  else
    snapshot = file_state(buf, win, active)
  end
  if active then
    snapshot.mode_label = style.mode_labels[api.nvim_get_mode().mode]
  else
    snapshot.mode_label = nil
  end
  snapshot.color = active
  snapshot.zoomed = vim.t[api.nvim_win_get_tabpage(win)].statusline_zoom
  if (vim.o.laststatus == 3) then
    snapshot.width = vim.o.columns
  else
    snapshot.width = api.nvim_win_get_width(win)
  end
  return build(snapshot)
end
local function setup()
  style.paint()
  do
    local group_18_ = vim.api.nvim_create_augroup("config.statusline.modes", {clear = true})
    local function _19_()
      style.paint()
      return nil
    end
    vim.api.nvim_create_autocmd("ColorScheme", {callback = _19_, group = group_18_})
  end
  do
    local group_20_ = vim.api.nvim_create_augroup("config.statusline", {clear = true})
    local function _21_(ev)
      update_branch(ev.buf)
      return nil
    end
    vim.api.nvim_create_autocmd({"BufEnter", "FocusGained", "DirChanged", "BufFilePost"}, {callback = _21_, group = group_20_})
  end
  do
    local group_22_ = vim.api.nvim_create_augroup("config.statusline.redraw", {clear = true})
    local function _23_(ev)
      track_progress(ev.data)
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("LspProgress", {callback = _23_, group = group_22_})
    local function _24_(ev)
      forget_client(ev.data.client_id)
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("LspDetach", {callback = _24_, group = group_22_})
    vim.api.nvim_create_autocmd("User", {pattern = "MiniDiffUpdated", command = "redrawstatus", group = group_22_})
    local function _25_(ev)
      if api.nvim_tabpage_is_valid(ev.data.tab) then
        vim.t[ev.data.tab]["statusline_zoom"] = (ev.data.zoomed or nil)
      else
      end
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _25_, group = group_22_})
  end
  vim.g.qf_disable_statusline = 1
  vim.o.statusline = "%{%v:lua.require'config.statusline'.render()%}"
  return nil
end
statusline["build"] = build
statusline["render"] = render
statusline["setup"] = setup
return statusline
