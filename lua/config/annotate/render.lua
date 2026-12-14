-- Generated from fnl/config/annotate/render.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local ns = api.nvim_create_namespace("annotate")
local state = {}
local attached = {}
local anchor_radius = 3
local function highlights()
  for name, link in pairs({AnnotateNote = "Comment", AnnotateStale = "NonText", AnnotateOverview = "Special"}) do
    api.nvim_set_hl(0, name, {link = link, default = true})
  end
  return nil
end
highlights()
local function virt_lines(note, _1_)
  local expanded = _1_.expanded
  local indent = _1_.indent
  local group
  if note.stale then
    group = "AnnotateStale"
  elseif (note.line == 0) then
    group = "AnnotateOverview"
  else
    group = "AnnotateNote"
  end
  local text
  if (expanded and note.detail:find("%S")) then
    text = note.detail
  else
    text = note.summary
  end
  return {{{(string.rep(" ", indent) .. "\226\148\138 " .. text:gsub("%s+", " ")), group}}}
end
local function symbol_pattern(symbol)
  local _4_
  if symbol:find("^[%w_]") then
    _4_ = "%f[%w_]"
  else
    _4_ = ""
  end
  local _6_
  if symbol:find("[%w_]$") then
    _6_ = "%f[^%w_]"
  else
    _6_ = ""
  end
  return (_4_ .. vim.pesc(symbol) .. _6_)
