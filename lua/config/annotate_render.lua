local M = {}

M.ns = vim.api.nvim_create_namespace('annotate')

local MIN_WIDTH = 20
local ANCHOR_RADIUS = 3

-- `:colorscheme` clears every group first, so a scheme that leaves these
-- out would otherwise blank the notes; `default` keeps a scheme's own.
function M.highlights()
  for name, link in pairs({ AnnotateNote = 'Comment', AnnotateStale = 'NonText', AnnotateOverview = 'Special' }) do
    vim.api.nvim_set_hl(0, name, { link = link, default = true })
  end
end

M.highlights()

---@class AnnotateRenderState
---@field notes table<integer, AnnotateNote>
---@field provisional table<integer, 'running'|'failed'>
---@field hidden table<integer, true>
---@field expanded? integer
---@field width? integer

---@type table<integer, AnnotateRenderState>
M.state = {}

---@type table<integer, true>
M.attached = {}

---@param text string
---@return string
local function flatten(text)
  return (text:gsub('%s+', ' '))
end

---@param text string
---@param width integer
---@return string[]
function M.wrap(text, width)
  width = math.max(width, MIN_WIDTH)
  local dw = vim.fn.strdisplaywidth
  local lines, cur = {}, ''
  for word in text:gmatch('%S+') do
    while dw(word) > width do
      if cur ~= '' then
        lines[#lines + 1] = cur
        cur = ''
      end
      local head, used = '', 0
      for _, ch in ipairs(vim.fn.split(word, '\\zs')) do
        local w = dw(ch)
        if used + w > width then
          break
        end
        head, used = head .. ch, used + w
      end
      if head == '' then
        head = vim.fn.strcharpart(word, 0, 1)
      end
      lines[#lines + 1] = head
      word = word:sub(#head + 1)
    end
    if cur == '' then
      cur = word
    elseif dw(cur) + 1 + dw(word) <= width then
      cur = cur .. ' ' .. word
    else
      lines[#lines + 1] = cur
      cur = word
    end
  end
  if cur ~= '' then
    lines[#lines + 1] = cur
  end
  return lines
end

---@param note AnnotateNote
---@param opts { expanded: boolean, indent: integer, width: integer }
---@return table
function M.virt_lines(note, opts)
  local hl = note.stale and 'AnnotateStale' or note.line == 0 and 'AnnotateOverview' or 'AnnotateNote'
  local prefix = string.rep(' ', opts.indent) .. '┊ '
  local detail = flatten(note.detail)
  local texts = { flatten(note.summary) }
  if opts.expanded and detail:match('%S') then
    texts = M.wrap(detail, opts.width - opts.indent - 2)
  end
  local out = {}
  for _, text in ipairs(texts) do
    out[#out + 1] = { { prefix .. text, hl } }
  end
  return out
end

---@param lines string[]
---@param note AnnotateNote
---@return integer|nil row 0-based
function M.anchor(lines, note)
  if note.line == 0 then
    return 0
  end
  if note.line > #lines then
    return nil
  end
  local pat = vim.pesc(note.symbol)
  if note.symbol:match('^[%w_]') then
    pat = '%f[%w_]' .. pat
  end
  if note.symbol:match('[%w_]$') then
    pat = pat .. '%f[^%w_]'
  end
  local center = note.line - 1
  for d = 0, ANCHOR_RADIUS do
    for _, row in ipairs(d == 0 and { center } or { center - d, center + d }) do
      if lines[row + 1] and lines[row + 1]:find(pat) then
        return row
      end
    end
  end
  return nil
end

---@param bufnr integer
---@param id integer
---@param width integer
local function put(bufnr, id, width)
  local st = M.state[bufnr]
  local note = st and st.notes[id]
  local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, { details = true })
  if not note or not pos[1] then
    return
  end
  local indent = vim.api.nvim_buf_call(bufnr, function()
    return vim.fn.indent(pos[1] + 1)
  end)
  vim.api.nvim_buf_set_extmark(bufnr, M.ns, pos[1], 0, {
    id = id,
    end_row = pos[3].end_row,
    virt_lines_above = true,
    virt_lines = M.virt_lines(note, { expanded = st.expanded == id, indent = indent, width = width }),
  })
end

-- Same-row virt_lines render in mark insertion order and set_extmark with an id
-- re-inserts, so every update on a row rewrites the whole row: overview first,
-- then outer-to-inner symbol notes.
---@param bufnr integer
---@param row integer
---@param width integer
function M.settle(bufnr, row, width)
  local st = M.state[bufnr]
  local ids = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(bufnr, M.ns, { row, 0 }, { row, -1 }, { details = true })) do
    if st.notes[m[1]] and not st.hidden[m[1]] and m[2] == row then
      ids[#ids + 1] = { id = m[1], end_row = m[4].end_row }
    end
  end
  table.sort(ids, function(a, b)
    local ao, bo = st.notes[a.id].line == 0, st.notes[b.id].line == 0
    if ao ~= bo then
      return ao
    end
    if a.end_row ~= b.end_row then
      return a.end_row > b.end_row
    end
    return a.id < b.id
  end)
  for _, e in ipairs(ids) do
    put(bufnr, e.id, width)
  end
end

---@param bufnr integer
---@param st AnnotateRenderState
---@param id integer
local function remove(bufnr, st, id)
  vim.api.nvim_buf_del_extmark(bufnr, M.ns, id)
  st.notes[id], st.provisional[id], st.hidden[id] = nil, nil, nil
end

---@param st AnnotateRenderState
---@param id integer
---@param other? integer
---@return boolean
local function preferred(st, id, other)
  if not other then
    return true
  end
  local deep = st.notes[id].scope == 'deep'
  local other_deep = st.notes[other].scope == 'deep'
  if deep ~= other_deep then
    return deep
  end
  return id > other
end

-- Keep the visible note and the last successful note independently. The
-- successful note keeps its range while a streamed replacement covers it.
---@param bufnr integer
---@param row integer
local function reconcile(bufnr, row)
  local st = M.state[bufnr]
  local visible, committed = {}, {}
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, M.ns, { row, 0 }, { row, -1 }, { details = true })
  for _, mark in ipairs(marks) do
    local id = mark[1]
    local kind = st.notes[id].line == 0 and 'overview' or 'symbol'
    if preferred(st, id, visible[kind]) then
      visible[kind] = id
    end
    if not st.provisional[id] and preferred(st, id, committed[kind]) then
      committed[kind] = id
    end
  end
  for _, mark in ipairs(marks) do
    local id = mark[1]
    local kind = st.notes[id].line == 0 and 'overview' or 'symbol'
    if visible[kind] == id then
      st.hidden[id] = nil
    elseif committed[kind] == id or st.provisional[id] == 'running' then
      if not st.hidden[id] then
        vim.api.nvim_buf_set_extmark(bufnr, M.ns, row, 0, { id = id, end_row = mark[4].end_row })
        st.hidden[id] = true
      end
    else
      remove(bufnr, st, id)
    end
  end
  M.settle(bufnr, row, st.width or 80)
end

---@param bufnr integer
---@param note AnnotateNote
---@param range { start_row: integer, end_row: integer }
---@param provisional? boolean
---@return integer|nil mark_id
function M.place(bufnr, note, range, provisional)
  local st = M.state[bufnr] or { notes = {}, provisional = {}, hidden = {} }
  M.state[bufnr] = st

  local row = range.start_row
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(bufnr, M.ns, { row, 0 }, { row, -1 }, {})) do
    local id = mark[1]
    local old = st.notes[id]
    if old.scope == 'deep' and note.scope == 'file' and not st.provisional[id] and (old.line == 0) == (note.line == 0) then
      return nil
    end
  end

  local end_row = math.max(row, math.min(range.end_row, vim.api.nvim_buf_line_count(bufnr) - 1))
  local id = vim.api.nvim_buf_set_extmark(bufnr, M.ns, row, 0, { end_row = end_row })
  st.notes[id] = note
  st.provisional[id] = provisional and 'running' or nil
  reconcile(bufnr, row)
  return id
end

---@param bufnr integer
---@param placed table<integer, true>
---@param success boolean
---@param replace_file? boolean
function M.finish(bufnr, placed, success, replace_file)
  local st = M.state[bufnr]
  if not st or not vim.api.nvim_buf_is_loaded(bufnr) then
    return
  end
  local rows = {}
  for id, note in pairs(st.notes) do
    local obsolete = replace_file and note.scope == 'file' and not placed[id]
    if placed[id] or obsolete then
      local row = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, {})[1]
      if row then
        rows[row] = true
      end
      if obsolete then
        remove(bufnr, st, id)
      else
        st.provisional[id] = not success and 'failed' or nil
      end
    end
  end
  for row in pairs(rows) do
    reconcile(bufnr, row)
  end
end

---@param bufnr integer
---@param id integer
---@param width integer
local function render(bufnr, id, width)
  local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, {})
  if pos[1] then
    M.settle(bufnr, pos[1], width)
  end
end

-- Virtual lines above row 0 show only inside topfill, so the view is raised
-- to reveal them while it sits at the top. Scrolling down from there first
-- eats the filler with topline still 1; raising again then would undo every
-- <C-e>, so a window remembers its last view and is left alone once the
-- user has scrolled into the filler.
---@param win integer
---@param bufnr integer
---@param force boolean
local function reveal(win, bufnr, force)
  local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  local row = view.lnum - 1
  local sum = 0
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(bufnr, M.ns, { 0, 0 }, { 0, -1 }, { details = true })) do
    if m[4].virt_lines_above then
      sum = sum + #m[4].virt_lines
    end
  end
  local prev = vim.w[win].annotate_view
  if prev and prev.buf ~= bufnr then
    prev = nil
  end
  if view.topline == 1 and view.topfill < sum then
    local raise = force
      or not prev
      or prev.topline > 1
      or (row == 0 and prev.row ~= 0)
      or (prev.topfill >= prev.sum and view.topfill >= prev.topfill)
    if raise then
      vim.api.nvim_win_call(win, function()
        vim.fn.winrestview({ topfill = sum })
      end)
      view.topfill = sum
    end
  end
  vim.w[win].annotate_view = { buf = bufnr, topline = view.topline, topfill = view.topfill, row = row, sum = sum }
