# Annotate: LLM-written notes as virtual text

## Intent

An experienced engineer reading an unfamiliar codebase wants a guided read. They
want to know how a piece of code connects to the rest of the system, how an end
user ends up running it, and what any clever JS/TS or Python idiom or complex
logic is doing. They do not want basics explained.

`:Annotate` sends the file to the selected backend with context gathered from the
LSP. The notes it gets back appear above each important symbol as virtual text,
so the file reads with a guide alongside it. The buffer text is never changed.

## Goals

- Notes cover three things. **Connections**: what calls this symbol, what it
  calls, and the end-user route that reaches it (HTTP route → handler →
  service → here, or CLI command → … → here). **Idioms**: only non-obvious
  JS/TS and Python constructs. **Logic**: a short walkthrough, and only for
  functions that are actually complex.
- Whole-file notes stream in. The first note appears about 3s after the
  command and a 600-line file finishes in about 20s. The editor never blocks.
- Narrower scopes, meaning the function under the cursor or a visual
  selection, finish within a few seconds.
- Notes are cached by content. Reopening an annotated, unchanged file shows
  its notes immediately, with no model call.
- The model's knowledge of the repo comes from static tools only: LSP call
  hierarchy and references. The model never explores the repo itself.

## Non-goals (v1)

- OpenAI or other backends. The design makes room for them (see Backend);
  `codex exec` comes later.
- Follow-up questions or a chat about a note.
- `Space` keybindings. Commands only for now (ADR 0002); a key can come once
  the commands prove useful.
- Regenerating notes automatically after edits.
- A review-workspace mode that annotates only a PR's changed hunks.
- Annotating a file automatically on open when it has no cache entry.
- Theme-specific colors. Highlight groups link to existing groups by
  default.

## Anti-goals (failure even if it technically works)

- Notes that restate the code or explain basics. The prompt must forbid
  this, and a note that only restates the code is a bug in the prompt.
