local M = {}

local SUMMARY_MAX = 80

---@class AnnotateNote
---@field line integer
---@field symbol string
---@field summary string
---@field detail string
---@field scope? 'file'|'deep'
---@field stale? boolean
---@field end_line? integer

---@return fun(chunk: string): string[]
function M.splitter()
  local rest = ''
  return function(chunk)
    rest = rest .. chunk
    local lines = {}
    while true do
      local nl = rest:find('\n', 1, true)
      if not nl then
        break
      end
      lines[#lines + 1] = rest:sub(1, nl - 1)
      rest = rest:sub(nl + 1)
    end
    return lines
  end
end

---@param s string
---@return string
local function clamp(s)
  s = vim.trim(s)
  if vim.fn.strchars(s) <= SUMMARY_MAX then
    return s
  end
  return vim.fn.strcharpart(s, 0, SUMMARY_MAX - 1) .. '…'
end

---@param line string
---@return AnnotateNote|nil, 'skip'|'malformed'|nil
function M.parse_note(line)
  if vim.trim(line) == '' or vim.startswith(vim.trim(line), '```') then
    return nil, 'skip'
  end
  local ok, obj = pcall(vim.json.decode, line)
  if not ok or type(obj) ~= 'table' then
    return nil, 'malformed'
  end
  local n = obj.line
  if type(n) ~= 'number' or n < 0 or n ~= math.floor(n) then
    return nil, 'malformed'
  end
  if type(obj.symbol) ~= 'string' or type(obj.summary) ~= 'string' or type(obj.detail) ~= 'string' then
    return nil, 'malformed'
  end
  return { line = n, symbol = obj.symbol, summary = clamp(obj.summary), detail = obj.detail }
end

---@class AnnotateBackend
---@field argv fun(model: string, prompt: string): string[]
---@field parse fun(line: string): { text: string }|{ done: true }|{ error: string }|nil

---@type table<string, AnnotateBackend>
M.backends = {}

M.backends.claude = {
  argv = function(model, prompt)
    return {
      'claude', '-p', prompt, '--model', model, '--tools', '', '--strict-mcp-config',
      '--setting-sources', '', '--no-session-persistence', '--output-format', 'stream-json',
      '--verbose', '--include-partial-messages',
    }
  end,
  parse = function(line)
    local ok, ev = pcall(vim.json.decode, line)
    if not ok or type(ev) ~= 'table' then
      return nil
    end
    if ev.type == 'stream_event' then
      local e = ev.event
      if type(e) == 'table' and e.type == 'content_block_delta' then
        local d = e.delta
        if type(d) == 'table' and d.type == 'text_delta' and type(d.text) == 'string' then
          return { text = d.text }
        end
      end
    elseif ev.type == 'result' then
      if ev.is_error == true then
        return { error = tostring(ev.result) }
      elseif ev.is_error == false then
        return { done = true }
      end
    end
    return nil
  end,
}

return M
