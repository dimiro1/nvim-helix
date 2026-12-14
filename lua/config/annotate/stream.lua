-- Generated from fnl/config/annotate/stream.fnl by make fennel. Edit the Fennel source.
local summary_max = 80
local function splitter()
  local fragments = {}
  local function _1_(chunk)
    local start = 1
    local lines = {}
    for nl in chunk:gmatch("()\n") do
      table.insert(fragments, chunk:sub(start, (nl - 1)))
      table.insert(lines, table.concat(fragments))
      fragments = {}
      start = (nl + 1)
    end
    if (start <= #chunk) then
      table.insert(fragments, chunk:sub(start))
    else
    end
    return lines
  end
  return _1_
end
local function decode(line)
  local ok, record = pcall(vim.json.decode, line)
  if (ok and ("table" == type(record))) then
    return record
  else
    return {}
  end
end
local function clamp(summary)
  local text = vim.trim(summary)
  if (vim.fn.strchars(text) <= summary_max) then
    return text
  else
    return (vim.fn.strcharpart(text, 0, (summary_max - 1)) .. "\226\128\166")
  end
end
local function parse_note(line)
  local text = vim.trim(line)
  if ((text == "") or vim.startswith(text, "```")) then
    return nil, "skip"
  else
    local case_5_ = decode(text)
    local and_6_ = ((_G.type(case_5_) == "table") and (nil ~= case_5_.line) and (nil ~= case_5_.symbol) and (nil ~= case_5_.summary) and (nil ~= case_5_.detail))
    if and_6_ then
      local n = case_5_.line
      local symbol = case_5_.symbol
      local summary = case_5_.summary
      local detail = case_5_.detail
      local and_8_ = ("number" == type(n)) and (n >= 0) and ((n % 1) == 0)
      if and_8_ then
        local _9_, _10_ = type(symbol), type(summary)
        and_8_ = (("string" == _9_) and (_9_ == _10_) and (_10_ == type(detail)))
      end
      and_6_ = and_8_
    end
    if and_6_ then
      local n = case_5_.line
      local symbol = case_5_.symbol
      local summary = case_5_.summary
      local detail = case_5_.detail
      return {line = n, symbol = symbol, summary = clamp(summary), detail = detail}
    else
      local _ = case_5_
      return nil, "malformed"
    end
  end
end
local function claude_argv(model, prompt)
  return {"claude", "-p", prompt, "--model", model, "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence", "--output-format", "stream-json", "--verbose", "--include-partial-messages"}
end
local function parse_claude(line)
  local event = decode(line)
  local and_13_ = ((_G.type(event) == "table") and (event.type == "stream_event") and ((_G.type(event.event) == "table") and (event.event.type == "content_block_delta") and ((_G.type(event.event.delta) == "table") and (event.event.delta.type == "text_delta") and (nil ~= event.event.delta.text))))
  if and_13_ then
    local text = event.event.delta.text
    and_13_ = ("string" == type(text))
  end
  if and_13_ then
    local text = event.event.delta.text
    return {text = text}
  elseif ((_G.type(event) == "table") and (event.type == "result") and (event.is_error == true)) then
    return {error = tostring(event.result)}
  elseif ((_G.type(event) == "table") and (event.type == "result") and (event.is_error == false)) then
    return {done = true}
  else
    return nil
  end
end
local function codex_argv(model, prompt)
  return {"codex", "exec", "--json", "--ephemeral", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--sandbox", "read-only", "--color", "never", "--disable", "shell_tool", "--disable", "plugins", "--disable", "multi_agent", "--disable", "multi_agent_v2", "-c", "approval_policy=\"never\"", "-c", "web_search=\"disabled\"", "-c", "project_doc_max_bytes=0", "-c", "model_reasoning_effort=\"low\"", "--model", model, ("Use only the supplied context and source. Do not use tools.\n\n" .. prompt)}
end
local function parse_codex(line)
  local event = decode(line)
  local and_16_ = ((_G.type(event) == "table") and (event.type == "item.completed") and ((_G.type(event.item) == "table") and (event.item.type == "agent_message") and (nil ~= event.item.text)))
  if and_16_ then
    local text = event.item.text
    and_16_ = (("string" == type(text)) and ((nil == event.item.phase) or ("final_answer" == event.item.phase)))
  end
  if and_16_ then
    local text = event.item.text
    return {text = (text .. "\n")}
  elseif ((_G.type(event) == "table") and (event.type == "turn.completed")) then
    return {done = true}
  else
    local and_18_ = ((_G.type(event) == "table") and (event.type == "turn.failed") and ((_G.type(event.error) == "table") and (nil ~= event.error.message)))
    if and_18_ then
      local message = event.error.message
      and_18_ = ("string" == type(message))
    end
    if and_18_ then
      local message = event.error.message
      return {error = message}
    elseif ((_G.type(event) == "table") and (event.type == "turn.failed")) then
      return {error = "codex turn failed"}
    else
      local and_20_ = ((_G.type(event) == "table") and (event.type == "error") and (nil ~= event.message))
      if and_20_ then
        local message = event.message
        and_20_ = ("string" == type(message))
      end
      if and_20_ then
        local message = event.message
        return {error = message}
      else
        return nil
      end
    end
  end
end
return {splitter = splitter, parse_note = parse_note, backends = {claude = {argv = claude_argv, parse = parse_claude}, codex = {isolated = true, argv = codex_argv, parse = parse_codex}}}
