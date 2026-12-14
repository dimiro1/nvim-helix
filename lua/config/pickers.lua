-- Generated from fnl/config/pickers.fnl by make fennel. Edit the Fennel source.
local workspaces = require("config.worktrees")
local wt = require("config.worktrunk")
local api = vim.api
local prompts = {files = "Files> ", files_cwd = "Files (cwd)> ", buffers = "Buffers> ", jumps = "Jumps> ", changed_files = "Changed files> ", document_symbols = "Symbols> ", workspace_symbols = "Workspace symbols> ", diagnostics_buffer = "Diagnostics> ", diagnostics_workspace = "Workspace diagnostics> ", global_search = "Search> ", command_palette = "Commands> ", definitions = "Definitions> ", type_definitions = "Type definitions> ", implementations = "Implementations> ", references = "References> ", zoxide = "Zoxide> ", worktrees = "Worktrees> "}
local function path_contents(path)
  local stat = vim.uv.fs_stat(path)
  if not stat then
    return nil
  elseif (stat.type == "directory") then
    local case_1_, case_2_ = pcall(vim.fn.readdir, path)
    if ((case_1_ == true) and (nil ~= case_2_)) then
      local names = case_2_
      return vim.tbl_map(vim.fn.strtrans, names)
    else
      return nil
    end
  elseif ((stat.type == "file") and (stat.size <= (10 * 1024 * 1024))) then
    local case_4_, case_5_ = pcall(vim.fn.readfile, path)
    if ((case_4_ == true) and (nil ~= case_5_)) then
      local lines = case_5_
      local function _6_(_241)
        return string.find(_241, "\n", 1, true)
      end
      if not vim.iter(lines):any(_6_) then
        return lines, vim.filetype.match({filename = path})
      else
        return nil
      end
    else
      return nil
    end
  else
    return nil
  end
end
local function preview_buffer(contents)
  local buf = nil
  local function preview(item)
    local lines, ft = contents(item)
    if not lines then
      return {}
    else
      local filetype = (ft or "")
      if not (buf and api.nvim_buf_is_loaded(buf)) then
        buf = api.nvim_create_buf(false, true)
        vim.bo[buf]["bufhidden"] = "wipe"
      else
      end
      api.nvim_buf_set_lines(buf, 0, -1, false, lines)
      if (vim.bo[buf].filetype ~= filetype) then
        vim.treesitter.stop(buf)
        vim.bo[buf]["syntax"] = ""
        vim.bo[buf]["filetype"] = filetype
      else
      end
      return {buf = buf}
    end
  end
  local function close()
    if (buf and api.nvim_buf_is_valid(buf)) then
      api.nvim_buf_delete(buf, {force = true})
    else
    end
    buf = nil
    return nil
  end
  return preview, close
