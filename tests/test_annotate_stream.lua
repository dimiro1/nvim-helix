local S = require('config.annotate.stream')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

T['the original Lua path resolves to the same module'] = function()
  eq(require('config.annotate_stream') == S, true)
end

T['splitter'] = MiniTest.new_set()

T['splitter']['returns complete lines and keeps the remainder'] = function()
  local split = S.splitter()
  eq(split('{"a"'), {})
  eq(split(':1}\n{"b"'), { '{"a":1}' })
  eq(split(':2}\n'), { '{"b":2}' })
end

T['splitter']['returns several lines from one chunk'] = function()
  local split = S.splitter()
  eq(split('a\nb\nc'), { 'a', 'b' })
  eq(split('\n'), { 'c' })
end

T['splitter']['keeps separate byte fragments per stream and preserves blank lines'] = function()
  local first, second = S.splitter(), S.splitter()
  local text = 'λ 🦊'
  eq(second('pending'), {})
  for i = 1, #text do
    eq(first(text:sub(i, i)), {})
  end
  eq(first(''), {})
  eq(first('\n\nlast'), { text, '' })
  eq(second(' work\n'), { 'pending work' })
  eq(first('\n'), { 'last' })
end

T['parse_note'] = MiniTest.new_set()

T['parse_note']['reads a valid note'] = function()
  eq(
    S.parse_note('{"line":12,"symbol":"place_order","summary":"s","detail":"d"}'),
    { line = 12, symbol = 'place_order', summary = 's', detail = 'd' }
  )
end

T['parse_note']['accepts line 0 for the overview'] = function()
  local note = S.parse_note('{"line":0,"symbol":"file","summary":"s","detail":"d"}')
  eq(note and note.line, 0)
end

T['parse_note']['skips fences and blank lines'] = function()
  eq({ S.parse_note('```json') }, { nil, 'skip' })
  eq({ S.parse_note('```') }, { nil, 'skip' })
  eq({ S.parse_note('') }, { nil, 'skip' })
  eq({ S.parse_note('   ') }, { nil, 'skip' })
end

T['parse_note']['rejects malformed input'] = function()
  local bad = {
    'Here are the notes:',
    '{"line":-1,"symbol":"x","summary":"s","detail":"d"}',
    '{"line":1.5,"symbol":"x","summary":"s","detail":"d"}',
    '{"line":1,"summary":"s","detail":"d"}',
    '{"line":1,"symbol":"x","detail":"d"}',
    '{"line":1,"symbol":"x","summary":"s"}',
    '{"line":"1","symbol":"x","summary":"s","detail":"d"}',
    '{"line":1,"symbol":5,"summary":"s","detail":"d"}',
    '{"line":1,"symbol":"x","summary":null,"detail":"d"}',
    '{"line":1,"symbol":"x","summary":"s","detail":false}',
    '[1,2]',
    '42',
  }
  for _, line in ipairs(bad) do
    eq({ S.parse_note(line) }, { nil, 'malformed' }, line)
  end
end

T['parse_note']['trims and truncates the summary to 80 characters'] = function()
  local long = string.rep('a', 100)
  local note = S.parse_note(vim.json.encode({ line = 1, symbol = 'x', summary = long, detail = 'd' }))
  assert(note)
  eq(vim.fn.strchars(note.summary), 80)
  eq(note.summary, string.rep('a', 79) .. '…')

  local padded = S.parse_note('{"line":1,"symbol":"x","summary":"  hi  ","detail":"d"}')
  eq(padded and padded.summary, 'hi')

  local exact = S.parse_note(vim.json.encode({ line = 1, symbol = 'x', summary = string.rep('a', 80), detail = 'd' }))
  eq(exact and exact.summary, string.rep('a', 80))

  local unicode = S.parse_note(vim.json.encode({
    line = 1, symbol = 'x', summary = string.rep('λ', 81), detail = 'd',
  }))
  eq(unicode and unicode.summary, string.rep('λ', 79) .. '…')
end

T['backends.claude'] = MiniTest.new_set()

local B = S.backends.claude

T['backends.claude']['builds the argv'] = function()
  eq(B.argv('sonnet', 'P'), {
    'claude', '-p', 'P', '--model', 'sonnet', '--tools', '', '--strict-mcp-config',
    '--setting-sources', '', '--no-session-persistence', '--output-format', 'stream-json',
    '--verbose', '--include-partial-messages',
  })
end

T['backends.claude']['parses recorded event shapes'] = function()
  eq(B.parse('{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"{\\"line\\":1"}}}'), { text = '{"line":1' })
  eq(B.parse('{"type":"result","subtype":"success","is_error":false,"result":"x"}'), { done = true })
  eq(B.parse('{"type":"result","subtype":"success","is_error":true,"result":"There\'s an issue with the selected model"}'), { error = "There's an issue with the selected model" })
  eq(B.parse('{"type":"assistant","message":{}}'), nil)
  eq(B.parse('{"type":"stream_event","event":{"type":"content_block_start"}}'), nil)
  eq(B.parse('{"type":"stream_event","event":{"type":"content_block_delta","delta":{"type":"input_json_delta"}}}'), nil)
  eq(B.parse('{"type":"stream_event","event":{"type":"content_block_delta","delta":null}}'), nil)
  eq(B.parse('{"type":"result","is_error":"false"}'), nil)
  eq(B.parse('not json'), nil)
  eq(B.parse(''), nil)
end

T['backends.codex'] = MiniTest.new_set()

T['backends.codex']['runs in an isolated directory and keeps the prompt in a single argument'] = function()
  local codex = S.backends.codex
  eq(codex.isolated, true)
  eq(codex.argv('model', 'first\nsecond'), {
    'codex', 'exec', '--json', '--ephemeral', '--ignore-user-config', '--ignore-rules',
    '--skip-git-repo-check', '--sandbox', 'read-only', '--color', 'never',
    '--disable', 'shell_tool', '--disable', 'plugins', '--disable', 'multi_agent', '--disable', 'multi_agent_v2',
    '-c', 'approval_policy="never"', '-c', 'web_search="disabled"',
    '-c', 'project_doc_max_bytes=0', '-c', 'model_reasoning_effort="low"',
    '--model', 'model', 'Use only the supplied context and source. Do not use tools.\n\nfirst\nsecond',
  })
end

T['backends.codex']['parses final messages and terminal events'] = function()
  local parse = S.backends.codex.parse
  eq(parse('{"type":"item.completed","item":{"type":"agent_message","phase":"final_answer","text":"a\\nb"}}'), { text = 'a\nb\n' })
  eq(parse('{"type":"item.completed","item":{"type":"agent_message","text":"old CLI"}}'), { text = 'old CLI\n' })
  eq(parse('{"type":"turn.completed","usage":{}}'), { done = true })
  eq(parse('{"type":"turn.failed","error":{"message":"failed"}}'), { error = 'failed' })
  eq(parse('{"type":"turn.failed","error":null}'), { error = 'codex turn failed' })
  eq(parse('{"type":"turn.failed","error":{"message":false}}'), { error = 'codex turn failed' })
  eq(parse('{"type":"item.completed","item":false}'), nil)
  eq(parse('{"type":"error","message":"no credentials"}'), { error = 'no credentials' })
  eq(parse('{"type":"item.completed","item":{"type":"agent_message","phase":"commentary","text":"working"}}'), nil)
  eq(parse('{"type":"item.completed","item":{"type":"reasoning","text":"thinking"}}'), nil)
  eq(parse('{"type":"item.updated","item":{"type":"agent_message","text":"partial"}}'), nil)
  eq(parse('not json'), nil)
end

return T
