-- Generated from fnl/config/annotate/cache.fnl by make fennel. Edit the Fennel source.
local uv = vim.uv
local prompt_version = 3
local function dir()
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "annotate")
end
local function content(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end
local function canonical(path)
  local real = uv.fs_realpath(path)
  local parent = vim.fs.dirname(path)
  if (real or not parent or (path == parent)) then
    return (real or path)
  else
    return vim.fs.joinpath(canonical(parent), vim.fs.basename(path))
  end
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
    local case_2_, case_3_ = pcall(vim.json.decode, text)
    if ((case_2_ == true) and (nil ~= case_3_)) then
      local entry = case_3_
      if (("table" == type(entry)) and (entry.version == 1) and ("table" == type(entry.notes)) and vim.islist(entry.notes)) then
        return entry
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
      uv.fs_unlink(tmp)
      return false
    end
  end
end
local function write(id, entry)
  local ok, data = pcall(vim.json.encode, entry)
  return (ok and pcall(vim.fn.mkdir, dir(), "p") and replace(path(id), data))
end
local function delete(id)
  uv.fs_unlink(path(id))
  return nil
end
return {PROMPT_VERSION = prompt_version, dir = dir, content = content, key = key, read = read, write = write, delete = delete}
