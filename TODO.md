# Neovim configuration roadmap

Work through one feature at a time. Reorder or split items as we learn from
using the configuration. Check an item off after its behavior and tests agree.

## Next

- [ ] **Configuration cleanup** — review the whole config one feature at
  a time, including handwritten Lua and Fennel. Remove dead code, simplify
  repeated logic, and add or update docstrings where needed. Keep comments
  that explain implementation choices. Regenerate Lua from its sources
  and verify behavior after each change.
  - [ ] **Minimize handwritten Lua.** Inventory the remaining Lua files.
    Move each to Fennel unless there is a specific reason it must stay
    handwritten. Document that reason for every exception. Track generated
    Lua separately from this audit.
  - [ ] **Finish the Fennel docstring pass** in keymaps, autocommands,
    processes, the terminal, terminal colors and Zoxide.
  - [x] **Shared modules** — centralize [Git](fnl/config/git.fnl),
    [GitHub](fnl/config/github.fnl) and [Worktrunk](fnl/config/worktrunk.fnl)
    operations. Keep workflow decisions and UI behavior with each feature.

## Backlog

- [ ] **Theme package and DSL** — group palettes, highlight declarations
  and shared theme helpers under `fnl/config/themes/`. Build on the existing
  [highlight macros](fnl/config/highlights.fnlm) to define themes and
  variants. Keep native `:colorscheme` names, contrast checks, palette
  generation and terminal exports working.
- [ ] **Decide whether to commit generated Lua.** Compare keeping the
  compiled files in Git with building them on checkout. Consider fresh
  installs, compiler availability, CI, review diffs and stale output.
  Record the decision and update the build and contributor instructions
  together. This decision only covers compiler output.
- [ ] **Feature ownership** — move the remaining groups out of the shared
  [autocommands module](fnl/config/autocmds.fnl) as their features move.
  Track LSP, annotations, statusline, command-line completion, and Tree-sitter.
- [ ] **Language configuration** — look for language-specific behavior
  that belongs in an after/ftplugin, following [Go](fnl/ftplugin/go.fnl).
  Keep shared LSP behavior in the LSP setup.
- [ ] **Navigation** — migrate pickers, the directory browser, and permalinks.
  Check picker roots, previews, and links to selected lines.
- [ ] **Annotations** — move one piece at a time, covering context, streaming,
  rendering, caching, and commands. Preserve cancellation and recovery.
- [ ] **Statusline** — separate rendering from state and event handling.
  Preserve breadcrumbs, workspace identity, progress, and diagnostics.
- [ ] **Infrastructure** — revisit options, plugin declarations, and LSP
  setup. Keep init.lua small and leave generated palettes to their generator.

## Ideas to evaluate

- [ ] Use [source-aware macro errors](docs/fennel-idioms.md) to pinpoint
  invalid event and highlight declarations.
- [ ] Preview generated Lua in a scratch split when editing Fennel.
- [ ] Try contextual key groups with which-key and existing Neovim commands
  if an everyday workflow would benefit. Avoid introducing a mode framework.

## Completed

- [x] Compile Fennel to Lua ahead of time and check generated files in CI.
- [x] Enable Fennel editing, highlighting, indentation, and language support.
- [x] Add macros for keymaps, events, commands, async tasks, and highlights.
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

Prefer ordinary functions and Neovim APIs. Use macros for repeated declarations
or checks. Give named Fennel functions and macros a docstring after the
parameter vector. Keep inline comments for local implementation decisions.
Keep the public Lua entry points and update the guides when usage
changes. Rebuild with `make fennel`, run `make test-fennel`, `make check`, and
the relevant Neovim tests. Include generated files with their sources.
