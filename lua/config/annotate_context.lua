local cache = require('config.annotate_cache')

local M = {}

---@class AnnotateRef
---@field name string
---@field file string relative to the workspace root
---@field line integer 1-based
---@field text? string[] snippet lines; set only on chain roots and references
---@field text_line? integer 1-based line number of `text[1]`; defaults to `line`

---@class AnnotateSymbol
---@field name string
---@field kind integer
---@field start_row integer 0-based
---@field sel_row integer 0-based
---@field end_row integer 0-based

---@class AnnotateEntry
---@field symbol string
---@field line integer
---@field incoming AnnotateRef[][] each path runs from the nearest caller up to the root
---@field outgoing AnnotateRef[]
---@field references AnnotateRef[]

---@class AnnotateContext
---@field root string
---@field file string
---@field symbols AnnotateSymbol[]
---@field entries AnnotateEntry[]

---@param ref AnnotateRef
---@return string
local function loc(ref)
  return ('%s (%s:%d)'):format(ref.name, ref.file, ref.line)
end

---@param ref AnnotateRef
---@param out string[]
local function snippet(ref, out)
  for i, text in ipairs(ref.text or {}) do
    out[#out + 1] = ('  %s:%d | %s'):format(ref.file, (ref.text_line or ref.line) + i - 1, text)
  end
end

---@param entry AnnotateEntry
---@return string
local function render_entry(entry)
  local out = { ('## %s (line %d)'):format(entry.symbol, entry.line) }
  for _, path in ipairs(entry.incoming) do
    local parts = {}
    for _, ref in ipairs(path) do
      parts[#parts + 1] = loc(ref)
    end
    out[#out + 1] = 'called by: ' .. table.concat(parts, ' ← ')
    if #path > 0 then
      snippet(path[#path], out)
    end
  end
  if #entry.outgoing > 0 then
    out[#out + 1] = 'calls: ' .. table.concat(vim.tbl_map(loc, entry.outgoing), ', ')
  end
  if #entry.references > 0 then
    local places = vim.tbl_map(function(ref)
      return ('%s:%d'):format(ref.file, ref.line)
    end, entry.references)
    out[#out + 1] = 'referenced at: ' .. table.concat(places, ', ')
    for _, ref in ipairs(entry.references) do
      snippet(ref, out)
    end
  end
  return table.concat(out, '\n')
end

---@param ctx AnnotateContext
---@return string
function M.render(ctx)
  if #ctx.entries == 0 then
    return '(no LSP context available)'
  end
  return table.concat(vim.tbl_map(render_entry, ctx.entries), '\n\n')
end

---@param lines string[]
---@return string
function M.numbered(lines)
  local out = {}
  for i, line in ipairs(lines) do
    out[i] = ('%5d| %s'):format(i, line)
  end
  return table.concat(out, '\n')
end

local COMMON = [[
You annotate source code for an experienced engineer reading an unfamiliar codebase. Do not explain basics or restate what the code says.

You receive "# Context" (LSP call-hierarchy and reference data for the file's symbols) followed by "# Source" (the file, with line numbers shown as "  N| code").

What to write, in priority order:
1. Connections first: who calls this symbol, what it calls, and the end-user route that reaches it when the context allows it, written like `POST /orders → OrdersController.create → here`.
2. Idioms only when non-obvious: explain JS/TS and Python idioms (decorators, closures, generators, metaclasses, promise chains, type tricks) only when a competent reader could be tripped up.
3. Logic only for genuinely complex functions: a short walkthrough of the steps, never a line-by-line narration.

Honesty: state a connection as fact only when the supplied context backs it. Prefix any connection the context does not back with "likely" (for example "likely called from the HTTP layer"). Never invent callers, routes or callees.

Skip trivial symbols (plain getters, constants, imports, boilerplate). Keep every note short: no walls of text.

Output format: output only JSON Lines, one JSON object per line, with no prose, no markdown and no code fences. Each object has exactly these keys:
{"line": <integer>, "symbol": "<name>", "summary": "<at most 80 characters>", "detail": "<2-5 sentences>"}
"line" is the 1-based line number of the symbol's first line, taken from the numbers shown in the numbered source, not from the context text.]]

local FILE_RULES = [[


Emit one note per non-trivial symbol, in file order. First emit an overview note for the whole file with line 0 and "symbol" set to the file name: what the file is for and where it sits in the application.]]

---@param mode 'file'|'deep'
---@param target? { symbol: string, line: integer, end_line: integer }
---@return string
function M.prompt(mode, target)
  local head = ('Prompt version %d.\n\n'):format(cache.PROMPT_VERSION)
  if mode == 'deep' and target then
    return head
      .. COMMON
      .. ([[


Deep mode: emit exactly one note, for `%s` (lines %d-%d), with "line": %d. Do not emit an overview or any other note. Its "detail" holds the full route trace, from the end-user entry point down to this symbol, followed by a walkthrough of its logic, in up to 8 sentences. Ignore the 2-5 sentence limit above.]]):format(
        target.symbol,
        target.line,
        target.end_line,
        target.line
      )
  end
  return head .. COMMON .. FILE_RULES
end

---@param ctx AnnotateContext
---@param lines string[]
---@return string
function M.input(ctx, lines)
  return '# Context\n' .. M.render(ctx) .. '\n\n# Source: ' .. ctx.file .. '\n' .. M.numbered(lines)
end

return M
