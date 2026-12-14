-- Generated from fnl/tests/test_annotate_stream.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local stream = require("config.annotate.stream")
local T = test.new_set()
local eq = test.expect.equality
local function _1_()
  eq((require("config.annotate_stream") == stream), true)
  return nil
end
T["the original Lua path resolves to the same module"] = _1_
T.splitter = test.new_set()
local function _2_()
  local split = stream.splitter()
  eq(split("{\"a\""), {})
  eq(split(":1}\n{\"b\""), {"{\"a\":1}"})
  eq(split(":2}\n"), {"{\"b\":2}"})
  return nil
end
T.splitter["returns complete lines and keeps the remainder"] = _2_
local function _3_()
  local split = stream.splitter()
  eq(split("a\nb\nc"), {"a", "b"})
  eq(split("\n"), {"c"})
  return nil
end
T.splitter["returns several lines from one chunk"] = _3_
local function _4_()
  local first = stream.splitter()
  local second = stream.splitter()
  local text = "\206\187 \240\159\166\138"
  eq(second("pending"), {})
  for i = 1, #text do
    eq(first(text:sub(i, i)), {})
  end
  eq(first(""), {})
  eq(first("\n\nlast"), {text, ""})
  eq(second(" work\n"), {"pending work"})
  eq(first("\n"), {"last"})
  return nil
end
T.splitter["keeps separate byte fragments per stream and preserves blank lines"] = _4_
T.parse_note = test.new_set()
local function _5_()
  eq(stream.parse_note("{\"line\":12,\"symbol\":\"place_order\",\"summary\":\"s\",\"detail\":\"d\"}"), {line = 12, symbol = "place_order", summary = "s", detail = "d"})
  return nil
end
T.parse_note["reads a valid note"] = _5_
local function _6_()
  local note = stream.parse_note(vim.json.encode({line = 0, symbol = "file", summary = "s", detail = "d"}))
  eq((note and note.line), 0)
  return nil
end
T.parse_note["accepts line 0 for the overview"] = _6_
local function _7_()
  for _, line in ipairs({"```json", "```", "", "   "}) do
    eq({stream.parse_note(line)}, {nil, "skip"}, line)
  end
  return nil
end
T.parse_note["skips fences and blank lines"] = _7_
local function _8_()
  local function reject(line)
    return eq({stream.parse_note(line)}, {nil, "malformed"}, line)
  end
  reject("Here are the notes:")
  for _, row in ipairs({{line = -1, symbol = "x", summary = "s", detail = "d"}, {line = 1.5, symbol = "x", summary = "s", detail = "d"}, {line = 1, summary = "s", detail = "d"}, {line = 1, symbol = "x", detail = "d"}, {line = 1, symbol = "x", summary = "s"}, {line = "1", symbol = "x", summary = "s", detail = "d"}, {line = 1, symbol = 5, summary = "s", detail = "d"}, {line = 1, symbol = "x", summary = vim.NIL, detail = "d"}, {line = 1, symbol = "x", summary = "s", detail = false}, {1, 2}, 42}) do
    reject(vim.json.encode(row))
  end
  return nil
end
T.parse_note["rejects malformed input"] = _8_
local function _9_()
  local function summary_of(summary)
    local line = vim.json.encode({line = 1, symbol = "x", summary = summary, detail = "d"})
    return assert(stream.parse_note(line)).summary
  end
  local long = summary_of(string.rep("a", 100))
  eq(vim.fn.strchars(long), 80)
  eq(long, (string.rep("a", 79) .. "\226\128\166"))
  eq(summary_of("  hi  "), "hi")
  eq(summary_of(string.rep("a", 80)), string.rep("a", 80))
  eq(summary_of(string.rep("\206\187", 81)), (string.rep("\206\187", 79) .. "\226\128\166"))
  return nil
end
T.parse_note["trims and truncates the summary to 80 characters"] = _9_
local claude_tests = test.new_set()
T["backends.claude"] = claude_tests
local claude = stream.backends.claude
local function _10_()
  eq(claude.argv("sonnet", "P"), {"claude", "-p", "P", "--model", "sonnet", "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence", "--output-format", "stream-json", "--verbose", "--include-partial-messages"})
  return nil
end
claude_tests["builds the argv"] = _10_
local function _11_()
  local function event(payload)
    return claude.parse(vim.json.encode(payload))
  end
  eq(event({type = "stream_event", event = {type = "content_block_delta", index = 0, delta = {type = "text_delta", text = "{\"line\":1"}}}), {text = "{\"line\":1"})
  eq(event({type = "result", subtype = "success", result = "x", is_error = false}), {done = true})
  local message = "There's an issue with the selected model"
  eq(event({type = "result", subtype = "success", is_error = true, result = message}), {error = message})
  eq(event({type = "assistant", message = vim.empty_dict()}), nil)
  eq(event({type = "stream_event", event = {type = "content_block_start"}}), nil)
  eq(event({type = "stream_event", event = {type = "content_block_delta", delta = {type = "input_json_delta"}}}), nil)
  eq(event({type = "stream_event", event = {type = "content_block_delta", delta = vim.NIL}}), nil)
  eq(event({type = "result", is_error = "false"}), nil)
  eq(claude.parse("not json"), nil)
  eq(claude.parse(""), nil)
  return nil
end
claude_tests["parses recorded event shapes"] = _11_
local codex_tests = test.new_set()
T["backends.codex"] = codex_tests
local codex = stream.backends.codex
local function _12_()
  eq(codex.isolated, true)
  eq(codex.argv("model", "first\nsecond"), {"codex", "exec", "--json", "--ephemeral", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--sandbox", "read-only", "--color", "never", "--disable", "shell_tool", "--disable", "plugins", "--disable", "multi_agent", "--disable", "multi_agent_v2", "-c", "approval_policy=\"never\"", "-c", "web_search=\"disabled\"", "-c", "project_doc_max_bytes=0", "-c", "model_reasoning_effort=\"low\"", "--model", "model", "Use only the supplied context and source. Do not use tools.\n\nfirst\nsecond"})
  return nil
end
codex_tests["runs in an isolated directory and keeps the prompt in a single argument"] = _12_
local function _13_()
  local function event(payload)
    return codex.parse(vim.json.encode(payload))
  end
  eq(event({type = "item.completed", item = {type = "agent_message", phase = "final_answer", text = "a\nb"}}), {text = "a\nb\n"})
  eq(event({type = "item.completed", item = {type = "agent_message", text = "old CLI"}}), {text = "old CLI\n"})
  eq(event({type = "turn.completed", usage = vim.empty_dict()}), {done = true})
  eq(event({type = "turn.failed", error = {message = "failed"}}), {error = "failed"})
  eq(event({type = "turn.failed", error = vim.NIL}), {error = "codex turn failed"})
  eq(event({type = "turn.failed", error = {message = false}}), {error = "codex turn failed"})
  eq(event({type = "item.completed", item = false}), nil)
  eq(event({type = "error", message = "no credentials"}), {error = "no credentials"})
  eq(event({type = "item.completed", item = {type = "agent_message", phase = "commentary", text = "working"}}), nil)
  eq(event({type = "item.completed", item = {type = "reasoning", text = "thinking"}}), nil)
  eq(event({type = "item.updated", item = {type = "agent_message", text = "partial"}}), nil)
  eq(codex.parse("not json"), nil)
  return nil
end
codex_tests["parses final messages and terminal events"] = _13_
return T
