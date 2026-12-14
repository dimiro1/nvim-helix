# Fennel features use native Neovim modules

Use Neovim's filetypes, buffer variables, commands, and events directly.
Fennel compiles ahead of time, so startup, plugins, and tests can keep using
`require('config.…')` without loading a compiler.

## Conventions

- Start each source file with a short note about its role. Explain why
  the file exists and leave individual functions to their docstrings.
- When moving a whole feature to Fennel, keep its state, functions, and
  augroup together. Lua callers keep their existing module path and API.
- Define functions lexically and end the file with an explicit export
  table, e.g. `{: setup : toggle :is_open open?}`. Internal calls use the
  local names directly.
- Put a docstring immediately after the parameter vector of a named
  function, macro or `async-fn` task. Describe the result, side effect or
  surprising case a caller needs to know. Use comments inside the body
  when the reason for an implementation choice deserves explanation.
- Use `setup()` to register native commands and hooks. Repeating setup
  should preserve user choices and leave one copy of each handler.
- Keep shared dependencies visible at the top of a module. Move a
  dependency into a function when doing so lets another operation run
  independently. For example, all GitHub requests use the async helper,
  while only origin discovery needs Git.
- Prefer ordinary functions until repeated declarations justify a macro.
  The existing `augroup` macro handles callback registration and prevents
  an incidental return value from removing a handler.

## Startup order

[Startup](../../fnl/init.fnl) sets the leaders and editor options before
loading plugins. It applies the colorscheme after plugin setup so the
theme can override plugin defaults. The remaining setup calls are
ordinary Fennel expressions. Each feature finishes setup before the next
call runs. Use `lazy-call` for dependencies needed only on a later event.

The [startup tests](../../fnl/tests/test_startup.fnl) trace this order,
invoke the two first-visit callbacks and start Neovim from another
directory using the absolute path to the generated entry point.

## Where state belongs

Keep each choice with the Neovim object that owns it. A toggle is an
ordinary command. Its implementation depends on the events it controls.

- Terminal background sync uses a module-local flag. Disabling it removes
  its augroup and restores the terminal color only if it set one.
- Reference highlighting attaches when an LSP client supports it. A
  buffer-local command records the user's choice in `vim.b[buf]`. The last
  supporting client leaving clears highlights and removes the command.
  A later attachment respects a manual opt-out.
- Go's save hook and source/test shortcut follow the buffer's filetype.
  The floating terminal's Ctrl-o mapping belongs to the terminal buffer.

## Keymap ownership

[Global shortcuts](../../fnl/config/keymap_specs.fnl) share one `defkeys`
declaration so duplicate mode and key pairs fail at compile time. Keep
both shortcuts for each numbered split visible there. The Ctrl-w form
uses Normal mode, while Ctrl-digit also works in Insert and Terminal
mode. A new declaration syntax would hide that distinction.

[Split navigation](../../fnl/config/windows.fnl) works with Neovim alone.
It reads the layout and count when invoked and installs no mappings.
[Key callbacks](../../fnl/config/keymap_actions.fnl) load it on demand.
The [standalone checks](../../fnl/test_keymap_specs.fnl) exercise the
actions before registering any shortcuts.

Features own keys whose lifetime follows a buffer or popup. Plugins that
generate mappings from a prefix keep that prefix in their setup options.
Global registration removes only `gr` extensions whose callbacks come
from Neovim's defaults. Recheck that source when upgrading Neovim.

## Shared tools

Keep process calls and their result formats in shared modules. Features
decide when to run them and how to present the result.

- [Git](../../fnl/config/git.fnl) handles synchronous and asynchronous
  queries, raw paths and the worktree registry. The statusline reads
  HEAD on buffer events without launching a process. Review-specific
  refs and snapshots stay in `config.review.git`.
- [GitHub](../../fnl/config/github.fnl) resolves origin and sends REST
  and GraphQL requests through `gh`. Both request functions accept the
  repository host and name directly. The [workflow checks](../../fnl/test_workflows.fnl)
  exercise a saved fork before making Git available for origin discovery.
  Reviews own the saved repository, stack pagination and the decision to
  approve a specific commit.
