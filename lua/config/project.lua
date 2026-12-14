-- Generated from fnl/config/project.fnl by make fennel. Edit the Fennel source.
local function buffer_dir(handle)
  local buf = (handle or 0)
  local name = vim.api.nvim_buf_get_name(buf)
  if (name == "") then
    return assert(vim.uv.cwd())
  elseif (vim.bo[buf].filetype == "directory") then
    return vim.fs.normalize(name, {plain = true})
  else
    return vim.fs.dirname(name)
  end
end
local function root()
  local dir = buffer_dir()
  return (vim.fs.root(dir, ".git") or ((vim.bo.filetype == "directory") and dir) or assert(vim.uv.cwd()))
end
return {buffer_dir = buffer_dir, root = root}
