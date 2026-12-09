local M = {}

M.ns = vim.api.nvim_create_namespace('annotate')

local MIN_WIDTH = 20
local ANCHOR_RADIUS = 3

for name, link in pairs({ AnnotateNote = 'Comment', AnnotateStale = 'NonText', AnnotateOverview = 'Special' }) do
  vim.api.nvim_set_hl(0, name, { link = link, default = true })
end

---@type table<integer, { notes: table<integer, AnnotateNote> }>
M.state = {}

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
  local texts = opts.expanded and M.wrap(flatten(note.detail), opts.width - opts.indent - 2) or { flatten(note.summary) }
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
---@param note AnnotateNote
---@param range { start_row: integer, end_row: integer }
---@return integer|nil mark_id
function M.place(bufnr, note, range)
  local st = M.state[bufnr] or { notes = {} }
  M.state[bufnr] = st

  for id, old in pairs(st.notes) do
    local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, {})
    if pos[1] == range.start_row and (old.line == 0) == (note.line == 0) then
      if old.scope == 'deep' and note.scope == 'file' then
        return nil
      end
      vim.api.nvim_buf_del_extmark(bufnr, M.ns, id)
      st.notes[id] = nil
    end
  end

  local end_row = math.max(range.start_row, math.min(range.end_row, vim.api.nvim_buf_line_count(bufnr) - 1))
  local indent = vim.api.nvim_buf_call(bufnr, function()
    return vim.fn.indent(range.start_row + 1)
  end)
  local id = vim.api.nvim_buf_set_extmark(bufnr, M.ns, range.start_row, 0, {
    end_row = end_row,
    virt_lines_above = true,
    virt_lines = M.virt_lines(note, { expanded = false, indent = indent, width = 0 }),
  })
  st.notes[id] = note
  return id
end

---@param bufnr integer
---@return AnnotateNote[]
function M.notes(bufnr)
  local st = M.state[bufnr]
  local out = {}
  if not st then
    return out
  end
  for id, note in pairs(st.notes) do
    local pos = vim.api.nvim_buf_get_extmark_by_id(bufnr, M.ns, id, { details = true })
    if pos[1] then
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