- [Worktrunk](../../fnl/config/worktrunk.fnl) owns the `wt` protocol,
  including partial results and completion. Neovim alone can parse saved
  list and switch output. A failed hook can leave a usable checkout, so
  `switch_result` returns the path in the result alongside the diagnostic.
  Workspace commands own terminal prompts and the decision to switch or
  keep the current layout.

[Permalinks](../../fnl/config/permalink.fnl) keep host formats, path
encoding and line ranges together. Registering the command and building
a link from a supplied remote need only Neovim. For the current buffer,
`get` checks for a file and a Git root before loading `config.git`. It
checks the file for local changes only after building a link. The
[workflow checks](../../fnl/test_workflows.fnl) exercise the standalone
paths before making the Git module available.

Keep a tool specific to one feature with that feature. The
[explorer](../../fnl/config/explorer.fnl) owns its ripgrep scan and
[processes](../../fnl/config/processes.fnl) owns listener discovery with
`lsof` and `ps`. Both tasks need only Neovim and the
[async helper](../../fnl/config/async.fnl) to run their tools. The explorer
loads Git when filtering a directory and project functions when choosing
where to browse. The old `config.workflows` entry points forward calls to
the feature that owns the task.

## Pickers and workspace sessions

[Workspace sessions](../../fnl/config/worktrees.fnl) use only Neovim.
Switching changes the editor's working directory and replaces its listed
buffers. It respects `sessionoptions`, stores layouts under
`stdpath('state')/worktrees` and emits the [workspace events](0005-worktree-workspaces-on-native-sessions.md).
With no saved layout and no callback, the editor stays in the new directory.

Startup passes a file picker callback to `config.worktrees.setup`. A
caller can override it for one switch. The [picker registry](../../fnl/config/pickers.fnl)
loads when a picker runs. Its original `setup()` entry point still installs
the file picker for Lua callers if the workspace has no default yet.
Each `fzf` declaration pairs a public action with its prompt label, provider
method and optional function for building fresh options. Registering a
duplicate name fails on load. Key descriptions stay with the mappings.

The registry imports [picker UI](../../fnl/config/picker_ui.fnl) for
native menu labels and previews. Its `PROMPTS` table combines a copy of
those labels with the fuzzy picker prompts.
The command palette, explorer and Zoxide use that UI directly. It only
needs Neovim. Each feature supplies a row formatter, preview contents
and an action. `select_with_preview` owns the scratch buffer and releases
it on cancellation, a synchronous provider error or before invoking the
action. This lets the explorer open a nested menu with its own preview.
Menus without previews use `vim.ui.select` directly.

The registry resolves fzf-lua and delegated actions on demand. Buffer
and LSP pickers need no path lookup. File, grep and changed-file pickers
share [project paths](../../fnl/config/project.fnl) with the explorer.
Each invocation looks for the nearest `.git` file or directory above the
focused buffer. Outside Git, a directory buffer supplies its own root and
an ordinary file uses the editor's working directory. The explorer checks
the root again when a scan finishes so stale results stay closed.

Session identity stays anchored to the working directory. Opening a file
from another checkout can change where you search without changing which
layout gets saved. The old `config.worktrees.buffer_dir` and
`config.worktrees.workspace_root` functions load the project module only
when called. The project module itself needs only Neovim.

A standalone registry would need providers for commands, directories,
recent projects and worktrees. A standalone session plugin would need to
document how it handles existing buffers, session storage and the editor's
working directory.

Run `make test-fennel` to check the [dependency boundaries](../../fnl/test_picker_dependencies.fnl)
in clean Neovim. The test allows each module to import only the modules
needed for the behavior under test.

## Worktrunk commands and review workspaces

