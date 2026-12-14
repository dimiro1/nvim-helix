-- Generated from fnl/config/pickers.fnl by make fennel. Edit the Fennel source.
local workspaces = require("config.worktrees")
local ui = require("config.picker_ui")
local worktree_picker = require("config.worktree_picker")
local prompts = ui.PROMPTS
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
local function _2_()
  return pick("files_cwd", "files", {cwd = vim.uv.cwd(), hidden = true})
end
local function _3_()
  return pick("buffers", "buffers")
end
local function _4_()
  return pick("jumps", "jumps")
end
local function _5_()
  return pick("changed_files", "git_status", {cwd = workspaces.workspace_root()})
end
local function _6_()
  return pick("document_symbols", "lsp_document_symbols")
end
local function _7_()
  return pick("workspace_symbols", "lsp_live_workspace_symbols")
end
local function _8_()
  return pick("diagnostics_buffer", "diagnostics_document")
end
local function _9_()
  return pick("diagnostics_workspace", "diagnostics_workspace")
end
local function _10_()
  return pick("global_search", "live_grep", {cwd = workspaces.workspace_root()})
end
local function _11_()
  return pick("definitions", "lsp_definitions", {jump1 = true})
end
local function _12_()
  return pick("type_definitions", "lsp_typedefs", {jump1 = true})
end
local function _13_()
  return pick("implementations", "lsp_implementations", {jump1 = true})
end
local function _14_()
  return pick("references", "lsp_references", {jump1 = false})
end
local function _15_()
  return require("fzf-lua").resume()
end
local function _16_()
  return require("config.commands").pick()
end
local function _17_()
  return require("config.explorer").directories()
end
local function _18_()
  return require("config.explorer").explorer_buffer_dir()
end
local function _19_()
  return require("config.zoxide").pick()
end
return {setup = setup, files = files, PROMPTS = prompts, preview_buffer = ui.preview_buffer, path_preview = ui.path_preview, worktree_status = worktree_picker.status, worktree_labels = worktree_picker.labels, worktrees = worktree_picker.pick, files_cwd = _2_, buffers = _3_, jumps = _4_, changed_files = _5_, document_symbols = _6_, workspace_symbols = _7_, diagnostics_buffer = _8_, diagnostics_workspace = _9_, global_search = _10_, definitions = _11_, type_definitions = _12_, implementations = _13_, references = _14_, resume = _15_, command_palette = _16_, directories = _17_, explorer_buffer_dir = _18_, zoxide = _19_}
