-- Generated from fnl/config/annotate/prompt.fnl by make fennel. Edit the Fennel source.
local version = 3
local function location(ref)
  return string.format("%s (%s:%d)", ref.name, ref.file, ref.line)
end
local function snippet(out, ref)
  for i, text in ipairs((ref.text or {})) do
    local line = ((ref.text_line or ref.line) + i + -1)
    table.insert(out, string.format("  %s:%d | %s", ref.file, line, text))
  end
  return nil
end
local function references(out, label, refs)
  local places
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, ref in ipairs(refs) do
      local val_28_ = string.format("%s:%d", ref.file, ref.line)
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    places = tbl_26_
  end
  table.insert(out, (label .. "referenced at: " .. table.concat(places, ", ")))
  for _, ref in ipairs(refs) do
    snippet(out, ref)
  end
  return nil
end
local function render_entry(entry)
  local heading = string.format("## %s (line %d)", entry.symbol, entry.line)
  local out
  local function _2_()
    if entry.incomplete then
      return (heading .. " (context incomplete)")
    else
      return heading
    end
  end
  out = {_2_()}
  for _, path in ipairs(entry.incoming) do
    table.insert(out, ("called by: " .. table.concat(vim.tbl_map(location, path), " \226\134\144 ")))
    local root = path[#path]
    if root then
      snippet(out, root)
      if (root.references and (#root.references > 0)) then
        references(out, (root.name .. " "), root.references)
      else
      end
    else
    end
  end
  if (#entry.outgoing > 0) then
    table.insert(out, ("calls: " .. table.concat(vim.tbl_map(location, entry.outgoing), ", ")))
  else
  end
  if (#entry.references > 0) then
    references(out, "", entry.references)
  else
  end
  return table.concat(out, "\n")
end
local function render(ctx)
  if (#ctx.entries > 0) then
    return table.concat(vim.tbl_map(render_entry, ctx.entries), "\n\n")
  elseif ctx.incomplete then
    return "(context incomplete)"
  else
    return "(no LSP context available)"
  end
end
local function numbered(lines, first, last)
  local out = {}
  for i = (first or 1), (last or #lines) do
    table.insert(out, string.format("%5d| %s", i, lines[i]))
  end
  return table.concat(out, "\n")
end
local function input(ctx, lines, selection)
  if selection then
    return ("# Selected source: " .. ctx.file .. "\n" .. numbered(lines, (selection.start_row + 1), (selection.end_row + 1)))
  else
    return ("# Context\n" .. render(ctx) .. "\n\n# Source: " .. ctx.file .. "\n" .. numbered(lines))
  end
end
local output = "Output format: output only JSON Lines, one JSON object per line, with no prose, no markdown and no code fences. Each object has exactly these keys:\n{\"line\": <integer>, \"symbol\": \"<name>\", \"summary\": \"<at most 80 characters>\", \"detail\": \"<2-5 sentences>\"}"
local common = ("You annotate source code for an experienced engineer reading an unfamiliar codebase. Do not explain basics or restate what the code says.\n\nYou receive \"# Context\" (LSP call-hierarchy and reference data for the file's symbols) followed by \"# Source\" (the file, with line numbers shown as \"  N| code\").\n\nWhat to write, in priority order:\n1. Connections first: who calls this symbol, what it calls, and the end-user route that reaches it when the context allows it, written like `POST /orders \226\134\146 OrdersController.create \226\134\146 here`.\n2. Idioms only when non-obvious: explain JS/TS and Python idioms (decorators, closures, generators, metaclasses, promise chains, type tricks) only when a competent reader could be tripped up.\n3. Logic only for genuinely complex functions: a short walkthrough of the steps, never a line-by-line narration.\n\nHonesty: state a connection as fact only when the supplied context backs it. Prefix any connection the context does not back with \"likely\" (for example \"likely called from the HTTP layer\"). Never invent callers, routes or callees.\n\nSkip trivial symbols (plain getters, constants, imports, boilerplate). Keep every note short: no walls of text.\n\n" .. output .. "\n\"line\" is the 1-based line number of the symbol's first line, taken from the numbers shown in the numbered source, not from the context text.")
local region_rules = ("Explain the selected lines %d-%d for an experienced engineer. Focus on the behavior, purpose, and important constraints of this excerpt. Base the explanation on the supplied lines and leave out surrounding code and unsupported caller or route claims.\nEmit exactly one note with \"line\": %d and \"symbol\": \"region\".\n\n" .. output)
local file_rules = "\n\nFirst emit an overview note for the whole file with line 0 and \"symbol\" set to the file name: what the file is for and where it sits in the application. Then emit selected symbol notes in file order. Aim for roughly one symbol note per 20\226\128\14730 lines across the file. Write fewer when the source has little that needs explanation.\nSkip a symbol when its note would restate its name, body or signature. Omit filler such as \"pure function, exposed for tests\" and only mention test exposure if it explains a non-obvious design decision."
local deep_rules = "\n\nDeep mode: emit exactly one note, for `%s` (lines %d-%d), with \"line\": %d. Do not emit an overview or any other note. Its \"detail\" holds the full route trace, from the end-user entry point down to this symbol, followed by a walkthrough of its logic, in up to 8 sentences. Ignore the 2-5 sentence limit above."
local function prompt(mode, target)
  local head = string.format("Prompt version %d.\n\n", version)
  if ((mode == "region") and target) then
    return (head .. region_rules:format(target.line, target.end_line, target.line))
  elseif ((mode == "deep") and target) then
    return (head .. common .. deep_rules:format(target.symbol, target.line, target.end_line, target.line))
  else
    return (head .. common .. file_rules)
  end
end
return {version = version, prompt = prompt, input = input, numbered = numbered, render = render}