[Worktrunk commands](../../fnl/config/worktrunk_command.fnl) use the
Worktrunk adapter for CLI calls and the workspace module for sessions.
The [worktree menu](../../fnl/config/worktree_picker.fnl) can format status
and align checkout labels using Neovim alone. Its `pick` action asks
Worktrunk for entries and sessions for the active root. Labels compare
paths against that root, following symlinks while preserving the original
paths for display and selection. Only a nonempty selection menu needs the
shared prompt from `config.picker_ui`. Choosing a row switches sessions.

The terminal and Worktrunk share a [window opener](../../fnl/config/float.fnl).
Each owns its buffers. The adapter loads Git for checkout completion and
session cleanup. Other completions and the synchronous list use `wt`
directly. Only review tasks that run `wt` load the async helper through
this adapter. A standalone command plugin would need a session provider,
the menu and window helpers, and the Git registry.
Managed switches also assume a POSIX shell and a writable temporary directory.

[Review commands](../../fnl/config/review.fnl) coordinate these operations.

- [State](../../fnl/config/review/state.fnl) identifies the current review
  from the workspace and Git common directory. Changing directories records
  stack progress and exiting saves the layout. Reopening a prepared review
  checks the repository and branch locally. `ReviewOpen` builds the browser
  URL from the saved repository and PR number.
- [Stack navigation](../../fnl/config/review/stack.fnl) validates positions
  and chooses an open PR from ordinary tables. [GitHub requests](../../fnl/config/review/github.fnl)
  fetch the pages and snapshots. Before approval the command verifies the
  checkout, then the GitHub module verifies both commit IDs and pins the
  approval to the reviewed head.
- [Checkout management](../../fnl/config/review/worktree.fnl) verifies
  Worktrunk before creating, relocating or removing a checkout. A failed
  check leaves the editor in place. [Refresh](../../fnl/config/review/refresh.fnl)
  updates the current checkout using Git and GitHub alone.

A standalone review plugin would need a session provider for switching,
saving, relocating and removing layouts. The stack and GitHub modules can
run without a session provider. The [clean Neovim checks](../../fnl/test_picker_dependencies.fnl)
exercise these boundaries with a simulated GitHub API.

[Startup](../../fnl/init.fnl) passes the changed-file picker as
`on_first_visit`. Without that option a fresh review follows the workspace
default. Calling `setup()` again preserves the chosen callback. Restoring
a saved session skips both pickers.

## Statusline

The [layout](../../fnl/config/statusline/layout.fnl) renders a snapshot
with Neovim and the [style module](../../fnl/config/statusline/style.fnl).
Each `field` call records display order and minimum width together. Each
`mode` call indexes one badge by its label and Vim mode codes. These local
functions run once when the modules load and reject duplicate declarations.
The redraw path uses the resulting lookups.

The [controller](../../fnl/config/statusline.fnl) collects live data.
Calling `setup({ git = false, breadcrumbs = false })` needs only the three
statusline modules. With Git enabled, setup and buffer events cache HEAD
and the worktree name. Synchronous Git reads do not load the async helper.
Breadcrumbs supply the current trail and separator when enabled. Zoom and
mini.diff contribute through native events and buffer state.

The [standalone check](../../fnl/test_statusline.fnl) runs in clean Neovim
with an empty tool path. It checks the width cutoffs, renders the installed
statusline and switches the two integrations independently.

## Language servers

[Startup](../../fnl/init.fnl) selects modules by file stem. Each
[language](../../fnl/config/languages/) owns its server name, native
configuration and any setup and teardown hooks. The [LSP core](../../fnl/config/lsp.fnl)
resolves the whole list and checks for duplicate names before disabling
removed servers. It registers the selection alphabetically and enables
the servers together. A standalone caller starts with an empty selection.
Old Lua helper names resolve through the selected modules' `legacy` tables.
New callers can require a language directly without enabling its server.

Pyright chooses the project interpreter once per client in `on_init`.
Java's `BufReadCmd` must handle `jdt://` before the reader sets the
filetype, so the hook follows the Java server selection. TypeScript,
Fennel and Lua need only server settings.

Completion and reference highlighting apply to capable clients, including
those attached by other plugins. Changing either setting updates existing
buffers. The [highlight module](../../fnl/config/document_highlight.fnl)
loads on demand and preserves each buffer's opt-out. Hover uses Neovim's
own request with optional Escape mappings.

