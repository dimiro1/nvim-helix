-- Generated from fnl/config/explorer.fnl by make fennel. Edit the Fennel source.
local async = require("config.async")
local scan = nil
local function directory_entries(root)
  local function _1_()
    local files = async.checked({"rg", "--files", "--hidden", "-g", "!.git", "-0"}, {cwd = root}, 1)
    local dirs = {}
    for path in vim.gsplit(files.stdout, "\0", {plain = true, trimempty = true}) do
      dirs[vim.fs.dirname(path)] = true
    end
    local tmp_9_ = vim.tbl_keys(dirs)
    table.sort(tmp_9_)
    return tmp_9_
  end
  return vim.async.run("directory-entries", _1_)
end
local function dir_entries(dir)
  local git = require("config.git")
  local names
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for name in vim.fs.dir(dir) do
      local val_28_
      if (name ~= ".git") then
        val_28_ = name
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    names = tbl_26_
  end
  local ignored = git.ignored(dir, names)
  local dirs = {}
  local files = {}
  for _, name in ipairs(names) do
    if not ignored[name] then
      if (1 == vim.fn.isdirectory(vim.fs.joinpath(dir, name))) then
        table.insert(dirs, (name .. "/"))
      else
        table.insert(files, name)
      end
    else
    end
  end
  table.sort(dirs)
  table.sort(files)
  local tmp_9_ = {"../"}
  vim.list_extend(tmp_9_, dirs)
  vim.list_extend(tmp_9_, files)
  return tmp_9_
end
local function edit(path)
  return vim.cmd.edit({args = {path}, magic = {bar = false, file = false}})
end
local function browse(path)
  local dir = vim.fs.normalize(path, {plain = true})
  local ui = require("config.picker_ui")
  local preview, close_preview = ui.path_preview()
  local function _6_(_241)
    return preview(vim.fs.joinpath(dir, _241))
  end
  local function _7_(entry)
    close_preview()
    if entry then
      local target = vim.fs.joinpath(dir, entry)
      if vim.endswith(entry, "/") then
        return browse(target)
      else
        return edit(target)
      end
    else
      return nil
    end
  end
  return vim.ui.select(dir_entries(dir), {kind = "explorer", prompt = (vim.fn.fnamemodify(dir, ":~") .. "/"), format_item = vim.fn.strtrans, preview_item = _6_}, _7_)
end
local function pick_directory(root, entries)
  local function _10_(dir)
    if dir then
      return browse(vim.fs.joinpath(root, dir))
    else
      return nil
    end
  end
  return vim.ui.select(entries, {kind = "directories", prompt = (vim.fn.fnamemodify(root, ":~") .. "/**/"), format_item = vim.fn.strtrans}, _10_)
end
local explorer = {directory_entries = directory_entries, dir_entries = dir_entries, explorer = browse}
local function directories()
  local workspaces = require("config.worktrees")
  local root = workspaces.workspace_root()
  local win = vim.api.nvim_get_current_win()
  local previous = scan
  local task = explorer.directory_entries(root)
  scan = task
  if previous then
    previous:close()
  else
  end
  local function _13_(err, entries)
    if (scan == task) then
      scan = nil
      if ((win == vim.api.nvim_get_current_win()) and (root == workspaces.workspace_root())) then
        if err then
          return vim.notify(tostring(err), vim.log.levels.ERROR)
        elseif (#entries > 0) then
          return pick_directory(root, entries)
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
  task:on_complete(_13_)
  return task
end
local function explorer_buffer_dir()
  local workspaces = require("config.worktrees")
  return browse(workspaces.buffer_dir())
end
local function browse_workspace()
  local workspaces = require("config.worktrees")
  return edit(workspaces.workspace_root())
end
explorer["directories"] = directories
explorer["explorer_buffer_dir"] = explorer_buffer_dir
explorer["browse_workspace"] = browse_workspace
return explorer