end
local function anchor(lines, _8_)
  local line = _8_.line
  local symbol = _8_.symbol
  if (line == 0) then
    return 0
  elseif (line > #lines) then
    return nil
  else
    local pattern = symbol_pattern(symbol)
    local function match_row(i)
      local text = lines[i]
      if (text and text:find(pattern)) then
        return (i - 1)
      else
        return nil
      end
    end
    local row = match_row(line)
    for d = 1, anchor_radius do
      if row then break end
      row = (match_row((line - d)) or match_row((line + d)))
    end
    return row
  end
end
local function row_marks(buf, row)
  return api.nvim_buf_get_extmarks(buf, ns, {row, 0}, {row, -1}, {details = true})
end
local function range_end(start, details)
  return ((details and details.end_row) or start)
end
local function settle(buf, st, row)
  local visible
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, _11_ in ipairs(row_marks(buf, row)) do
      local id = _11_[1]
      local start = _11_[2]
      local _col = _11_[3]
      local details = _11_[4]
      local val_28_
      do
        local note = st.notes[id]
        if ((start == row) and note and not st.hidden[id]) then
          val_28_ = {id = id, note = note, end_row = range_end(start, details)}
        else
          val_28_ = nil
        end
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    visible = tbl_26_
  end
  local function _14_(a, b)
    if ((a.note.line == 0) ~= (b.note.line == 0)) then
      return (a.note.line == 0)
    elseif (a.end_row ~= b.end_row) then
      return (a.end_row > b.end_row)
    else
      return (a.id < b.id)
    end
  end
  table.sort(visible, _14_)
  if (#visible > 0) then
    local indent
    local function _16_()
      return vim.fn.indent((row + 1))
    end
    indent = api.nvim_buf_call(buf, _16_)
    for _, _17_ in ipairs(visible) do
      local id = _17_.id
      local note = _17_.note
      local end_row = _17_.end_row
      local expanded = (id == st.expanded)
      local _18_
      if expanded then
        _18_ = "wrap"
      else
        _18_ = "trunc"
      end
      api.nvim_buf_set_extmark(buf, ns, row, 0, {id = id, end_row = end_row, virt_lines_above = true, virt_lines = virt_lines(note, {expanded = expanded, indent = indent}), virt_lines_overflow = _18_})
    end
    return nil
  else
    return nil
  end
end
local function redraw(buf, st, ids)
  local rows = {}
  for id in pairs(ids) do
    if (st.notes[id] and not st.hidden[id]) then
      local _local_21_ = api.nvim_buf_get_extmark_by_id(buf, ns, id, {})
      local row = _local_21_[1]
      if row then
        rows[row] = true
      else
      end
    else
    end
  end
  for row in pairs(rows) do
    settle(buf, st, row)
  end
  return nil
end
local function remove(buf, st, id)
  api.nvim_buf_del_extmark(buf, ns, id)
  st.notes[id] = nil
  st.provisional[id] = nil
  st.hidden[id] = nil
  if (st.expanded == id) then
    st.expanded = nil
    return nil
  else
    return nil
  end
end
local function replace(buf, st, row, note, provisional)
  local matching = {}
  local blocked_3f = false
  for _, _25_ in ipairs(row_marks(buf, row)) do
    local id = _25_[1]
    local _start = _25_[2]
    local _col = _25_[3]
    local details = _25_[4]
    if blocked_3f then break end
    local old = st.notes[id]
    if (old and ((old.line == 0) == (note.line == 0))) then
      blocked_3f = ((old.scope == "deep") and (note.scope == "file"))
      table.insert(matching, {id = id, end_row = range_end(row, details)})
    else
    end
  end
  if not blocked_3f then
    for _, _27_ in ipairs(matching) do
      local id = _27_.id
      local end_row = _27_.end_row
      if (provisional and not st.provisional[id]) then
        if not st.hidden[id] then
          api.nvim_buf_set_extmark(buf, ns, row, 0, {id = id, end_row = end_row})
          st.hidden[id] = true
        else
        end
      else
        remove(buf, st, id)
      end
    end
    return true
  else
    return nil
  end
end
local function place(buf, note, range, provisional)
  local st = (state[buf] or {notes = {}, hidden = {}, provisional = {}})
  state[buf] = st
  local row = range.start_row
  if replace(buf, st, row, note, provisional) then
    local last = math.max(row, math.min(range.end_row, (api.nvim_buf_line_count(buf) - 1)))
    local id = api.nvim_buf_set_extmark(buf, ns, row, 0, {end_row = last})
    st.notes[id] = note
    if provisional then
      st.provisional[id] = true
    else
    end
    settle(buf, st, row)
    return id
  else
    return nil
  end
end
local function finish(buf, success, replace_file)
  local st = state[buf]
  if (st and api.nvim_buf_is_loaded(buf)) then
    local restored = {}
    for id, note in pairs(st.notes) do
      if st.provisional[id] then
        if success then
          st.provisional[id] = nil
        else
          remove(buf, st, id)
        end
      elseif (success and (st.hidden[id] or (replace_file and (note.scope == "file")))) then
        remove(buf, st, id)
      elseif st.hidden[id] then
        st.hidden[id] = nil
        restored[id] = true
      else
      end
    end
    return redraw(buf, st, restored)
  else
    return nil
  end
end
local function reveal(win, buf, force)
  local view = api.nvim_win_call(win, vim.fn.winsaveview)
  local row = (view.lnum - 1)
  local marks = api.nvim_buf_get_extmarks(buf, ns, {0, 0}, {0, -1}, {type = "virt_lines", limit = 1})
  local sum
  if (0 == #marks) then
    sum = 0
  else
    sum = api.nvim_win_text_height(win, {start_row = 0, end_row = 0, end_vcol = 0}).fill
  end
  local prev = vim.w[win].annotate_view
  if ((view.topline == 1) and (view.topfill < sum) and (force or not prev or (prev.buf ~= buf) or (prev.topline > 1) or ((row == 0) and (prev.row ~= 0)) or ((prev.topfill >= prev.sum) and (view.topfill >= prev.topfill)))) then
    local function _37_()
      return vim.fn.winrestview({topfill = sum})
    end
    api.nvim_win_call(win, _37_)
    view.topfill = sum
  else
  end
  vim.w[win]["annotate_view"] = {buf = buf, topline = view.topline, topfill = view.topfill, row = row, sum = sum}
  return nil
end
local function innermost(buf, st, row)
  local hits = api.nvim_buf_get_extmarks(buf, ns, {row, 0}, {row, 0}, {overlap = true, details = true})
  local best = nil
  for _, _39_ in ipairs(hits) do
    local id = _39_[1]
    local start = _39_[2]
    local _col = _39_[3]
    local details = _39_[4]
    if (st.notes[id] and not st.hidden[id]) then
      local span = (range_end(start, details) - start)
      if (not best or (span < best.span) or ((span == best.span) and (start > best.start))) then
        best = {id = id, span = span, start = start}
      else
      end
    else
    end
  end
  return (best and best.id)
end
local function refresh(handle, rendered)
  local win
  if (handle == 0) then
    win = api.nvim_get_current_win()
  else
    win = handle
  end
  local buf = api.nvim_win_get_buf(win)
  local st = state[buf]
  if st then
    local row = (api.nvim_win_get_cursor(win)[1] - 1)
    local target = innermost(buf, st, row)
    if (st.expanded ~= target) then
      local changed = {}
      if st.expanded then
        changed[st.expanded] = true
      else
      end
      if target then
        changed[target] = true
      else
      end
      st.expanded = target
      redraw(buf, st, changed)
    else
    end
    return reveal(win, buf, (rendered == true))
  else
    return nil
  end
end
local function mark_stale(buf, first, last)
  local st = state[buf]
  if (st and api.nvim_buf_is_loaded(buf)) then
    local changed = {}
    local end_row = math.max(first, last)
    for _, _47_ in ipairs(api.nvim_buf_get_extmarks(buf, ns, 0, -1, {details = true})) do
      local id = _47_[1]
      local row = _47_[2]
      local _col = _47_[3]
      local details = _47_[4]
      local note = st.notes[id]
      if (note and (row <= end_row) and (range_end(row, details) >= first)) then
        note.stale = true
        changed[id] = true
      else
      end
    end
    if next(changed) then
      local function _49_()
        if ((state[buf] == st) and api.nvim_buf_is_loaded(buf)) then
          return redraw(buf, st, changed)
        else
          return nil
        end
      end
      return vim.schedule(_49_)
    else
      return nil
    end
  else
    return nil
  end
end
local function notes(buf)
  local st = state[buf]
  local out = {}
  if st then
    for _, _53_ in ipairs(api.nvim_buf_get_extmarks(buf, ns, 0, -1, {details = true})) do
      local id = _53_[1]
      local row = _53_[2]
      local _col = _53_[3]
      local details = _53_[4]
      local note = st.notes[id]
      if (note and not st.hidden[id]) then
        local copy = vim.deepcopy(note)
        if (note.line ~= 0) then
          copy.line = (row + 1)
        else
        end
        copy.end_line = (range_end(row, details) + 1)
        table.insert(out, copy)
      else
      end
    end
  else
  end
  local function _57_(_241, _242)
    return (_241.line < _242.line)
  end
  table.sort(out, _57_)
  return out
end
local function clear(buf)
  if api.nvim_buf_is_loaded(buf) then
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  else
  end
  state[buf] = nil
  return nil
end
local function for_buffer(action)
  local function _59_(buf, ...)
    local _60_
    if (buf == 0) then
      _60_ = api.nvim_get_current_buf()
    else
      _60_ = buf
    end
    return action(_60_, ...)
  end
  return _59_
end
local render = {ns = ns, state = state, attached = attached, highlights = highlights, anchor = anchor, refresh = refresh, virt_lines = virt_lines, place = for_buffer(place), finish = for_buffer(finish), clear = for_buffer(clear), notes = for_buffer(notes), mark_stale = for_buffer(mark_stale)}
local function attach(buf)
  if not attached[buf] then
    local ok
    local function _62_(_event, target, _tick, first, _old, last)
      if not state[target] then
        attached[target] = nil
        return true
      else
        render.mark_stale(target, first, math.max(first, (last - 1)))
        return nil
      end
    end
    local function _64_(_event, target)
      attached[target] = nil
      return clear(target)
    end
    ok = api.nvim_buf_attach(buf, false, {on_lines = _62_, on_detach = _64_})
    if ok then
      attached[buf] = true
      return nil
    else
      return nil
    end
  else
    return nil
  end
end
render["attach"] = for_buffer(attach)
return render
