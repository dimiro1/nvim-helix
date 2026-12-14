-- Generated from fnl/config/annotate/cache.fnl by make fennel. Edit the Fennel source.
local uv = vim.uv
local log = require("config.annotate.log")
local _local_1_ = require("config.annotate.path")
local canonical = _local_1_.canonical
local prompt_version = require("config.annotate.prompt").version
local function dir()
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "annotate")
end
local function content(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end
local function key(buf, backend, model)
  local file = vim.api.nvim_buf_get_name(buf)
  local root = (vim.fs.root(file, ".git") or vim.fs.dirname(file))
  local identity = {prompt_version, backend, model, canonical(root), canonical(file), content(buf)}
  return vim.fn.sha256(table.concat(identity, "\0"))
end
local function path(id)
  return vim.fs.joinpath(dir(), (id .. ".json"))
end
local function read(id)
  local file = io.open(path(id), "r")
  if file then
    local text = file:read("*a")
    file:close()
    local ok, entry = pcall(vim.json.decode, text)
    if (ok and ("table" == type(entry)) and (entry.version == 1) and ("table" == type(entry.notes)) and vim.islist(entry.notes)) then
      return entry
    else
      local function _2_()
        if not text then
          return "could not read annotation cache file"
        elseif ok then
          return "invalid annotation cache entry"
        else
          return "invalid annotation cache JSON"
        end
      end
      log.warn(_2_())
      return nil
    end
  else
    return nil
  end
end
local function unlink(file)
  local ok, _, code = uv.fs_unlink(file)
  if (not ok and (code ~= "ENOENT")) then
    log.warn("could not remove annotation cache file", {code = code})
  else
  end
  return nil
end
local function replace(final, data)
  local fd, tmp = uv.fs_mkstemp((final .. ".XXXXXX"))
  if not (fd and tmp) then
    return false
  else
    local written = uv.fs_write(fd, data, 0)
    local closed = uv.fs_close(fd)
    if ((written == #data) and closed and uv.fs_rename(tmp, final)) then
      return true
    else
      unlink(tmp)
      return false
    end
  end
end
local function write(id, entry)
  local ok, data = pcall(vim.json.encode, entry)
  return (ok and pcall(vim.fn.mkdir, dir(), "p") and replace(path(id), data))
end
local function delete(id)
  unlink(path(id))
  return nil
end
return {PROMPT_VERSION = prompt_version, dir = dir, content = content, key = key, read = read, write = write, delete = delete}
