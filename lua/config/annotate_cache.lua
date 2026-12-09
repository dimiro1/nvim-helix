local M = {}

M.PROMPT_VERSION = 2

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

---@param path string
---@return string
local function canonical(path)
  local real = vim.uv.fs_realpath(path)
  local parent = vim.fs.dirname(path)
  if real or not parent or parent == path then
    return real or path
  end
  -- New files and their parent directories may not exist until the first save.
  return vim.fs.joinpath(canonical(parent), vim.fs.basename(path))
end

---@param bufnr integer
---@param backend string
---@param model string
---@return string
function M.key(bufnr, backend, model)
  local name = vim.api.nvim_buf_get_name(bufnr)
  local root = vim.fs.root(name, '.git') or vim.fs.dirname(name)
  local identity = { M.PROMPT_VERSION, backend, model, canonical(root), canonical(name), M.content(bufnr) }
  return vim.fn.sha256(table.concat(identity, '\0'))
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
---@return boolean
function M.write(key, entry)
  vim.fn.mkdir(M.dir(), 'p')
  local final = path(key)
  local data = vim.json.encode(entry)
  local fd, tmp = vim.uv.fs_mkstemp(final .. '.XXXXXX')
  if not fd or not tmp then
    return false
  end
  local written = vim.uv.fs_write(fd, data, 0)
  local closed = vim.uv.fs_close(fd)
  if written == #data and closed and vim.uv.fs_rename(tmp, final) then
    return true
  end
  vim.uv.fs_unlink(tmp)
  return false
end

---@param key string
function M.delete(key)
  vim.uv.fs_unlink(path(key))
end

return M
