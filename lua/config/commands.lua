-- Generated from fnl/config/commands.fnl by make fennel. Edit the Fennel source.
local pickers = require("config.pickers")
local api = vim.api
local help_cache = {}
local index = nil
local function extract_help(lines, tag)
  local anchor = ("*" .. tag .. "*")
  local out = {}
  local found_3f = false
  local done_3f = false
  for _, line in ipairs(lines) do
    if (done_3f or (#out >= 25)) then break end
    if (found_3f or line:find(anchor, 1, true)) then
      found_3f = true
      local text = string.gsub(string.gsub(line, "%*[^*%s]-%*", ""), "%s+$", "")
      local last = out[#out]
      if (text == "") then
        if (last == "") then
          done_3f = true
        elseif last then
          table.insert(out, "")
        else
        end
      elseif (last and text:match("^[%-=][%-=][%-=]")) then
        done_3f = true
      else
        table.insert(out, text)
      end
    else
    end
  end
  if ("" == out[#out]) then
    table.remove(out)
  else
  end
  if (#out > 0) then
    return out
  else
    return nil
  end
end
local function tag_index()
  if not index then
    local files = {}
    for _, path in ipairs(api.nvim_get_runtime_file("doc/tags", true)) do
      local dir = vim.fn.fnamemodify(path, ":h")
      for _0, line in ipairs(vim.fn.readfile(path)) do
        local tag, file = line:match("^([^\t]+)\t([^\t]+)\t")
        if (tag and not files[tag]) then
          files[tag] = vim.fs.joinpath(dir, file)
        else
        end
      end
    end
    index = files
  else
  end
  return index
end
local function help_text(name)
  if (nil == help_cache[name]) then
    local tag = (":" .. name)
    local file = tag_index()[tag]
    local lines
    if file then
      local case_8_, case_9_ = pcall(vim.fn.readfile, file)
      if ((case_8_ == true) and (nil ~= case_9_)) then
        local content = case_9_
        lines = extract_help(content, tag)
      else
        lines = nil
      end
    else
      lines = nil
    end
    help_cache[name] = (lines or false)
  else
  end
  return (help_cache[name] or nil)
end
local function docs(name, definition)
  return (help_text(name) or (definition and vim.split(definition, "\n")) or {})
end
local function normalize(dicts, names)
  local seen = {}
  local items = {}
  local function add(name, definition)
    if ((name ~= "") and not seen[name]) then
      seen[name] = true
      return table.insert(items, {kind = "command", name = name, cmd_name = name, definition = definition})
    else
      return nil
    end
  end
  for _, dict in ipairs((dicts or {})) do
    for name, spec in pairs(dict) do
      if ("table" == type(spec)) then
        local function _14_()
          if (spec.desc and (spec.desc ~= "")) then
            return spec.desc
          else
            return spec.definition
          end
        end
        add(name, _14_())
      else
      end
    end
  end
  for _, name in ipairs((names or {})) do
    add(name, nil)
  end
  return items
end
local function list()
  return normalize({api.nvim_get_commands({}), api.nvim_buf_get_commands(0, {})}, vim.fn.getcompletion("", "command"))
end
local function prefill(name)
  vim.cmd("stopinsert")
  return vim.fn.feedkeys((":" .. name), "nt")
end
local palette = {list = list, prefill = prefill, docs = docs, normalize = normalize, extract_help = extract_help, help_text = help_text}
local function pick()
  local items = palette.list()
  local function _16_(_241, _242)
    return (_241.name < _242.name)
  end
  table.sort(items, _16_)
  local preview, close_preview
  local function _18_(_17_)
    local name = _17_.name
    local definition = _17_.definition
    return docs(name, definition), "help"
  end
  preview, close_preview = pickers.preview_buffer(_18_)
  local function _19_(_241)
    return _241.name
  end
  local function _20_(item)
    close_preview()
    if item then
      return palette.prefill(item.name)
    else
      return nil
    end
  end
  return vim.ui.select(items, {kind = "command", prompt = pickers.PROMPTS.command_palette, format_item = _19_, preview_item = preview}, _20_)
end
palette["pick"] = pick
return palette