- Connections presented as fact when the LSP context does not support them.
  The model must hedge any link it infers rather than receives ("likely
  reached via …").
- The UI freezing while context is gathered or the model streams.
- Writing anything into the buffer or the repository.
- A wall of text: by default the whole file must stay scannable.

## Constraints

- Neovim 0.12; native-first (ADR 0004); no new plugins.
- The module lives in `lua/config/annotate.lua`, with helper modules under
  `lua/config/annotate_*.lua` if splitting helps. No codenames.
- Every change ships with mini.test tests and passes `make check`.
- The existing diagnostics config (`lua/config/options.lua:81`) puts
  expanded `virtual_lines` *below* the cursor line. Notes go *above* the
  symbol's first line (`virt_lines_above`), so the two never compete for
  the same rows.
- `claude` is on PATH. No `ANTHROPIC_API_KEY` is set and none is required.

## Approaches considered

1. **Run the `claude` CLI as a subprocess (chosen).** Lua gathers the LSP
   context and pipes it, plus the source, to `claude -p --output-format
   stream-json` through `vim.system`. Pros: no plugin and no key; it uses
   the user's subscription; the backend is swappable. Cons: about 2s of CLI
   startup per call (measured: 2.1s for a trivial Haiku prompt with startup
   trimmed, against 7.4s with the user's hooks and MCP servers loading),
   and a dependency on the CLI's flags.
2. **Call the Anthropic HTTP API directly through `curl`.** About 2s faster
   per call, but it needs an API key billed separately and an SSE parser.
   Rejected.
3. **Use an existing AI plugin (for example codecompanion.nvim) as the
   transport.** Fails ADR 0004: a whole chat UI pulled in to use only its
   HTTP adapter. Rejected.

Within (1): **one streamed call per file**, not parallel calls per symbol.
Per-symbol calls would pay the startup cost N times, run into rate limits,
and lose the whole-file picture the overview needs.

The user picked (1). Record it as ADR 0016 ("LLM features run the `claude`
CLI as a subprocess"), since this is the first LLM feature in the config.

## Decided design

### Commands

| Command | Effect |
|---|---|
| `:Annotate` | Whole file: an overview note plus a note for each important symbol. Streams in. |
| `:Annotate!` | Same, but ignores and replaces the cache entry. |
| `:Annotate function` | Deep note for the function under the cursor: the full route trace and the logic walkthrough. Replaces that function's note. |
| `:'<,'>Annotate` | Deep note for the selected region, anchored above its first line. |
| `:Annotate clear` | Cancels any run, removes the notes, and deletes their cache entry. |
| `:AnnotateBackend [claude\|codex]` | Shows or selects the backend for new requests. |

Each scope runs as its own job. A buffer can have one whole-file job and one
deep job per function or region running at the same time. Re-running the
same scope cancels only that scope's in-flight job. A deep request partway
through a whole-file run does not interrupt the file run. When both produce
a note for the same symbol, the deep note wins. `:Annotate clear` and
wiping the buffer cancel all of the buffer's jobs. *(Builder's call,
confirmed during review.)*

### What the user sees

- **Compact (default):** one dim virtual line above each annotated symbol,
  `┊ <summary>`, indented to match the symbol. The summary is about 80
  characters at most.
- **Expanded:** while the cursor is inside a symbol's range, that symbol's
  note expands to the full `detail`, word-wrapped to the window width.
  Only one note is expanded at a time: the innermost symbol containing the
  cursor. This follows the diagnostics behavior the user already has
  (compact everywhere, expanded on the cursor line).
- **Overview:** the file overview sits above line 1. It is compact unless
  the cursor is on line 1.
- **Notes above line 1:** Neovim only draws virtual lines above row 0 when
  the window's `topfill` is set. This was verified on 0.12.7: they don't
  show on open or after `gg`, only after `<C-y>`. Whenever the window's
  `topline` is 1, the plugin sets `topfill` with `winrestview` so the
  overview and any note on a line-1 symbol show. It does this after
  rendering, on `CursorMoved`, and on `WinScrolled` when the view returns
  to the top. It never scrolls a window that isn't already at the top,
  and once the user scrolls down into those lines (`<C-e>` lowers
  `topfill` while `topline` stays 1) it leaves them scrolled until the
  view comes back to the top or the cursor moves onto line 1.
  *(Decided by the user: reveal it when at the top.)*
- **Stale:** when lines inside an annotated symbol's range change, its note
  switches to a stale highlight. It is not regenerated.
- **Progress:** a notification at the start ("Annotating…") and at the end
  ("Annotated 26 symbols in 17s", plus a count of any malformed lines that
  were skipped).

Mockup:

```
  ┊ POST /orders → OrdersController.create → here · idempotent charge
  def place_order(cart, key):
```

Expanded, with the cursor inside `place_order`:

```
  ┊ Reached from: POST /orders → OrdersController.create (controllers/orders.py:42)
  ┊ → here. Checks the idempotency key before the payment call so retried
  ┊ requests don't double-charge; the reduce builds a {sku: qty} map so
  ┊ duplicate lines merge.
  def place_order(cart, key):
```

### Context gathering (static tools only)

Everything is async; nothing blocks the UI.

1. **Symbols:** `textDocument/documentSymbol` gives functions, methods,
   classes and top-level constants, with their ranges. The ranges drive the
   cursor-expansion hit test.
2. **Incoming calls:** for each function or method,
   `textDocument/prepareCallHierarchy` and then `callHierarchy/incomingCalls`,
   walked up 3 levels for a whole file and 5 levels for `:Annotate function`.
3. **Outgoing calls:** `callHierarchy/outgoingCalls`, 1 level down, limited to the workspace.
4. **Roots:** a chain stops at a caller with no callers of its own, usually
   a framework entry point. Include that root's own source lines: its
   definition start plus the lines just above it, so decorators such as
   `@app.post("/orders")` are captured. Also include the lines around its
   references, so registrations such as `router.post('/orders', handler)`
   are captured. These lines let the model name the route without searching
   the repo.
5. **Fallback:** when a server has no `callHierarchyProvider` (lua_ls, for
   example), use `textDocument/references` and list each reference with its
   location and line text. With no LSP attached at all, send the file
   alone. When the time budget expires, mark the unfinished entries as
   context incomplete.

Pinned capabilities (checked on a booted instance): pyright and ts_ls
advertise `callHierarchyProvider = true`, and lua_ls does not.

### Request to the model

- **Input:** the context section followed by the source with line numbers,
  piped to stdin. The prompt lives in the module as data and carries a
  `PROMPT_VERSION`.
- **Output contract:** JSON Lines, one object per line:
  `{"line": <1-based line of the symbol's first line, 0 for the overview>,
  "symbol": "<name>", "summary": "<≤80 chars>", "detail": "<2–5 sentences>"}`.
- **Anchoring:** each note is placed on `line`, after checking that
  `symbol` appears within ±3 lines of it; the note moves to the line where
  it actually appears. Notes that cannot be anchored are dropped and
  counted.
- **Prompt rules:** the reader is experienced, so no basics. Cover
  connections first and include the end-user route when the context allows
  it. Explain idioms only when they are non-obvious; explain logic only for
  complex functions. Hedge any connection that is not backed by the
  supplied context. Skip trivial symbols and aim for roughly one symbol
  note per 20–30 lines in file mode. Output only JSON Lines.

### Backend

The backend is a data table with two entries: `argv(model, prompt) →
string[]`, and `parse(line) → { text = … } | { done = true } | { error =
… }`. Claude is the default:

```
claude -p <prompt> --model <model> --tools "" --strict-mcp-config
  --setting-sources "" --no-session-persistence
  --output-format stream-json --verbose --include-partial-messages
```

Verified stream shape: `{"type":"stream_event","event":{"type":
"content_block_delta","delta":{"type":"text_delta","text":…}}}` events
carry the text. A final line holds the result and `is_error`. Text deltas
are accumulated and split on `\n`, and each complete line is parsed as a
note as soon as it arrives. The process runs with the workspace root as its
working directory. The default model is `sonnet`. Measured on this machine: 17.6s and 26 notes for `review.lua`
(600 lines) with Sonnet, against 45s and 44 notes with Haiku, which was
wordier.

The Codex backend invokes `codex exec --json` in an empty temporary
directory with a read-only sandbox and shell tools, web search, plugins and
user configuration disabled. It parses completed assistant messages and
expects `turn.completed`. Its default model is `gpt-6-luna`.
`vim.g.annotate_models` can override either model.

A buffer has one active run. A new request cancels the previous one and
discards its provisional notes. Other buffers can run independently.

### Cache

- Stored in `stdpath('cache')/annotate/`, never in the repo.
- The entry is the buffer's whole note set: the overview, the file notes,
  any deep notes, and each note's stale flag. Each note's anchor is stored
  as its current line, read from the extmark.
- Keyed by the prompt version, backend, model, canonical worktree and file
  paths, and content. The cache uses the content saved to disk.
- **Write:** a successful run commits its notes. If the buffer has unsaved
  edits, the cache write waits for the next save.
  A successful file run replaces the previous file notes and keeps deep notes.
- **Re-key on save:** on `BufWritePost`, the note set is written under the
  new content's key, with current anchors and stale flags, and the old key
  is deleted. Notes survive edits: notes for changed symbols stay stale and
  the rest stay as they were. A note that arrives after its source snapshot
  has been edited is stale when it first appears.
- **Restore:** on `BufReadPost`, if an entry exists for the file's content,
  its notes render immediately with their stale flags. A file stays
  annotated until `:Annotate clear`, which deletes the entry under the
  current key. Content changed outside Neovim (for example by
  `git checkout`) has no matching entry, so nothing is restored.
- Connections can go stale when *other* files change, because the cache is
  keyed on this file. `:Annotate!` refreshes the file.

### Errors

- If the selected CLI is missing, show an error.
- If the process fails, omits its successful result, or returns zero valid
  notes, show an error and restore the last completed notes. A failed
  refresh preserves the completed cache entry.
- Malformed JSON lines are skipped and counted in the final notification.

### Tests

- **Fixture:** `tests/helpers/fake-annotate.py` stands in for both CLIs.
  It checks argv, logs requests, emits each CLI's events with a configurable
  delay, and supports injected failures. CI uses the fixture without
  credentials for either provider.
- **Pure functions:** the stream parser (partial deltas split across
  chunks), JSON Lines note parsing and anchoring, word wrap, context
  rendering, prompt building and cache keys.
- **Behavior, in a booted child:** notes appear as they stream; the
  innermost symbol expands when the cursor enters it and collapses when it
  leaves; edits mark notes stale; the cache restores on reopen; a save
  re-keys the cache and reopening shows the stale flags; a deep run partway
  through a file run replaces it; `topfill` reveals the
  notes above line 1; `!` bypasses the cache; `clear` cancels and removes the cache entry; a
  re-run cancels the previous one; error paths.
- **LSP integration:** a tiny Python project and a tiny TS project, each
  with a decorated or registered handler → service → target. Assert that
  the gathered context contains the chain and the root's
  decorator/registration line.
- **CI gap (found in review):** CLAUDE.md says CI installs pyright and
  typescript-language-server, but `.github/workflows/ci.yml` does not
  install them (it installs only fzf, ripgrep, tree-sitter-cli and
  Worktrunk). The existing pyright test (`tests/test_lsp.lua:294`) therefore
  always skips in CI. The plan adds `npm install -g pyright typescript
  typescript-language-server` to CI. The new LSP tests self-skip locally
  when a server is missing, matching the existing tests, and so run for
  real in CI. The lua_ls fallback test self-skips because CI doesn't
  install lua_ls. *(Builder's call.)*
- **Config-state assertions:** the command exists, the highlight groups
  exist, and the backend argv matches.

### Docs

- ADR 0016: the CLI subprocess over the API, and one call per file.
- README: what the user types and sees. No module names.
- CONTEXT.md: add **Annotation**, a model-written note attached to a symbol
  as virtual text, compact until the cursor enters the symbol.

## Left to the builder

- How to split the work across helper modules.
- Exact caps on fan-out and budget for whole-file context (callers per
  level, total LSP time, context size), chosen so gathering takes under
  about 1.5s on a 600-line file. On timeout, send what has been gathered.
- Highlight group names and default links (for example
  `AnnotateNote`→`Comment`, `AnnotateStale`→`NonText`).
- Exact prompt wording, as long as it follows the prompt rules above.
- Whether a statusline progress indicator would beat the notifications. The
  notifications are the floor.
