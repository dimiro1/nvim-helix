# Neovim configuration roadmap

Work through one feature at a time. Reorder or split items as we learn from
using the configuration. Check an item off after its behavior and tests agree.

## Next

- [ ] **Configuration cleanup** — review the whole config one feature at
  a time, including handwritten Lua and Fennel. Remove dead code, simplify
  repeated logic, and add or update docstrings where needed. Keep comments
  that explain implementation choices. Regenerate Lua from its sources
  and verify behavior after each change.
  - [x] Retire the old glossary and assistant instructions. Keep the workspace
    definition in the worktree ADR and link annotation tests to the CI workflow.
  - [x] **Review declarative configuration for readability.** Compare a
    real edit using direct calls, a table or a small DSL. What gets easier
    to read or change? Which mistakes does it prevent? Weigh those gains
    against the syntax and implementation we would need to maintain.
    - [x] Keep [editor defaults](fnl/config/options.fnl) as direct `vim.o`
      assignments and `vim.opt` appends. The options DSL saved little and
      Neovim already validates the settings during the build.
    - [x] Declare Pyright's callback in its [server table](fnl/config/languages/python.fnl).
      Register each server once in a stable order before enabling the group.
    - [x] Keep [plugin setup](fnl/config/plugins.fnl) in startup order.
      Call each Mini module directly and share the rule for matching
      whole words in `mini.hipatterns`.
    - [x] Remove the retired file explorer migration. Load the declared
      packages directly and verify the active plugin names and sources.
    - [x] Review the [Go filetype hooks](fnl/config/go.fnl).
      Keep setup and cleanup together. Preserve replacement commands and
      mappings on filetype changes and the formatting choice on reload.
    - [x] Declare preview contents alongside row labels in the command
      palette, explorer and Zoxide. Let [picker UI](fnl/config/picker_ui.fnl)
      manage the scratch buffer for each open menu.
    - [x] Declare each statusline [field and minimum width](fnl/config/statusline/layout.fnl)
      together. Link [mode labels and highlight sources](fnl/config/statusline/style.fnl)
      once and reject duplicate declarations.
    - [x] Choose [languages and shared LSP behavior](fnl/init.fnl) at startup.
      Keep server names, native settings and hooks in each language module.
    - [x] Declare each [fuzzy picker](fnl/config/pickers.fnl) with its
      prompt, provider and options. Keep key descriptions with the bindings
      and resolve project roots when the picker opens.
    - [x] Keep startup as ordered setup calls and apply the colorscheme
      directly. Use `lazy-call` for actions that can wait for a first visit.
  - [x] **Review feature boundaries for standalone plugins.** Keep
    [shared dependencies explicit](docs/adr/0017-fennel-feature-modules.md#conventions)
    and isolate operations that are useful on their own.
    - [x] Map [picker and workspace dependencies](docs/adr/0017-fennel-feature-modules.md#pickers-and-workspace-sessions).
      Let startup supply the first-visit callbacks. Share prompts and
      previews without loading the registry from its own actions.
    - [x] Check [sessions, previews and picker setup](fnl/test_picker_dependencies.fnl)
      in `nvim --clean` with only their declared dependencies.
    - [x] Load picker actions on demand. Check that buffer and LSP pickers
      work without workspace sessions or a worktree menu.
    - [x] Separate [stack navigation](fnl/config/review/stack.fnl), GitHub
      requests and checkout management. Reopen prepared PR reviews locally
      and require Worktrunk only to create, relocate or remove a checkout.
    - [x] Keep [global mappings](fnl/config/keymap_specs.fnl) together
      and buffer-local keys with their features. Verify [split actions](fnl/config/windows.fnl)
      independently and preserve custom `gr` shortcuts on reload.
    - [x] Make [startup choices](fnl/init.fnl) explicit. Select the theme
      after plugin setup and pass lazy first-visit callbacks to workspaces
      and reviews. [Check](fnl/tests/test_startup.fnl) that startup leaves
      the picker registry, worktree menu and preview helpers unloaded.
    - [x] Share [project paths](fnl/config/project.fnl) between file search
      and the [explorer](fnl/config/explorer.fnl). Verify they follow the
      focused buffer without loading sessions or moving the active worktree.
    - [x] Register and [format permalinks](fnl/config/permalink.fnl) with
      Neovim alone. [Verify](fnl/test_workflows.fnl) that unnamed buffers
      and files outside a repository need no Git module.
    - [x] Keep [command discovery and help](fnl/config/commands.fnl)
      usable without picker UI. Respect buffer-local overrides and
      [check the preview through Space ?](fnl/tests/test_commands.fnl).
    - [x] Format [worktree labels and status](fnl/config/worktree_picker.fnl)
      with Neovim alone. Check the current marker through symlinks and
      [exercise Space W](fnl/tests/test_worktrees.fnl) in a real checkout.
    - [x] Parse [Worktrunk](fnl/config/worktrunk.fnl) list and switch
      results with Neovim alone. [Verify](fnl/test_picker_dependencies.fnl)
      Git completion and preserve both the path and the error on hook failure.
    - [x] Send [GitHub requests](fnl/config/github.fnl) for a known
      repository without loading Git. [Check](fnl/test_workflows.fnl)
      the fork's host and origin discovery separately.
    - [x] Review [Worktrunk commands and review workspaces](docs/adr/0017-fennel-feature-modules.md#worktrunk-commands-and-review-workspaces).
      Share the native menu and floating window, pass the review picker
      at startup and verify both workflows in clean Neovim.
    - [x] Review [annotation dependencies](docs/adr/0017-fennel-feature-modules.md#annotations).
      Restore cached notes without loading context gathering or the CLI
      runner. Load temporary document handling only for LSP lookups.
    - [x] Keep ripgrep scans in the explorer and listener lookups in
      processes. [Check both tasks](fnl/test_workflows.fnl) with only
      the shared async helper and preserve the original Lua entry points.
    - [x] Make [statusline integrations](docs/adr/0017-fennel-feature-modules.md#statusline)
      optional. [Verify](fnl/test_statusline.fnl) rendering in clean Neovim,
      width cutoffs and enabling Git and breadcrumbs independently.
    - [x] Isolate [language servers](docs/adr/0017-fennel-feature-modules.md#language-servers).
      [Check](fnl/test_lsp.fnl) partial selection, server removal and changing
      completion and reference highlights in attached buffers.
  - [ ] **Minimize handwritten Lua.** Work through the [inventory](#handwritten-lua).
    Move each file to Fennel unless there is a specific reason it must stay
    handwritten. Document that reason for every exception.
  - [x] Give each source file a short note explaining its purpose.
  - [x] Add docstrings to named Fennel functions and macros, including
    keymaps, autocommands, processes, terminal colors and Zoxide.
  - [x] **Shared modules** — centralize [Git](fnl/config/git.fnl),
    [GitHub](fnl/config/github.fnl) and [Worktrunk](fnl/config/worktrunk.fnl)
    operations. Keep workflow decisions and UI behavior with each feature.

- [x] **Keep unit test macros small and readable.** Use [`deftest`](fnl/tests/macros.fnlm)
  across the Fennel MiniTest suites. Leave groups and hooks to MiniTest.
  Use [`eventually`](fnl/tests/helpers/expect.fnl) for changing values such
  as the [command line](fnl/tests/test_commands.fnl) after a picker closes.

## Handwritten Lua

The build generates `init.lua` and all files under `lua/config/`, `colors/`
and `after/ftplugin/`. Edit the Fennel sources or the Modus palette generator
for changes there.

- [x] Keep [the palette generator](scripts/modus_palettes.lua) in Lua.
  Neovim's built-in LPeg reads the upstream Emacs Lisp as data, including
  syntax Fennel cannot read. Refreshing palettes needs only Git and Neovim.
- [x] Compile the [optional GitHub stack check](fnl/scripts/test_review_live.fnl)
  to its existing Lua path. Verify stack order and cleanup offline with the
  same fixtures as the review commands.
- [x] Compile the keymap, autocommand and workflow checks from Fennel
  into temporary Lua files. Run each in a clean Neovim with `make test-fennel`.
- [x] Compile all 33 MiniTest suites from [Fennel](fnl/tests). Share the
  [editor setup](fnl/tests/helpers/editor.fnl) across 18 suites, including
  [options](fnl/tests/test_options.fnl). Keep one named test per behavior
  and a fresh child per editor test.
  - [x] Move the four suites that run in the parent editor to Fennel
    (`async`, `git`, `annotate_stream`, `modus_palettes`). Call the modules
    directly, as in the [Git tests](fnl/tests/test_git.fnl).
  - [x] Compile the [startup](fnl/tests/test_startup.fnl) and
    [terminal](fnl/tests/test_terminal.fnl) suites. Replace embedded Lua
    in the options tests with native calls and `child.lua_func`.
  - [x] Compile the [editing](fnl/tests/test_editing.fnl) and
    [text object](fnl/tests/test_textobjects.fnl) suites. Use child editor
    APIs for text, keys and registers. Check each parser independently.
  - [x] Compile the [command palette](fnl/tests/test_commands.fnl) suite.
    Run help extraction and deduplication in the parent and check the
    preview and command line through `Space ?` in a fresh editor.
  - [x] Compile the [picker tests](fnl/tests/test_pickers.fnl). Keep the
    expected fzf-lua methods together and exercise grep and mode switching
    through the real keyboard shortcuts.
  - [x] Compile the [explorer](fnl/tests/test_explorer.fnl), [zoom](fnl/tests/test_zoom.fnl)
    and [Zoxide](fnl/tests/test_zoxide.fnl) suites. Exercise delayed scans,
    session restores and isolated directory rankings.
  - [x] Compile the [Go](fnl/tests/test_go.fnl), [breadcrumbs](fnl/tests/test_breadcrumbs.fnl)
    and [Claude](fnl/tests/test_claude.fnl) suites. Exercise save hooks, parser
    recovery and terminal restarts across worktrees.
  - [x] Compile the [terminal background](fnl/tests/test_termbg.fnl) and
    [Anysphere](fnl/tests/test_anysphere.fnl) tests. Capture terminal writes
    in the child and read the actual highlight groups through Neovim's API.
  - [x] Compile the [annotation cache](fnl/tests/test_annotate_cache.fnl),
    [permalink](fnl/tests/test_permalink.fnl) and [process](fnl/tests/test_processes.fnl)
    suites. Isolate cache files and clipboard writes, and verify the listener
    belongs to the test before sending a signal.
  - [x] Compile the [Modus](fnl/tests/test_modus.fnl), [Redshift](fnl/tests/test_redshift.fnl)
    and [statusline](fnl/tests/test_statusline.fnl) suites. Compare rendered
    colors, exported themes and statusline segments with their expected values.
  - [x] Compile the [plugin](fnl/tests/test_plugins.fnl), [keymap](fnl/tests/test_keymaps.fnl)
    and [LSP](fnl/tests/test_lsp.fnl) suites. Exercise live mappings, plugin
    behavior and language server attachment in isolated editors.
  - [x] Compile the annotation [commands](fnl/tests/test_annotate.fnl),
    [context](fnl/tests/test_annotate_context.fnl) and [renderer](fnl/tests/test_annotate_render.fnl)
    suites. Share the waits for CLI startup, streaming marks and completion.
  - [x] Compile the [worktree](fnl/tests/test_worktrees.fnl) and
    [review](fnl/tests/test_review.fnl) suites. Exercise local Git checkouts,
    Worktrunk and the fixture-backed GitHub CLI in child editors.
  - [ ] Review the two remaining handwritten test helpers. The
    [contrast helper](tests/helpers/contrast.lua) runs while building themes.
    The [review fixture](tests/helpers/review.lua) loads in child editors
    and must work across restarts.
  - [x] Keep `tests/fixtures/annotate/lua/mod.lua` as Lua source because
    the annotation tests analyze the file itself.

## Backlog

- [ ] **Decide whether to commit generated Lua.** Compare keeping the
  compiled files in Git with building them on checkout. Consider fresh
  installs, compiler availability, CI, review diffs and stale output.
  Record the decision and update the build and contributor instructions
  together. This decision only covers compiler output.

## Ideas to evaluate

- [ ] Preview generated Lua in a scratch split when editing Fennel.
- [ ] Try contextual key groups with which-key and existing Neovim commands
  if an everyday workflow would benefit. Avoid introducing a mode framework.

## Completed

- [x] Use [source-aware macro errors](docs/fennel-idioms.md#point-macro-errors-at-the-offending-declaration)
  for events, mappings, themes and highlights. [Check locations](fnl/test_macro_errors.fnl)
  with invalid multiline declarations.
- [x] **Language configuration** — review all six [server modules](fnl/config/languages/).
  Load [Go editing tools](fnl/config/go.fnl) from the [Go ftplugin](fnl/ftplugin/go.fnl).
  Keep Pyright initialization and the Java class reader with their servers.
  Leave completion, hover and reference highlights in the [LSP setup](fnl/config/lsp.fnl).
- [x] Use [`vim.log` for background failures](doc/config-fennel.txt).
  Log failed Zoxide visits, invalid annotation cache entries and cleanup
  failures. Keep actionable errors in `vim.notify` and omit private content.
- [x] Compile Fennel to Lua ahead of time and check generated files in CI.
- [x] Generate `init.lua` from [the startup configuration](fnl/init.fnl).
  Declare feature setup order in one list. Verify Neovim can start from
  another directory with `-u /path/to/init.lua` and find plugins, parsers
  and filetype defaults.
- [x] Enable Fennel editing, highlighting, indentation, and language support.
- [x] Add macros for keymaps, events, commands, async tasks, and highlights.
- [x] Define [Anysphere](fnl/config/themes/anysphere.fnl) with
  [deftheme](fnl/config/highlights.fnlm). Check palette roles and all
  16 terminal colors before generating the native colorscheme entry.
  At runtime the entry needs only the compiled theme and the shared
  [theme loader](fnl/config/themes/core.fnl). Preserve the original
  `config.anysphere` import and [palette license](docs/anysphere-LICENSE).
- [x] Share one [Modus and Standard declaration](fnl/config/themes/modus.fnl)
  across 14 palettes. Preserve the upstream generator, variant order,
  backgrounds, highlights and ANSI colors. [Validate and generate](fnl/build_themes.fnl)
  each native colorscheme before installing the compiled files.
- [x] Define [Redshift and Midnight](fnl/config/themes/redshift.fnl) with
  `deftheme`. Keep contrast checks in the build. Verify both variants can
  load without the [export code](fnl/config/redshift.fnl) and reproduce
  the five Ghostty, Zed and Sublime Text files.
- [x] Use `async-fn` for named tasks and move [async process helpers](fnl/config/async.fnl)
  to Fennel. Verify cancellation and main-loop callbacks.
- [x] Migrate the [directory explorer](fnl/config/explorer.fnl). Ignore
  superseded scans and results from another window or workspace.
- [x] Migrate [Git permalinks](fnl/config/permalink.fnl). Verify line
  ranges, filename escaping, completion and browser errors.
- [x] Migrate [pickers](fnl/config/pickers.fnl). Check workspace roots,
  binary file handling and scratch buffer cleanup.
- [x] Fix `Space /` stalling at zero results by syncing fzf-lua to the
  lockfile. [Test](fnl/tests/test_pickers.fnl) typing after a pause, switching
  search modes with `Ctrl-g` and opening the matching line.
- [x] Migrate the [command palette](fnl/config/commands.fnl). Share picker
  preview cleanup and verify command help, cancellation and prefill.
- [x] Move [editor options](fnl/config/options.fnl) and command-line
  completion together. Keep completion hooks and flags unique on reload.
- [x] Move [plugin setup](fnl/config/plugins.fnl) and Tree-sitter hooks
  together. Check [GitHub declarations](fnl/config/pack.fnlm) at compile
  time and preserve the native package list, order and pins.
- [x] Move [LSP setup](fnl/config/lsp.fnl) and its hooks together. Verify
  server attachment, completion, hover cleanup, Python environments and
  Java class navigation.
- [x] Split server settings and language-specific helpers into
  [language modules](fnl/config/languages/). Use the same Lua settings
  for the editor and `make check`.
- [x] Migrate the [annotation cache](fnl/config/annotate/cache.fnl).
  Preserve cache keys and saved notes. Keep the old entry if a write fails.
- [x] Migrate [annotation streams](fnl/config/annotate/stream.fnl).
  Check partial UTF-8 input, malformed events and both backend protocols.
- [x] Separate [context gathering](fnl/config/annotate/context.fnl),
  [temporary LSP documents](fnl/config/annotate/documents.fnl) and
  [prompt construction](fnl/config/annotate/prompt.fnl). Verify overlapping
  requests, timeouts, cancellation and source line numbering. A lookup
  under `nvim --clean` needs only those modules and the shared annotation
  [path resolver](fnl/config/annotate/path.fnl).
- [x] Migrate [annotation rendering](fnl/config/annotate/render.fnl).
  Check buffer switching without loading the rest of the configuration,
  restore notes at their edited positions after a failed run and preserve
  deep notes when refreshing a file.
- [x] Keep annotation commands and events in the [controller](fnl/config/annotate.fnl).
  Separate [range tracking](fnl/config/annotate/ranges.fnl) and
  [process handling](fnl/config/annotate/process.fnl). The generated
  controller loads only its own package. Creating notes requires a model
  CLI. Cache recovery works without one. A standalone source build still
  needs the shared `command!` and `augroup` macros.
- [x] Migrate [breadcrumbs](fnl/config/breadcrumbs.fnl). Recognize named
  Fennel forms, tasks and commands. Reuse the last successful lookup
  across redraws. The module needs only Neovim and a Tree-sitter parser
  for the current language. A missing parser leaves the trail empty.
- [x] Separate [statusline events](fnl/config/statusline.fnl),
  [layout](fnl/config/statusline/layout.fnl) and [colors](fnl/config/statusline/style.fnl).
  Cache Git metadata and LSP progress outside redraws. Move the last
  event groups into their feature and retire the shared autocommands module.
  Git and breadcrumbs default to enabled. Workspace switching, zoom and
  mini.diff are optional.
- [x] Use native Neovim scopes for Go, LSP highlights, and terminal colors.
- [x] Migrate the floating terminal, Zoxide, port lookup, and PR reviews.
- [x] Write the [user guide](doc/config-guide.txt) and
  [configuration guide](doc/config-fennel.txt).
- [x] Consolidate [global keymaps](fnl/config/keymap_specs.fnl) in Fennel.
  Keep buffer-local keys with their feature and plugin options in plugin setup.
- [x] Keep [Zoom](fnl/config/zoom.fnl) and its workspace save hook together.
  Verify that returning to a workspace restores the split and latest file.
- [x] Move workspace enter and leave hooks into [Claude](fnl/config/claude.fnl).
  Preserve one pending restart when setup runs during a workspace switch.
- [x] Register [Worktrunk commands](fnl/config/worktrunk_command.fnl) with
  `command!`. Preserve completion, escaped paths and hook prompts. Match
  both the checkout path and the error when a hook fails.
- [x] Move [workspace switching and sessions](fnl/config/worktrees.fnl)
  to Fennel. Verify existing layouts, unsaved edits, missing destinations,
  session relocation and the order of workspace events.
- [x] Migrate the [Worktrunk adapter](fnl/config/worktrunk.fnl) to Fennel.
  Keep the checkout path alongside a failed hook's error and limit Git
  and Worktrunk completion waits to 150 ms.

## For each change

Open each source file with one sentence explaining why it exists.
Prefer ordinary functions and Neovim APIs. Use macros when they clarify
a recurring pattern or catch meaningful errors. Give named Fennel
functions and macros a docstring after the parameter vector. Keep inline
comments for local implementation decisions.
Keep the public Lua entry points and update the guides when usage
changes. Rebuild with `make fennel`, run `make test-fennel`, `make check`, and
the relevant Neovim tests. Include generated files with their sources.
