-- Generated from fnl/config/annotate/path.fnl by make fennel. Edit the Fennel source.
local function canonical(path)
  local real = vim.uv.fs_realpath(path)
  local parent = vim.fs.dirname(path)
  if (real or not parent or (path == parent)) then
    return (real or path)
  else
    return vim.fs.joinpath(canonical(parent), vim.fs.basename(path))
  end
end
return {canonical = canonical}
