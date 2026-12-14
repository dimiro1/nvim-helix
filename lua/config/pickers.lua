-- Generated from fnl/config/pickers.fnl by make fennel. Edit the Fennel source.
local ui = require("config.picker_ui")
local prompts = vim.deepcopy(ui.PROMPTS)
local function delegate(module, method)
  local function _1_(...)
    return require(module)[method](...)
  end
  return _1_
end
local pickers = {PROMPTS = prompts, preview_buffer = ui.preview_buffer, path_preview = ui.path_preview, worktree_status = delegate("config.worktree_picker", "status"), worktree_labels = delegate("config.worktree_picker", "labels"), worktrees = delegate("config.worktree_picker", "pick"), command_palette = delegate("config.commands", "pick"), directories = delegate("config.explorer", "directories"), explorer_buffer_dir = delegate("config.explorer", "explorer_buffer_dir"), zoxide = delegate("config.zoxide", "pick"), resume = delegate("fzf-lua", "resume")}
local workspace_root = delegate("config.worktrees", "workspace_root")
local function fzf(name, label, method, options)
  assert(not ((name == "setup") or pickers[name] or prompts[name]), ("Duplicate picker " .. name))
  assert(((options == nil) or (type(options) == "function")), ("Expected an options function for " .. name))
  prompts[name] = (label .. "> ")
  local function open()
    local opts
    if options then
      opts = options()
    else
      opts = {}
    end
    opts.prompt = prompts[name]
    return require("fzf-lua")[method](opts)
  end
  pickers[name] = open
  return open
end
local first_visit
local function _3_()
  return {cwd = workspace_root(), hidden = true}
end
first_visit = fzf("files", "Files", "files", _3_)
local function _4_()
  return {cwd = vim.uv.cwd(), hidden = true}
end
fzf("files_cwd", "Files (cwd)", "files", _4_)
fzf("buffers", "Buffers", "buffers")
fzf("jumps", "Jumps", "jumps")
local function _5_()
  return {cwd = workspace_root()}
end
fzf("changed_files", "Changed files", "git_status", _5_)
local function _6_()
  return {cwd = workspace_root()}
end
fzf("global_search", "Search", "live_grep", _6_)
fzf("document_symbols", "Symbols", "lsp_document_symbols")
fzf("workspace_symbols", "Workspace symbols", "lsp_live_workspace_symbols")
fzf("diagnostics_buffer", "Diagnostics", "diagnostics_document")
fzf("diagnostics_workspace", "Workspace diagnostics", "diagnostics_workspace")
local function _7_()
  return {jump1 = true}
end
fzf("definitions", "Definitions", "lsp_definitions", _7_)
local function _8_()
  return {jump1 = true}
end
fzf("type_definitions", "Type definitions", "lsp_typedefs", _8_)
local function _9_()
  return {jump1 = true}
end
fzf("implementations", "Implementations", "lsp_implementations", _9_)
local function _10_()
  return {jump1 = false}
end
fzf("references", "References", "lsp_references", _10_)
pickers.setup = function()
  local workspaces = require("config.worktrees")
  if (nil == workspaces.on_first_visit) then
    workspaces.on_first_visit = first_visit
    return nil
  else
    return nil
  end
end
return pickers
