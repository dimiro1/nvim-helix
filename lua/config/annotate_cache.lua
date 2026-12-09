local M = {}

M.PROMPT_VERSION = 1

---@class AnnotateCacheEntry
---@field version 1
---@field file_done boolean
---@field notes AnnotateNote[]

---@return string
function M.dir()
  return vim.fn.stdpath('cache') .. '/annotate'
end

---@param bufnr integer
---@return string
function M.content(bufnr)
  return table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), '\n')
end

---@param model string
---@param content string
---@return string
function M.key(model, content)
  return vim.fn.sha256(M.PROMPT_VERSION .. '\0' .. model .. '\0' .. content)
end

---@param key string
---@return string
local function path(key)
  return M.dir() .. '/' .. key .. '.json'
end

---@param key string
---@return AnnotateCacheEntry|nil
function M.read(key)
  local fd = io.open(path(key), 'r')
  if not fd then
    return nil
  end
  local text = fd:read('*a')
  fd:close()
  local ok, entry = pcall(vim.json.decode, text)
  if not ok or type(entry) ~= 'table' or entry.version ~= 1 or type(entry.notes) ~= 'table' then
    return nil
  end
  return entry
end

---@param key string
---@param entry AnnotateCacheEntry
function M.write(key, entry)
  vim.fn.mkdir(M.dir(), 'p')
  local final = path(key)
  local tmp = final .. '.tmp'
  local fd = assert(io.open(tmp, 'w'))
  fd:write(vim.json.encode(entry))
  fd:close()
  assert(vim.uv.fs_rename(tmp, final))
end

---@param key string
function M.delete(key)
  vim.uv.fs_unlink(path(key))
end

return M
