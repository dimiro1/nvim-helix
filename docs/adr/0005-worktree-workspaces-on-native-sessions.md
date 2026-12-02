# Worktree workspaces: native sessions keyed by worktree root, no plugin

The user switches git worktrees constantly and wants each worktree to own its editing state — buffers, windows, tabs saved on leave, restored on return (a *Workspace*, see CONTEXT.md). We rolled this ourselves on `:mksession` keyed by worktree root: `wt list --format=json` feeds an fzf-lua picker (`Space W` / `:Worktrees`); switching saves the current workspace, wipes buffers, `:cd`s (which feeds zoxide and refreshes the statusline branch), then restores the target's session — or opens the file picker on first visit. Switches are blocked while modified buffers exist.

## Considered Options

- **git-worktree.nvim** (polarmutex fork) — has the worktree picker but the opposite state model: it re-points current buffers at the target worktree ("carry the window along") instead of per-worktree buffer sets; telescope-flavored. The carry-along idea survives as a possible future picker action.
- **auto-session** — the right state model (sessions keyed by cwd) but automagic for *every* directory, a new plugin, and a wrapper around the native `:mksession` we can call directly.
- **mini.sessions** — mechanism-only (named sessions); the worktree keying and switch pipeline would still be ours, and raw `mksession` keeps full control. No marginal win.

Per ADR 0004, sessions are native, Worktrunk supplies worktree information, and the existing picker engine supplies the interface.

## Consequences

- Worktrunk (`wt`) is required. The picker uses its structured list and shows uncommitted line counts and ahead/behind status. Missing Worktrunk, failed commands, and invalid JSON produce explicit errors; there is no Git-only listing fallback. Neovim still owns session switching instead of asking `wt switch` to change an editor's directory.
- `:Wt switch` uses the path from Worktrunk's structured result to enter the workspace. A floating terminal keeps Worktrunk's prompts interactive. Switch target completion reads Git's worktree registry, and flags and base branches use Worktrunk's completion. The command checks workspace identity and unsaved buffers before entering.
- The picker in `config.pickers`, `:Wt`, and the review workflow from ADR 0014 share `config.worktrunk` for CLI calls and `config.worktrees` for workspace sessions. Review decides when to save, move, or delete a session. A path returned alongside a failed exit remains available to the caller.
- Any `:Wt` command can delete the worktree Neovim is in: `remove`, `merge`, `step prune`, or a user alias. Neovim has no shell integration to follow Worktrunk back to the main worktree, so `:Wt` reads Git's worktree registry before each command and again after it exits. Sessions of deregistered worktrees are deleted. If the current worktree is gone, Neovim enters the worktree Worktrunk marks as main without saving a session for the removed one. The registry, not the directory, is the signal: `wt merge` deregisters before deleting the directory in the background. `remove`, `merge`, and `step prune` are blocked while buffers are unsaved. A worktree removed by an alias can still leave unsaved buffers behind; Neovim then stays put and points to `:Worktrees`.
- `:WtRemove` is shorthand for `:Wt remove`. Its bang adds `--force`, following Vim's `!` convention, instead of forcing by default or prompting. Without it, Worktrunk refuses to remove a dirty worktree and its error stays in the terminal.
