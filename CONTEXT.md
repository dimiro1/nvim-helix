# Personal Neovim configuration

A personal Neovim configuration for navigating, editing, and reviewing code with fuzzy pickers and Git workspaces.

## Language

**Picker**:
An interactive overlay for selecting one item among many (files, buffers, symbols, diagnostics, …) with fuzzy filtering and an always-visible preview pane. All item kinds share one picker surface with consistent behavior.
_Avoid_: finder, fuzzy finder, selector

**Everything picker**:
The one picker whose result list spans multiple item kinds at once — files, buffers, document symbols, and commands — matched by name, so you search without first choosing the kind. Distinct from global search, which matches file contents.
_Avoid_: search everywhere, omni picker, global picker

**Keybinding policy**:
Use the leader layer and LSP jumps for custom navigation. Preserve Vim's editing grammar and document deliberate overrides in ADR 0002.

**Space mode**:
The Space-prefixed key layer for pickers, LSP actions, clipboard operations, comment toggling, and window commands.
_Avoid_: leader menu, which-key menu

**Grammar**:
Vim's editing language, including motions, operators, text objects, marks, registers, and search keys.
_Avoid_: movements

**Native-first**:
Use a built-in Neovim capability when it meets the feature's needs. Add a plugin when it fills a specific gap.

**Infobox**:
The panel that lists available continuation keys after a prefix such as Space, `g`, `z`, or `Ctrl-w`.
_Avoid_: which-key menu, cheatsheet

**Breadcrumbs**:
The chain of named scopes enclosing the cursor (`Type › method`), rendered in the statusline center segment next to the file name — not in a winbar, which was tried and vetoed because it costs a fixed extra line at the top of every window.

**Workspace**:
A git worktree root plus its saved editing state (buffers, windows, tabs). Pickers operate at the workspace root; switching worktrees swaps workspaces — leaving saves the state, returning restores it.
_Avoid_: session (that's the persistence mechanism, not the concept), project

**Review workspace**:
An isolated Worktrunk-managed workspace whose files retain a GitHub PR's head snapshot while
HEAD and the index point to its merge base with the PR's target. The PR reads
as uncommitted changes. Review metadata retains the original head and base
commits, return workspace, and optional GitHub stack membership.

**Annotation**:
A model-written note attached to a symbol as virtual text, compact until the cursor enters the symbol.
_Avoid_: AI comment, hint
