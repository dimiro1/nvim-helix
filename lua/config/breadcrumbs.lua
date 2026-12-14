-- Generated from fnl/config/breadcrumbs.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local ts = vim.treesitter
local crumbs = {separator = " \226\128\186 "}
local markers = {"function", "method", "class", "struct", "interface", "type", "impl", "module"}
local function is_scope_3f(kind)
  if kind:find("call", 1, true) then
    return false
  elseif ((kind == "fn_form") or (kind == "lambda_form") or (kind == "macro_form")) then
    return true
  else
    local found = false
    for _, marker in ipairs(markers) do
      if found then break end
      found = (nil ~= kind:find(marker, 1, true))
    end
    return found
  end
end
local function build(names)
  return table.concat(names, crumbs.separator)
end
local function declaration(node, buf)
  local call = node:field("call")[1]
  local head = (call and ts.get_node_text(call, buf))
  if ((head == "async-fn") or (head == "defcommand") or (head == "command!")) then
    local name = node:field("item")[1]
    if name then
      if (head == "command!") then
        return name:field("content")[1]
      elseif (name:type() == "symbol") then
        return name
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
local function ancestors(buf, row, col)
  local parser = ts.get_parser(buf)
  if parser then
    parser:parse()
    local fennel_3f = (parser:lang() == "fennel")
    local node = parser:named_node_for_range({row, col, row, col})
    local names = {}
    while node do
      local kind = node:type()
      local name
      if (fennel_3f and (kind == "list")) then
        name = declaration(node, buf)
      elseif is_scope_3f(kind) then
        name = node:field("name")[1]
      else
        name = nil
      end
      if name then
        table.insert(names, 1, ts.get_node_text(name, buf))
      else
      end
      node = node:parent()
    end
    return names
  else
    return nil
  end
end
local last = nil
local function lookup()
  local buf = api.nvim_get_current_buf()
  local tick = api.nvim_buf_get_changedtick(buf)
  local _local_8_ = api.nvim_win_get_cursor(0)
  local line = _local_8_[1]
  local col = _local_8_[2]
  local ft = vim.bo[buf].filetype
  if (not last or (buf ~= last.buf) or (tick ~= last.tick) or (ft ~= last.ft) or (line ~= last.line) or (col ~= last.col)) then
    local ok, names = pcall(ancestors, buf, (line - 1), col)
    if (ok and names) then
      last = {buf = buf, tick = tick, ft = ft, line = line, col = col, names = names}
    else
      last = nil
    end
  else
  end
  return (last and last.names)
end
local function scope_names()
  local names = lookup()
  if names then
    return vim.list_slice(names)
  else
    return {}
  end
end
local function trail()
  local names = lookup()
  local text
  if names then
    text = string.gsub(build(names), "%%", "%%%%")
  else
    text = ""
  end
  return text
end
crumbs["is_scope"] = is_scope_3f
crumbs["build"] = build
crumbs["scope_names"] = scope_names
crumbs["trail"] = trail
return crumbs
