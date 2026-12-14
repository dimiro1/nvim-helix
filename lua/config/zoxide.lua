-- Generated from fnl/config/zoxide.fnl by make fennel. Edit the Fennel source.
local log = vim.log.new({name = "zoxide"})
local function available_3f()
  return (1 == vim.fn.executable("zoxide"))
end
local function missing()
  return vim.notify("zoxide not found on PATH", vim.log.levels.ERROR)
end
local function track(dir)
  local ok = pcall(vim.fn.system, {"zoxide", "add", dir})
  local code = vim.v.shell_error
  if not ok then
    log.warn("could not start zoxide add")
  elseif (code ~= 0) then
    log.warn("zoxide add failed", {code = code})
  else
  end
  return nil
end
local function cd(dir)
  local ok = pcall(vim.cmd.cd, {args = {dir}, magic = {bar = false, file = false}})
  if ok then
    vim.notify(vim.fn.fnamemodify(dir, ":~"))
  else
    vim.notify(("zoxide could not change directory to " .. dir), vim.log.levels.WARN)
  end
  return ok
end
local function query(words)
  local dirs = vim.fn.systemlist(vim.list_extend({"zoxide", "query"}, words))
  if ((0 == vim.v.shell_error) and (#dirs > 0) and ("" ~= dirs[1])) then
    return dirs
  else
    return nil
  end
end
local function jump(words)
  if not available_3f() then
    return missing()
  else
    local dirs = query(words)
    if dirs then
      return cd(dirs[1])
    else
      return vim.notify(("zoxide: no match for " .. table.concat(words, " ")), vim.log.levels.WARN)
    end
  end
end
local function top()
  if available_3f() then
    local dirs = query({})
    return (dirs and dirs[1])
  else
    return nil
  end
end
local function start_in_top()
  local dir = (vim.g.neovide and (0 == vim.fn.argc()) and top())
  if dir then
    return cd(dir)
  else
    return false
  end
end
local function label(dir)
  local path = vim.fn.fnamemodify(dir, ":~")
  local parent = vim.fs.dirname(path)
  if ((parent == ".") or (parent == path)) then
    return path
  else
    return (vim.fs.basename(path) .. "  " .. parent)
  end
end
local function select_directory(dirs)
  local ui = require("config.picker_ui")
  return ui.select_with_preview(dirs, {kind = "zoxide", prompt = ui.PROMPTS.zoxide, format_item = label, contents = ui.path_contents}, cd)
end
local function pick()
  if not available_3f() then
    return missing()
  else
    local dirs = query({"--list"})
    if dirs then
      return select_directory(dirs)
    else
      return vim.notify("zoxide: no recent directories", vim.log.levels.WARN)
    end
  end
end
local Z
do
  local run_12_
  local function _14_(raw_11_)
    local words = raw_11_
    if (0 == #words) then
      return pick()
    else
      return jump(words)
    end
  end
  run_12_ = _14_
  local function _16_()
    local function _17_(cmd_13_)
      run_12_(cmd_13_.fargs)
      return nil
    end
    return vim.api.nvim_create_user_command("Z", _17_, {desc = "Jump to a recent directory (zoxide)", nargs = "*"})
  end
  Z = {run = run_12_, setup = _16_}
end
local function setup()
  Z.setup()
  local group_18_ = vim.api.nvim_create_augroup("config.zoxide", {clear = true})
  local function _19_()
    start_in_top()
    return nil
  end
  vim.api.nvim_create_autocmd("VimEnter", {callback = _19_, group = group_18_})
  if available_3f() then
    local function _20_()
      track(vim.v.event.cwd)
      return nil
    end
    vim.api.nvim_create_autocmd("DirChanged", {callback = _20_, group = group_18_})
  else
  end
  return nil
end
return {setup = setup, pick = pick, jump = jump, top = top, start_in_top = start_in_top}
