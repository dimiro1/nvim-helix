-- Generated from fnl/config/annotate/documents.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local _local_1_ = require("config.annotate.path")
local canonical = _local_1_.canonical
local borrowed = {}
local function attached_3f(client, file)
  local target = canonical(file)
  local found = false
  for buf in pairs(client.attached_buffers) do
    found = (found or (api.nvim_buf_is_valid(buf) and (target == canonical(api.nvim_buf_get_name(buf)))))
  end
  return found
end
local function read_lines(file)
  local buf = vim.fn.bufnr(file)
  if ((buf ~= -1) and api.nvim_buf_is_loaded(buf)) then
    return api.nvim_buf_get_lines(buf, 0, -1, false)
  else
    local case_2_, case_3_ = pcall(vim.fn.readfile, file)
    if ((case_2_ == true) and (nil ~= case_3_)) then
      local lines = case_3_
      return lines
    else
      local _ = case_2_
      return {}
    end
  end
end
local function borrow(client, uri, lines)
  local counts = (borrowed[client.id] or {})
  local count = counts[uri]
  local file = vim.uri.to_fname(uri)
  if count then
    counts[uri] = (count + 1)
    return true
  elseif attached_3f(client, file) then
    return false
  else
    borrowed[client.id] = counts
    counts[uri] = 1
    client:notify("textDocument/didOpen", {textDocument = {uri = uri, version = 0, languageId = (vim.filetype.match({filename = file}) or ""), text = (table.concat(lines(uri), "\n") .. "\n")}})
    return true
  end
end
local function release(client, uri)
  local counts = borrowed[client.id]
  local remaining = (counts[uri] - 1)
  if (remaining > 0) then
    counts[uri] = remaining
    return nil
  else
    counts[uri] = nil
    if not next(counts) then
      borrowed[client.id] = nil
    else
    end
    if not attached_3f(client, vim.uri.to_fname(uri)) then
      return client:notify("textDocument/didClose", {textDocument = {uri = uri}})
    else
      return nil
    end
  end
end
local function for_run(client, root)
  local files = {}
  local opened = {}
  local function lines(uri)
    if not files[uri] then
      files[uri] = read_lines(vim.uri.to_fname(uri))
    else
    end
    return files[uri]
  end
  local function slice(uri, first, last)
    local text = lines(uri)
    return vim.list_slice(text, math.max(1, (first + 1)), math.min(#text, (last + 1)))
  end
  local function relative(uri)
    local file = canonical(vim.uri.to_fname(uri))
    return (vim.fs.relpath(root, file) or file)
  end
  local function inside(uri)
    if vim.startswith(uri, "file:") then
      return vim.fs.relpath(root, canonical(vim.uri.to_fname(uri)))
    else
      return nil
    end
  end
  local function ensure_open(uri)
    if (not opened[uri] and borrow(client, uri, lines)) then
      opened[uri] = true
      return nil
    else
      return nil
    end
  end
  local function close()
    for uri in pairs(opened) do
      opened[uri] = nil
      release(client, uri)
    end
    return nil
  end
  return {slice = slice, relative = relative, inside = inside, ensure_open = ensure_open, close = close}
end
return {for_run = for_run}
