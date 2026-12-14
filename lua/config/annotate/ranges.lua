-- Generated from fnl/config/annotate/ranges.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local ns = api.nvim_create_namespace("annotate_track")
local function snapshot(buf)
  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  local marks
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for i, _ in ipairs(lines) do
      local val_28_ = api.nvim_buf_set_extmark(buf, ns, (i - 1), 0, {})
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    marks = tbl_26_
  end
  local function track(row)
    local id = marks[(row + 1)]
    return (id and api.nvim_buf_get_extmark_by_id(buf, ns, id, {})[1])
  end
  local function release()
    if api.nvim_buf_is_loaded(buf) then
      return api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    else
      return nil
    end
  end
  return {buf = buf, lines = lines, track = track, release = release, changedtick = api.nvim_buf_get_changedtick(buf)}
end
local function node_at(buf, row)
  local parser = vim.treesitter.get_parser(buf, nil, {error = false})
  if parser then
    parser:parse({row, (row + 1)})
    local line = (api.nvim_buf_get_lines(buf, row, (row + 1), false)[1] or "")
    local col = ((line:find("%S") or 1) - 1)
    return parser:named_node_for_range({row, col, row, col}, {ignore_injections = true})
  else
    return nil
  end
end
local function last_row(node)
  local start, _col, row, col = node:range()
  if ((col == 0) and (row > start)) then
    return (row - 1)
  else
    return row
  end
end
local function node_end(buf, row)
  local node = node_at(buf, row)
  local best = nil
  while (node and node:parent() and (node:start() == row)) do
    best = node
    node = node:parent()
  end
  return (best and last_row(best))
end
local definitions = {function_definition = true, function_declaration = true, generator_function_declaration = true, method_definition = true, method_declaration = true, arrow_function = true, function_expression = true, function_item = true, method = true, ["function"] = true}
local function enclosing(buf, row)
  local node = node_at(buf, row)
  while (node and not definitions[node:type()]) do
    node = node:parent()
  end
  if node then
    local name = node:field("name")[1]
    local _5_
    if name then
      _5_ = vim.treesitter.get_node_text(name, buf)
    else
      _5_ = "function"
    end
    return {name = _5_, sel_row = node:start(), end_row = last_row(node)}
  else
    return nil
  end
end
local function better_3f(candidate, best, name)
  if not best then
    return true
  elseif ((candidate.name == name) ~= (best.name == name)) then
    return (candidate.name == name)
  else
    return ((candidate.end_row - candidate.start_row) > (best.end_row - best.start_row))
  end
end
local function symbol(source, symbols, name, row)
  local start = source.track(row)
  if start then
    local best
    do
      local best0 = nil
      for _, s in ipairs(symbols) do
        if (((s.start_row <= row) and (row <= s.sel_row)) and better_3f(s, best0, name)) then
          best0 = s
        else
          best0 = best0
        end
      end
      best = best0
    end
    local finish = ((best and source.track(best.end_row)) or node_end(source.buf, start) or start)
    return {start_row = start, end_row = math.max(start, finish)}
  else
    return nil
  end
end
local function fixed(source, target)
  local start = source.track(target.start_row)
  if start then
    return {start_row = start, end_row = math.max(start, (source.track(target.end_row) or start))}
  else
    return nil
  end
end
return {snapshot = snapshot, enclosing = enclosing, symbol = symbol, fixed = fixed}