The [standalone check](../../fnl/test_lsp.fnl) exercises partial setup,
selection changes and live buffers without launching external servers.

## Annotations

The [controller](../../fnl/config/annotate.fnl) owns one request per buffer.
It cancels that request on unload and leaves other buffers alone. Restoring
saved notes uses the cache and renderer without loading context gathering
or the CLI runner. Cache keys include the backend, model and prompt version.

- [Context gathering](../../fnl/config/annotate/context.fnl) uses an attached
  symbol provider when available. Only that path loads the temporary LSP
  document manager. Selected lines skip LSP lookups. A file can be annotated
  without a server. A function needs an enclosing LSP symbol or Tree-sitter
  node.
- [Prompt construction](../../fnl/config/annotate/prompt.fnl) accepts source
  lines and context as data. The [CLI runner](../../fnl/config/annotate/process.fnl)
  accepts a request and two callbacks. Neither needs the current buffer.
  Only fresh requests need a [model CLI](0016-llm-features-run-the-claude-cli.md).
- The [renderer](../../fnl/config/annotate/render.fnl) owns extmarks and edit
  listeners. The controller handles window events and saves completed notes
  under Neovim's cache directory.

A standalone plugin can ship the compiled controller and its
`config.annotate.*` modules and call `setup()`. Building from Fennel also
requires the shared `command!` and `augroup` macros. The
[command tests](../../fnl/tests/test_annotate.fnl) exercise cache recovery
with an empty tool path and no user configuration.

## Interactive commands

`command!` registers a native callback directly. The description becomes
`desc` and an optional `:buffer` selects Neovim's buffer-local API. All
other options pass through to Neovim. For example, `:WtRemove!` reads
`fargs` and `bang` from the same callback argument. The Go and LSP toggles
use `:buffer` to limit their scope.

`defcommand` binds a pair of functions. `setup` registers a native Ex
command through `command!`. Its description doubles as the docstring
for `run`. That function takes the raw argument and returns the body's
result, so Lua callers can await a task directly. Only the interactive
entry point prompts.

- `[]` accepts no argument. `[path {:complete :file}]` requires one and
  uses Neovim's file completion.
- `[port {:parse parse-port :prompt "Kill port: "}]` makes the argument
  optional at the command line. The parser returns a value or
  `(values nil message)`. Errors stop before the command body runs.
- `[words {:nargs "*"}]` binds Neovim's `fargs` list, preserving escaped
  spaces. `:Z` opens the picker for an empty list and passes search terms
  directly to Zoxide otherwise. Use `"+"` to require at least one term.
  Lua callers pass a list to `run` directly.

The [command palette](../../fnl/config/commands.fnl) uses Neovim alone
to list commands and read help. Each lookup checks buffer-local commands
before global ones so the description matches the command Neovim runs.
Help entries are cached by name. When there is no entry, `docs` uses
the current description or definition. Only `pick` loads the preview UI.

`config.review` uses `defcommand` for the two commands that parse numbers.
Its six argument-free commands pass their functions straight to
`nvim_create_user_command`.

## Filetype plugins

`fnl/ftplugin/go.fnl` compiles to `after/ftplugin/go.lua`. Neovim applies
its own Go defaults first, including real tabs. The filetype plugin loads
[Go editing tools](../../fnl/config/go.fnl) independently of the LSP
configuration. Selecting gopls leaves these tools unloaded. Existing
callers of `config.languages.go` load them on the first helper call.

The buffer-local source/test command and mapping work without a server.
A single `BufWritePre` callback asks gopls to organize imports before
requesting formatting from attached providers.
The save hook follows the buffer's filetype, including after `:setfiletype`.
Cleanup runs through `b:undo_ftplugin` when the filetype changes and
`BufUnload` when the buffer leaves memory.

The source for a generated module lives in `fnl/config/`. Keep its Lua
output under `lua/config/` alongside the handwritten modules. Move features
individually as they change and test through the same entry points.
