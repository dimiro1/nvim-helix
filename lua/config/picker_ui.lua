-- Generated from fnl/config/picker_ui.fnl by make fennel. Edit the Fennel source.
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
local function select_with_preview(items, _14_, accept)
  local kind = _14_.kind
  local prompt = _14_.prompt
  local format_item = _14_.format_item
  local contents = _14_.contents
  local preview, close = preview_buffer(contents)
  local opts = {kind = kind, prompt = prompt, format_item = format_item, preview_item = preview}
  local function choose(item, index)
    close()
    if (item ~= nil) then
      return accept(item, index)
    else
      return nil
    end
  end
  local ok, err = pcall(vim.ui.select, items, opts, choose)
  if not ok then
    close()
    return error(err, 0)
  else
    return nil
  end
end
local function _17_()
  return preview_buffer(path_contents)
end
return {PROMPTS = prompts, select_with_preview = select_with_preview, path_contents = path_contents, preview_buffer = preview_buffer, path_preview = _17_}
