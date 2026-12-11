# PR and stack reviews reuse workspace sessions

Reviewing a PR as uncommitted changes gives the existing Git UI and language
servers the entire PR's code. `config.review` asks Worktrunk to create an isolated
`review-pr-<number>` branch/worktree at the PR head, then mixed-resets HEAD/index to the merge base with the PR's own
target. When a local branch already has that name, the review takes the first
free `review-pr-<number>-<n>` (n ≥ 2) instead; the stored branch, not the PR
number, identifies the review afterwards, so cleanup never deletes the user's
branch. Files on disk remain at the head snapshot. New files become untracked;
the existing changed-files picker includes them. Each layer uses its own base,
so earlier stack layers do not reappear in later layers' diffs.

Git, Worktrunk 0.83+, and GitHub CLI are dependencies. Worktrunk chooses the
worktree path from its effective configuration; `wt switch --format=json`
returns that path. Aliases and the `gh stack` extension do not participate.
Review lifecycle commands pass `--no-hooks` to avoid development setup or
teardown during review. `gh repo view` resolves origin explicitly, avoiding
a fork's default upstream. Network processes yield through `vim.system`.
Overlapping review commands are rejected, and a changed workspace or newly
modified buffer cancels entry.

## Stack identity and order

`:ReviewStack <stack-number> [starting-pr-number]` reads the native GitHub
stack through REST, then queries its GraphQL node for every page of entries.
`PullRequestStackEntry.position` defines order; neither PR numbers nor response
array order do. Incomplete pages, repeated cursors, missing PRs, duplicate
positions/numbers, and GraphQL errors fail before switching workspaces.
Closed/merged entries retain their positions but are skipped for navigation.
An explicit start must be an open member. Resume state stores PR numbers,
not positions; if a saved PR left the stack, the user must choose a start.
If the saved PR closed, resume selects the next open PR after it.

`ReviewOpen` opens the current PR on demand through `vim.ui.open`, using the
saved GitHub host/repository and PR number. It makes no GitHub request and
does not use the reset HEAD as the PR identity.

`ReviewApprove` uses the saved repository and PR number to create an
`APPROVE` review through `gh api`. The request carries the saved PR head as
`commit_id` and omits the body and inline comments. Before submitting, it
compares both the head and base SHAs with the saved snapshot and asks for
`ReviewRefresh` if either has changed. The request pins the reviewed head
even if someone pushes during submission. A target change after the check
can still alter the PR diff.

## Persistence and lifecycle

State is keyed by canonical Git common directory under `stdpath('state') /
reviews / sha256(common_dir)`. Each PR has one worktree. JSON state is written
with an atomic rename and records original head/base/merge-base SHAs, paths,
stack resume points, and return-workspace context. A private Git ref retains
the original PR head after reset. Fetched SHAs are immutable snapshot inputs.

`config.worktrees.switch` saves and restores native sessions and enforces its
unsaved-buffer guard. Review progress/context changes after successful entry.
Ordinary workspace switches into an existing review also update its resume
point. `VimLeavePre` saves the active review session. Session files preserve
layout and file identities, not unsaved buffer contents.

`ReviewStackNext` and `ReviewStackPrev` step through the stack's open PRs,
reporting the end or start without leaving the current PR. Both preserve the
review worktree they leave. `ReviewDone` restores the original
workspace, then removes only the current review through `wt remove` with
foreground removal, dirty-worktree removal, and review-branch deletion. The
current saved session and metadata are cleared only after successful removal.
A changed branch or repository identity blocks cleanup. Worktrunk's standard
backup behavior applies. To pause without removal, use Worktrees or exit
Neovim. Preserved worktrees are never silently reset or refreshed.

`ReviewRefresh` fetches the current PR's latest head and target explicitly.
It applies the change between PR snapshots through a temporary index, since
the actual index describes the merge base. Git refuses to overwrite
conflicting local files. The review then records the new head, base, and
merge base.

Legacy detached reviews under Neovim state are adopted onto a review branch
and relocated with `wt step relocate` when revisited from another workspace.
Files and native sessions move with them. An active legacy workspace stays
in place until the user leaves it. Incomplete preparation is reported with its
path; recovery never clobbers an occupied path.

## Verification

Focused behavior tests cover ordering and start/resume selection. Integration
tests boot the actual config in child Neovim processes and use real temporary
repositories, a bare remote, initially unfetched PR commits, real Worktrunk,
and native sessions. Only the external `gh` boundary returns fixtures. Fixtures
are synthetic examples based on the published API schemas, with scrambled
entries spanning pages. The fake executable checks the request contract.
A normal exit/fresh-process test verifies persistence independently of Lua
globals. A separate, explicitly configured live test can check real GitHub
compatibility; passing the fixture suite does not imply that live test ran.

Reviewed-file markers, notes, PR context buffers, statusline additions, and
other review-specific UI are deferred.
