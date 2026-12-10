-- Command documentation and the command palette (Space ?). Shared by the
-- palette and the Everything picker's command rows so both surface the same
-- docs: a command's :help entry when it has one, else its definition. Help is
-- resolved lazily (only for the previewed command) and cached.
local M = {}

M._help_cache = {} -- { [name] = lines | false }
-- M._tag_index is built once on first help lookup: { [':cmd'] = doc file }

-- Drop *tag* anchors and trailing whitespace; |links| stay as readable text.
local function strip_tags(line)
  return (line:gsub('%*[^*%s]-%*', ''):gsub('%s+$', ''))
end

-- The help block documenting `tag` (e.g. ':restart') from a doc file's `lines`:
-- start at the *tag* anchor, skip the leading anchor/error-tag lines, then take
-- prose until a double blank or a line cap so a sprawling entry can't flood the
-- pane.
function M.extract_help(lines, tag)
  local anchor = '*' .. tag .. '*'
  local start
  for i, line in ipairs(lines) do
    if line:find(anchor, 1, true) then
      start = i
      break
    end
  end
  if not start then
    return nil
  end
  local out, blanks, seen = {}, 0, false
  for i = start, #lines do
    local stripped = strip_tags(lines[i])
    if stripped:match('^%s*$') then
      if seen then
        blanks = blanks + 1
        if blanks >= 2 then
          break
        end
        out[#out + 1] = ''
      end
    elseif seen and stripped:match('^[%-=][%-=][%-=]') then
      -- a section rule (---- or ====) ends the entry
      break
    else
      seen = true
      blanks = 0
      out[#out + 1] = stripped
      if #out >= 25 then
        break
      end
    end
  end
  while #out > 0 and out[#out] == '' do
    out[#out] = nil
  end
  return #out > 0 and out or nil
end

-- Map every help tag to its doc file, once. doc/tags lines are `tag\tfile\tcmd`.
local function tag_index()
  if M._tag_index then
    return M._tag_index
  end
  local index = {}
  for _, tagsfile in ipairs(vim.api.nvim_get_runtime_file('doc/tags', true)) do
    local dir = vim.fn.fnamemodify(tagsfile, ':h')
    for _, line in ipairs(vim.fn.readfile(tagsfile)) do
      local tag, file = line:match('^([^\t]+)\t([^\t]+)\t')
      if tag and not index[tag] then
        index[tag] = dir .. '/' .. file
      end
    end
  end
  M._tag_index = index
  return index
end

-- The :help text for a command name, or nil when it isn't documented. Cached.
function M.help_text(name)
  local cached = M._help_cache[name]
  if cached ~= nil then
    return cached or nil
  end
  local lines
  local docfile = tag_index()[':' .. name]
  if docfile then
    local ok, content = pcall(vim.fn.readfile, docfile)
    if ok then
      lines = M.extract_help(content, ':' .. name)
    end
  end
  M._help_cache[name] = lines or false
  return lines
end

-- Documentation lines for a command: its :help entry, else its definition
-- (the desc for Lua user commands), else empty.
function M.docs(name, definition)
  return M.help_text(name) or (definition and vim.split(definition, '\n')) or {}
end

-- Command records from command dictionaries (nvim_get_commands shape) followed
-- by bare command names (completion output). First occurrence wins, so a
-- defined command keeps its definition over a bare built-in of the same name.
function M.normalize(dicts, names)
  local out, seen = {}, {}
  local function add(name, definition)
    if name == '' or seen[name] then
      return
    end
    seen[name] = true
    out[#out + 1] = { kind = 'command', name = name, cmd_name = name, definition = definition }
  end
  for _, dict in ipairs(dicts or {}) do
    for name, def in pairs(dict) do
      if type(def) == 'table' then
        add(name, def.definition)
      end
    end
  end
  for _, name in ipairs(names or {}) do
    add(name, nil)
  end
  return out
end

-- Every command as a record: user, buffer-local, then built-in names.
function M.list()
  return M.normalize(
    { vim.api.nvim_get_commands({}), vim.api.nvim_buf_get_commands(0, {}) },
    vim.fn.getcompletion('', 'command')
  )
end

-- The previewer entry showing a command's docs.
function M.preview_entry(name, definition)
  return { title = ' ' .. name .. ' ', filetype = 'help', content = M.docs(name, definition) }
end

-- Put `:name` on the cmdline without running it, so an argument-taking
-- command can be finished by hand.
function M.prefill(name)
  vim.cmd('stopinsert')
  vim.fn.feedkeys(':' .. name, 'nt')
end

-- Command palette (Space ?): a name list with a docs preview; Enter prefills
-- the cmdline.
function M.pick()
  local items = M.list()
  table.sort(items, function(a, b) return a.name < b.name end)
  local preview
  vim.ui.select(items, {
    kind = 'command',
    prompt = require('config.pickers').PROMPTS.command_palette,
    format_item = function(item) return item.name end,
    preview_item = function(item)
      if not preview or not vim.api.nvim_buf_is_valid(preview) then
        preview = vim.api.nvim_create_buf(false, true)
        vim.bo[preview].filetype = 'help'
      end
      vim.api.nvim_buf_set_lines(preview, 0, -1, false, M.docs(item.name, item.definition))
      return { buf = preview }
    end,
  }, function(item)
    if preview and vim.api.nvim_buf_is_valid(preview) then
      vim.api.nvim_buf_delete(preview, { force = true })
    end
    if item then M.prefill(item.name) end
  end)
end

return M
