-- Generated from fnl/config/worktree_picker.fnl by make fennel. Edit the Fennel source.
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
local function current_3f(path, root)
  if root then
    local normalized = vim.fs.normalize(path)
    return (root == (vim.uv.fs_realpath(normalized) or normalized))
  else
    return nil
  end
end
local function worktree_labels(entries, current)
  local widths = {0, 0}
  local rows
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, _7_ in ipairs(entries) do
      local branch = _7_.branch
      local head = _7_.head
      local path = _7_.path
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
      if current_3f(entry.path, current) then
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
local function pick()
  local workspaces = require("config.worktrees")
  local wt = require("config.worktrunk")
  local listed, err = wt.list(workspaces.workspace_cwd())
  local entries
  local function _12_(_241)
    return not _241.bare
  end
  entries = vim.tbl_filter(_12_, (listed or {}))
  if not listed then
    return vim.notify((err or "cannot list worktrees"), vim.log.levels.ERROR)
  elseif (0 == #entries) then
    return vim.notify("no git worktrees here", vim.log.levels.WARN)
  else
    local ui = require("config.picker_ui")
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
    local function _14_(_241)
      return _241.label
    end
    local function _15_(item)
      if item then
        return workspaces.switch(item.path)
      else
        return nil
      end
    end
    return vim.ui.select(items, {kind = "worktree", prompt = ui.PROMPTS.worktrees, format_item = _14_}, _15_)
  end
end
return {status = worktree_status, labels = worktree_labels, pick = pick}
