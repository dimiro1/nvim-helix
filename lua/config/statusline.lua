-- Generated from fnl/config/statusline.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local layout = require("config.statusline.layout")
local style = require("config.statusline.style")
local features = {git = true, breadcrumbs = true}
local crumbs = nil
local endings = {unix = "LF", dos = "CRLF", mac = "CR"}
local severity = vim.diagnostic.severity
local progress = {}
local progress_text = ""
local function parse_head(content)
  return require("config.git").parse_head(content)
end
local function branch(root)
  if root then
    return require("config.git").branch(root)
  else
    return nil
  end
end
local function detect_branch(path)
  return branch(vim.fs.root(path, ".git"))
end
local function update_branch(buf)
  local root
  if ("" == vim.bo[buf].buftype) then
    root = vim.fs.root(buf, ".git")
  else
    root = nil
  end
  vim.b[buf]["config_branch"] = branch(root)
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
  local and_4_ = ((_G.type(data) == "table") and (nil ~= data.client_id) and ((_G.type(data.params) == "table") and (nil ~= data.params.token) and (nil ~= data.params.value)))
  if and_4_ then
    local client_id = data.client_id
    local token = data.params.token
    local value = data.params.value
    and_4_ = ("table" == type(value))
  end
  if and_4_ then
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
    local case_9_, case_10_ = pcall(vim.fn.searchcount, {recompute = true, maxcount = 999})
    if ((case_9_ == true) and ((_G.type(case_10_) == "table") and (nil ~= case_10_.current) and (nil ~= case_10_.total))) then
      local current = case_10_.current
      local total = case_10_.total
      return layout.search_segment(current, total)
    else
      local _ = case_9_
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
local statusline = vim.tbl_extend("error", layout, style, {parse_head = parse_head, detect_branch = detect_branch, progress = progress, track_progress = track_progress, forget_client = forget_client, progress_entries = progress_entries, search_count = search_count, special_info = special_info})
local function build(snapshot)
  return layout.build(snapshot, (crumbs and crumbs.separator), statusline.path_max_width)
end
local function file_state(buf, win, active)
  local name = api.nvim_buf_get_name(buf)
  local opts = vim.bo[buf]
  local vars = vim.b[buf]
  local counts = vim.diagnostic.count(buf)
  local workspace = vim.diagnostic.count(nil)
  local show_git = (active and features.git)
  return {branch = (show_git and vars.config_branch), worktree = (show_git and vars.config_worktree), diff = (show_git and vars.minidiff_summary), file = layout.file_label(name), dependency = layout.dependency_hint(name), modified = opts.modified, readonly = opts.readonly, crumbs = (active and crumbs and crumbs.trail()), ws_errors = workspace[severity.ERROR], ws_warnings = workspace[severity.WARN], errors = counts[severity.ERROR], warnings = counts[severity.WARN], line = api.nvim_win_get_cursor(win)[1], col = vim.fn.virtcol(".", false, win), encoding = layout.encoding_label(opts.fileencoding, vim.o.encoding), line_ending = endings[opts.fileformat], filetype = opts.filetype, search = (active and search_count()), progress = (active and progress_text)}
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
local function setup(opts)
  if opts then
    features = vim.tbl_extend("force", features, opts)
  else
  end
  crumbs = (features.breadcrumbs and require("config.breadcrumbs"))
  style.paint()
  do
    local group_20_ = vim.api.nvim_create_augroup("config.statusline.modes", {clear = true})
    local function _21_()
      style.paint()
      return nil
    end
    vim.api.nvim_create_autocmd("ColorScheme", {callback = _21_, group = group_20_})
  end
  do
    local group_22_ = vim.api.nvim_create_augroup("config.statusline", {clear = true})
    if features.git then
      local function _23_(ev)
        update_branch(ev.buf)
        return nil
      end
      vim.api.nvim_create_autocmd({"BufEnter", "FocusGained", "DirChanged", "BufFilePost"}, {callback = _23_, group = group_22_})
    else
    end
  end
  if features.git then
    update_branch(api.nvim_get_current_buf())
  else
  end
  do
    local group_26_ = vim.api.nvim_create_augroup("config.statusline.redraw", {clear = true})
    local function _27_(ev)
      track_progress(ev.data)
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("LspProgress", {callback = _27_, group = group_26_})
    local function _28_(ev)
      forget_client(ev.data.client_id)
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("LspDetach", {callback = _28_, group = group_26_})
    vim.api.nvim_create_autocmd("User", {pattern = "MiniDiffUpdated", command = "redrawstatus", group = group_26_})
    local function _29_(ev)
      if api.nvim_tabpage_is_valid(ev.data.tab) then
        vim.t[ev.data.tab]["statusline_zoom"] = (ev.data.zoomed or nil)
      else
      end
      vim.cmd.redrawstatus()
      return nil
    end
    vim.api.nvim_create_autocmd("User", {pattern = "WindowZoom", callback = _29_, group = group_26_})
  end
  vim.g.qf_disable_statusline = 1
  vim.o.statusline = "%{%v:lua.require'config.statusline'.render()%}"
  return nil
end
statusline["build"] = build
statusline["render"] = render
statusline["setup"] = setup
return statusline