end

---@param win integer
---@param rendered? boolean notes were just placed or restored
function M.refresh(win, rendered)
  win = win == 0 and vim.api.nvim_get_current_win() or win
  local bufnr = vim.api.nvim_win_get_buf(win)
  local st = M.state[bufnr]
  if not st then
    return
  end
  local width = vim.api.nvim_win_get_width(win) - vim.fn.getwininfo(win)[1].textoff
  local row = vim.api.nvim_win_get_cursor(win)[1] - 1

  local target, best_span, best_start
  local hits = vim.api.nvim_buf_get_extmarks(bufnr, M.ns, { row, 0 }, { row, 0 }, { overlap = true, details = true })
  for _, m in ipairs(hits) do
    if st.notes[m[1]] and not st.hidden[m[1]] then
      local span = m[4].end_row - m[2]
      if not target or span < best_span or (span == best_span and m[2] > best_start) then
        target, best_span, best_start = m[1], span, m[2]
      end
    end
  end

  st.width = width
  if st.expanded ~= target then
    local old = st.expanded
    st.expanded = target
    if old then
      render(bufnr, old, width)
    end
  end
  if target then
    render(bufnr, target, width)
  end

  reveal(win, bufnr, rendered == true)
end

---@param bufnr integer
---@param first_row integer
---@param last_row integer
function M.mark_stale(bufnr, first_row, last_row)
  local st = M.state[bufnr]
  if not st or not vim.api.nvim_buf_is_valid(bufnr) then
    return
  end
  last_row = math.max(first_row, last_row)
  for id, note in pairs(st.notes) do
    local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, { details = true })
    if pos[1] and pos[1] <= last_row and pos[3].end_row >= first_row then
      note.stale = true
      if not st.hidden[id] then
        render(bufnr, id, st.width or 80)
      end
    end
  end
