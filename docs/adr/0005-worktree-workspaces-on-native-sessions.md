# Worktree workspaces: native sessions keyed by worktree root, no plugin

A workspace is a Git worktree root together with its buffers, windows and
tabs. Neovim saves that layout with `:mksession` under a key derived from
the root.

`Space W` and `:Worktrees` present the output of `wt list --format=json`
through `vim.ui.select`. Switching saves the current layout, wipes the
buffers, changes directory and restores the destination's session. On a
first visit the default action opens the file picker. Unsaved changes
block the switch.

## Considered Options

- **git-worktree.nvim** (polarmutex fork) — has the worktree picker but the opposite state model: it re-points current buffers at the target worktree ("carry the window along") instead of per-worktree buffer sets; telescope-flavored. The carry-along idea survives as a possible future picker action.
- **auto-session** — the right state model (sessions keyed by cwd) but automagic for *every* directory, a new plugin, and a wrapper around the native `:mksession` we can call directly.
- **mini.sessions** — mechanism-only (named sessions); the worktree keying and switch pipeline would still be ours, and raw `mksession` keeps full control. No marginal win.

Per ADR 0004, sessions are native, Worktrunk supplies worktree information, and Neovim supplies the selection menu.

## Consequences

- Worktrunk (`wt`) is required. The picker uses its structured list and shows uncommitted line counts and ahead/behind status. Missing Worktrunk, failed commands, and invalid JSON produce explicit errors; there is no Git-only listing fallback. Neovim still owns session switching instead of asking `wt switch` to change an editor's directory.
- `:Wt switch` uses the path from Worktrunk's structured result to enter the workspace. A floating terminal keeps Worktrunk's prompts interactive. Switch target completion reads Git's worktree registry, and flags and base branches use Worktrunk's completion. The command checks workspace identity and unsaved buffers before entering.
- `switch()` takes an optional first-visit action. Review workspaces open the changed-file picker instead of the file picker, because the PR's changes are the worktree's uncommitted changes.
- The menu in `config.worktree_picker`, `:Wt`, and the review workflow from ADR 0014 share `config.worktrunk` for CLI calls and `config.worktrees` for workspace sessions. Review decides when to save, move, or delete a session. A path returned alongside a failed exit remains available to the caller.
- Any `:Wt` command can delete the worktree Neovim is in: `remove`, `merge`, `step prune`, or a user alias. Neovim has no shell integration to follow Worktrunk back to the main worktree, so `:Wt` reads Git's worktree registry before each command and again after it exits. Sessions of deregistered worktrees are deleted. Each command also gets the cd directive file Worktrunk's shell integration would provide, so wt writes where it would send the shell instead of warning that it cannot change directory. If the current worktree is gone, Neovim enters that directed worktree (`wt merge dev` goes to dev), or the one Worktrunk marks as main when there is none, without saving a session for the removed one. The registry, not the directory, is the signal: `wt merge` deregisters before deleting the directory in the background. `remove`, `merge`, and `step prune` are blocked while buffers are unsaved. A worktree removed by an alias can still leave unsaved buffers behind; Neovim then stays put and points to `:Worktrees`.
- `:WtRemove` is shorthand for `:Wt remove`. Its bang adds `--force`, following Vim's `!` convention, instead of forcing by default or prompting. Without it, Worktrunk refuses to remove a dirty worktree and its error stays in the terminal.
- Integrations follow switches through native `User` autocmds instead of the workspace module knowing them: `WorkspaceSave { root }` before any session is written (including the review save on exit), `WorkspaceLeave { from, to }` before leaving, and `WorkspaceEnter { from, to }` after the target's session or first visit. Neovim's own `DirChanged` was rejected: it fires after the session is saved and on every `:cd`, including zoxide jumps.
- A running Claude Code belongs to its workspace (`config.claude`, on those events). Its working directory is fixed when it starts, and Claude stores conversations per directory, so leaving stops it, before the session is saved, which keeps its terminal out of the session file, and entering starts `claude --continue` in the target: that worktree's latest conversation, or a fresh one. It starts hidden, and `:ClaudeCode` shows it, since a split appearing on every switch would take a third of the screen unasked. Carrying one conversation across worktrees was rejected because its history names the previous worktree's paths; keeping a hidden Claude per worktree was rejected because claudecode.nvim manages one terminal and every connected Claude receives the visible worktree's selections. Switching interrupts a Claude that is mid-reply.