end
local function worktree_status(_14_)
  local added = _14_.added
  local deleted = _14_.deleted
  local ahead = _14_.ahead
  local behind = _14_.behind
  local base = _14_.base
  local parts = {}
  local diff = {}
  if ((added or 0) > 0) then
    table.insert(diff, ("+" .. added))
  else
  end
  if ((deleted or 0) > 0) then
    table.insert(diff, ("-" .. deleted))
  else
  end
  if (#diff > 0) then
    table.insert(parts, (table.concat(diff, " ") .. " uncommitted"))
  else
  end
  local branch = (base or "the default branch")
  local ahead_3f = ((ahead or 0) > 0)
  local behind_3f = ((behind or 0) > 0)
  if (ahead_3f and behind_3f) then
    table.insert(parts, (ahead .. " ahead, " .. behind .. " behind " .. branch))
  elseif ahead_3f then
    table.insert(parts, (ahead .. " ahead of " .. branch))
  elseif behind_3f then
    table.insert(parts, (behind .. " behind " .. branch))
  else
  end
  return table.concat(parts, " \194\183 ")
end
local function worktree_labels(entries, current)
  local widths = {0, 0}
  local rows
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, _19_ in ipairs(entries) do
      local branch = _19_.branch
      local head = _19_.head
      local path = _19_.path
      local val_28_
      do
        local row = {(branch or head or "detached"), vim.fn.fnamemodify(path, ":~")}
        for col, cell in ipairs(row) do
          widths[col] = math.max(widths[col], vim.fn.strdisplaywidth(cell))
        end
        val_28_ = row
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    rows = tbl_26_
  end
  local tbl_26_ = {}
  local i_27_ = 0
  for i, entry in ipairs(entries) do
    local val_28_
    do
      local row = rows[i]
      local status = worktree_status(entry)
      for col, cell in ipairs(row) do
        row[col] = (cell .. string.rep(" ", (widths[col] - vim.fn.strdisplaywidth(cell))))
      end
      if (current and (workspaces.canonical(entry.path) == current)) then
        table.insert(row, "(current)")
      else
      end
      if (status ~= "") then
        table.insert(row, status)
      else
      end
      val_28_ = vim.trim(table.concat(row, "  "))
    end
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
local function worktrees()
  local listed, err = wt.list(workspaces.workspace_cwd())
  local entries
  local function _24_(_241)
    return not _241.bare
  end
  entries = vim.tbl_filter(_24_, (listed or {}))
  if not listed then
    return vim.notify((err or "cannot list worktrees"), vim.log.levels.ERROR)
  elseif (0 == #entries) then
    return vim.notify("no git worktrees here", vim.log.levels.WARN)
  else
    local current = workspaces.canonical(workspaces.current_root())
    local labels = worktree_labels(entries, current)
    local items
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for i, entry in ipairs(entries) do
        local val_28_ = {path = entry.path, label = labels[i]}
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      items = tbl_26_
    end
    local function _26_(_241)
      return _241.label
    end
    local function _27_(item)
      if item then
        return workspaces.switch(item.path)
      else
        return nil
      end
    end
    return vim.ui.select(items, {kind = "worktree", prompt = prompts.worktrees, format_item = _26_}, _27_)
  end
end
local function pick(name, method, options)
  local opts = (options or {})
  opts.prompt = prompts[name]
  return require("fzf-lua")[method](opts)
end
local function _30_()
  return preview_buffer(path_contents)
end
local function _31_()
  return pick("files", "files", {cwd = workspaces.workspace_root(), hidden = true})
end
local function _32_()
  return pick("files_cwd", "files", {cwd = vim.uv.cwd(), hidden = true})
end
local function _33_()
  return pick("buffers", "buffers")
end
local function _34_()
  return pick("jumps", "jumps")
end
local function _35_()
  return pick("changed_files", "git_status", {cwd = workspaces.workspace_root()})
end
local function _36_()
  return pick("document_symbols", "lsp_document_symbols")
end
local function _37_()
  return pick("workspace_symbols", "lsp_live_workspace_symbols")
end
local function _38_()
  return pick("diagnostics_buffer", "diagnostics_document")
end
local function _39_()
  return pick("diagnostics_workspace", "diagnostics_workspace")
end
local function _40_()
  return pick("global_search", "live_grep", {cwd = workspaces.workspace_root()})
end
local function _41_()
  return pick("definitions", "lsp_definitions", {jump1 = true})
end
local function _42_()
  return pick("type_definitions", "lsp_typedefs", {jump1 = true})
end
local function _43_()
  return pick("implementations", "lsp_implementations", {jump1 = true})
end
local function _44_()
  return pick("references", "lsp_references", {jump1 = false})
end
local function _45_()
  return require("fzf-lua").resume()
end
local function _46_()
  return require("config.commands").pick()
end
local function _47_()
  return require("config.explorer").directories()
end
local function _48_()
  return require("config.explorer").explorer_buffer_dir()
end
local function _49_()
  return require("config.zoxide").pick()
end
return {PROMPTS = prompts, preview_buffer = preview_buffer, path_preview = _30_, worktree_status = worktree_status, worktree_labels = worktree_labels, worktrees = worktrees, files = _31_, files_cwd = _32_, buffers = _33_, jumps = _34_, changed_files = _35_, document_symbols = _36_, workspace_symbols = _37_, diagnostics_buffer = _38_, diagnostics_workspace = _39_, global_search = _40_, definitions = _41_, type_definitions = _42_, implementations = _43_, references = _44_, resume = _45_, command_palette = _46_, directories = _47_, explorer_buffer_dir = _48_, zoxide = _49_}
