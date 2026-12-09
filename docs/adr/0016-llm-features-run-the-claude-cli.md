# LLM features run the claude CLI as a subprocess

`:Annotate` is the first feature in this config that asks a model for text, so
it sets the transport for any that follow: Neovim runs the `claude` CLI
(`claude -p --output-format stream-json`) through `vim.system`, pipes the
prompt input on stdin, and reads the streamed JSON events from stdout. Calling
the Anthropic HTTP API through `curl` would save about 2s per call, but it
needs an API key billed apart from the user's subscription and an SSE parser
of our own. An AI plugin such as codecompanion.nvim would pull in a whole chat
UI to use only its HTTP adapter, which fails native-first (ADR 0004). The CLI
needs no plugin and no key, and the user is already signed in.

## Consequences

- Each call pays the CLI's startup. Measured on this machine: 2.1s for a
  trivial prompt with startup trimmed, against 7.4s with the user's hooks and
  MCP servers loading. The argv trims it: no tools, `--strict-mcp-config`,
  empty `--setting-sources`, and `--no-session-persistence`.
- A whole file is one streamed call, not a call per symbol. Per-symbol calls
  would pay the startup once per symbol, run into rate limits, and lose the
  whole-file picture the overview note needs. Notes still appear one by one,
  because each complete line of the streamed text is parsed as it arrives.
- The Claude process runs with the workspace root as its working directory, and the
  model sees only what Neovim sends: the file and context gathered from the
  LSP. It never explores the repo itself.
- Backends are a data table: an `argv(model, prompt)` builder and a
  `parse(line)` for the stream. Both Claude and Codex use this interface.
- The config now depends on the CLI's flags and stream shape. A change there
  breaks the parser, not the editor: unknown events are ignored, and a failed
  run ends in an error notification.
- Tests put fixture executables named `claude` and `codex` on `PATH`.
  They check argv, log requests and replay each CLI's event format, the
  same way the PR review tests replace `gh`.

## Codex backend

`:AnnotateBackend codex` selects `codex exec --json`. It reads the same
source and context from stdin. Codex runs in a temporary empty directory
with a read-only sandbox, shell and web tools disabled, and user
configuration ignored. The backend parses completed assistant messages and
requires a successful turn result before the notes enter the cache.
