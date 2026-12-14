-- Generated from fnl/config/pickers.fnl by make fennel. Edit the Fennel source.
local workspaces = require("config.worktrees")
local ui = require("config.picker_ui")
local prompts = ui.PROMPTS
local function worktree_status(_1_)
  local added = _1_.added
  local deleted = _1_.deleted
  local ahead = _1_.ahead
  local behind = _1_.behind
  local base = _1_.base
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
    for _, _6_ in ipairs(entries) do
      local branch = _6_.branch
      local head = _6_.head
      local path = _6_.path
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
  local wt = require("config.worktrunk")
  local listed, err = wt.list(workspaces.workspace_cwd())
  local entries
  local function _11_(_241)
    return not _241.bare
  end
  entries = vim.tbl_filter(_11_, (listed or {}))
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
    local function _13_(_241)
      return _241.label
    end
    local function _14_(item)
      if item then
        return workspaces.switch(item.path)
      else
        return nil
      end
    end
    return vim.ui.select(items, {kind = "worktree", prompt = prompts.worktrees, format_item = _13_}, _14_)
  end
end
local function pick(name, method, options)
  local opts = (options or {})
  opts.prompt = prompts[name]
  return require("fzf-lua")[method](opts)
end
local function files()
  return pick("files", "files", {cwd = workspaces.workspace_root(), hidden = true})
end
local function setup()
  if (nil == workspaces.on_first_visit) then
    workspaces.on_first_visit = files
    return nil
  else
    return nil
  end
end
local function _18_()
  return pick("files_cwd", "files", {cwd = vim.uv.cwd(), hidden = true})
end
local function _19_()
  return pick("buffers", "buffers")
end
local function _20_()
  return pick("jumps", "jumps")
end
local function _21_()
  return pick("changed_files", "git_status", {cwd = workspaces.workspace_root()})
end
local function _22_()
  return pick("document_symbols", "lsp_document_symbols")
end
local function _23_()
  return pick("workspace_symbols", "lsp_live_workspace_symbols")
end
local function _24_()
  return pick("diagnostics_buffer", "diagnostics_document")
end
local function _25_()
  return pick("diagnostics_workspace", "diagnostics_workspace")
end
local function _26_()
  return pick("global_search", "live_grep", {cwd = workspaces.workspace_root()})
end
local function _27_()
  return pick("definitions", "lsp_definitions", {jump1 = true})
end
local function _28_()
  return pick("type_definitions", "lsp_typedefs", {jump1 = true})
end
local function _29_()
  return pick("implementations", "lsp_implementations", {jump1 = true})
end
local function _30_()
  return pick("references", "lsp_references", {jump1 = false})
end
local function _31_()
  return require("fzf-lua").resume()
end
local function _32_()
  return require("config.commands").pick()
end
local function _33_()
  return require("config.explorer").directories()
end
local function _34_()
  return require("config.explorer").explorer_buffer_dir()
end
local function _35_()
  return require("config.zoxide").pick()
end
return {setup = setup, files = files, PROMPTS = prompts, preview_buffer = ui.preview_buffer, path_preview = ui.path_preview, worktree_status = worktree_status, worktree_labels = worktree_labels, worktrees = worktrees, files_cwd = _18_, buffers = _19_, jumps = _20_, changed_files = _21_, document_symbols = _22_, workspace_symbols = _23_, diagnostics_buffer = _24_, diagnostics_workspace = _25_, global_search = _26_, definitions = _27_, type_definitions = _28_, implementations = _29_, references = _30_, resume = _31_, command_palette = _32_, directories = _33_, explorer_buffer_dir = _34_, zoxide = _35_}