end

---@param bufnr integer
function M.attach(bufnr)
  if M.attached[bufnr] then
    return
  end
  M.attached[bufnr] = true
  vim.api.nvim_buf_attach(bufnr, false, {
    on_lines = function(_, buf, _, first, _, last_new)
      if not M.state[buf] then
        M.attached[buf] = nil
        return true
      end
      vim.schedule(function()
        M.mark_stale(buf, first, math.max(first, last_new - 1))
      end)
    end,
    on_detach = function(_, buf)
      M.attached[buf] = nil
    end,
  })
end

---@param bufnr integer
---@param committed? boolean only notes from completed runs
---@return AnnotateNote[]
function M.notes(bufnr, committed)
  local st = M.state[bufnr]
  local out = {}
  if not st then
    return out
  end
  for id, note in pairs(st.notes) do
    local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, { details = true })
    if pos[1] and (committed and not st.provisional[id] or not committed and not st.hidden[id]) then
      local copy = vim.deepcopy(note)
      if note.line ~= 0 then
        copy.line = pos[1] + 1
      end
      copy.end_line = pos[3].end_row + 1
      out[#out + 1] = copy
    end
  end
  table.sort(out, function(a, b)
    return a.line < b.line
  end)
  return out
end

---@param bufnr integer
function M.clear(bufnr)
  vim.api.nvim_buf_clear_namespace(bufnr, M.ns, 0, -1)
  M.state[bufnr] = nil
end

return M
