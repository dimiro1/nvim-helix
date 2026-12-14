# Personal Neovim configuration

A personal Neovim 0.13 setup with fuzzy pickers, Git workspaces, LSP navigation,
and source annotations. Press `Space` to discover commands for finding and
acting on code. Editing uses Vim's motions, operators, text objects, and registers.

**New here?** Open `:help config-guide` in Neovim or read the
[walkthrough](doc/config-guide.txt). It follows a change from finding an
error message to checking the diff, then shows how to pause for a PR review
and come back to the same files and splits.

## Your first few minutes

Start `nvim` in a project folder. Press `Esc` for Normal mode. In this guide,
`Space f` means press Space, release it, then press lowercase f. Pause after
Space to see what you can do next.

1. **Find your way in.** Use `Space f` if you know the filename or `Space /`
   if you remember a few words from the code. Press `Enter` to open a match.
   Try `Space '` to return to the same search.
2. **Follow the code.** On a function call, press `gd` for its definition
   and `Ctrl-o` to jump back. Use `Space b` to switch among open files.
3. **Check your work.** Save with `:w`. Use `Space g` to choose a changed
   file and `Space G` to toggle the inline diff.

When you remember a command but forget how to use it, press `Space ?` and
type part of its name. Read the preview. Pressing `Enter` fills in the
command line so you can add arguments or cancel with `Esc`.

## Getting started

You need Neovim 0.13.0 or newer, plus a few command-line tools:

```sh
brew install neovim fzf ripgrep tree-sitter-cli worktrunk gh
```

Then clone and launch:

```sh
git clone <this repo> ~/.config/nvim
nvim
```

The first launch installs plugins and compiles syntax parsers in the
background. Give it a minute before judging the highlighting.

### Language servers

Install the ones for the languages you use. Each is picked up automatically
when it's on your `PATH`:

| Language | Install |
|---|---|
| Go | `go install golang.org/x/tools/gopls@latest` |
| TypeScript / JavaScript | `npm i -g typescript-language-server` |
| Python | `uv tool install pyright` |
| Java | `brew install jdtls` |
| Lua | `brew install lua-language-server` |
| Fennel | `brew install fennel fennel-ls` |

### Optional extras

| Tool | What it unlocks | Install |
|---|---|---|
| `zoxide` | jump to recently visited directories (`Space z`) | `brew install zoxide` |
| `claude` | Claude Code inside the editor (`:ClaudeCode`) and notes on your code (`:Annotate`) | `brew install --cask claude-code` |
| `codex` | Codex backend for `:Annotate` | `brew install --cask codex` |
| `lsof` | `:KillPort` | already on macOS and most Linux systems |

### Updating plugins

Run `:packupdate`, look over what changed, and `:write` to
accept. Plugin versions are pinned in `nvim-pack-lock.json`, so every
machine can use the same ones. After pulling a lockfile change, run
`:packupdate ++lockfile` and `:write` to sync the installed plugins.

## Finding things

Everything starts from `Space`. Press it and wait — a menu shows what each
next key does. The same help appears after `g`, `z`, `[`, `]`, and `Ctrl-w`.
The infobox uses [which-key.nvim](https://github.com/folke/which-key.nvim)
with its standard wide layout and a 250 ms delay.

| Key | Opens |
|---|---|
| `Space f` | files in the project (`Space F`: from the current directory, dotfiles included) |
| `Space /` | search file contents across the project |
| `Space b` | open buffers |
| `Space s` / `Space S` | symbols in this file / the whole project |
| `Space d` / `Space D` | diagnostics in this file / the whole project |
| `Space g` | files with uncommitted changes |
| `Space j` | jump list |
| `Space ?` | all commands, with their help shown alongside |
| `Space '` | reopen the last picker where you left it |

In `Space /`, type a pattern to search with ripgrep. Press `Ctrl-g` to
fuzzy-filter those matches by filename or text. Press it again to edit
the original pattern.

Inside the fuzzy pickers:

| Key | Does |
|---|---|
| `Enter` | open |
| `Ctrl-s` / `Ctrl-v` / `Ctrl-t` | open in a horizontal split / vertical split / new tab |
| `Ctrl-d` / `Ctrl-u` | scroll the preview down / up |
| `F1` | list every picker key |

`Ctrl-u` scrolls the preview rather than clearing what you typed; use
`Ctrl-w` to delete backwards a word at a time.

## Working with code

| Key | Does |
|---|---|
| `gd` `gy` `gi` `gr` | go to definition / type / implementation / references |
| `Space k` | show documentation for the symbol under the cursor |
| `Space r` | rename it everywhere |
| `Space a` | code actions (quick fixes, imports, refactors) |
| `Space t` | switch between a Go source file and its test |
| `]f` `[f` · `]t` `[t` · `]a` `[a` | next / previous function · type · argument |
| `]g` `[g` | next / previous git change |
| `gw` | label every word on screen and jump to one by typing its label |
| `Space c` | comment / uncomment |
| `Space y` / `Space p` | yank to / paste from the system clipboard |

Text objects work with any operator (`d`, `c`, `y`, `v`, …):

| Object | Selects |
|---|---|
| `if` / `af` | inside / around a function |
| `ic` / `ac` | inside / around a type (class, struct, interface) |
| `ia` / `aa` | an argument |
| `iq` / `aq` | inside / around the nearest quotes, whichever kind |
| `im` / `am` | inside / around the nearest brackets or quotes |

`ys`, `cs`, and `ds` add, change, and delete surrounding pairs.

Text operations from mini.nvim:

| Key | Does |
|---|---|
| `gS` | toggle bracketed arguments or a list between one line and multiple lines |
| `Space q` | close the current buffer, keeping the split layout |
| `Alt-h/j/k/l` | move the current line or visual selection left/down/up/right |
| `Space o m h/j/k/l` | move text using ordinary keys, in any terminal |
| `Space o a` | align a motion, text object, or selection with a live preview |
| `Space o x` | exchange two text regions: use it with a motion or text object for each region |
| `Space o d` | duplicate a motion, text object, or selection |
| `Space o r` | replace a region with text from a register |
| `Space o s` | sort a region, including comma-separated items on one line |
| `Space o =` | evaluate a region as Lua and replace it with the result |

For example, `Space o d iw` duplicates a word, and `Space o d d` duplicates
a line. Operators also work on visual selections and support dot-repeat.
To align assignments, select the lines, press `Space o a`, then `=` and
`Enter` to accept the preview. `Esc` cancels it.

`TODO`, `FIXME`, `HACK`, and `NOTE` are highlighted as whole words. Hex colors
such as `#87c3ff` get a small color swatch beside them.

On macOS, Neovide is configured to send Option as Alt. In Rex, the Alt
shortcuts require the Option Key setting to be **Sends Alt**. The `Space o m`
bindings work with either Option-key setting.

A few things happen on their own. Resting the cursor on a symbol highlights
its other uses. Run `:DocumentHighlightToggle` to switch this off or on in
the current buffer. The command appears when a language server supports
reference highlights. When you scroll past the top of a long function, its
signature sticks to the top of the window. Completion pops up as you type.
`Tab` accepts the highlighted suggestion or the first one if none is highlighted.
Use `Ctrl-n` / `Ctrl-p` to move and `Enter` or `Ctrl-y` to accept a highlighted
suggestion. With nothing highlighted, `Enter` starts a new line.

> `gw` replaces Vim's "format without moving the cursor". Use `gq` to format.

### Go

`Space t` or `:GoAlternate` switches between `example.go` and
`example_test.go` in the same directory. If the other file is missing,
you stay in the current buffer.

With `gopls` attached, saving a Go buffer organizes imports and then formats
the code. `:GoFormatOnSaveToggle` switches both steps off or on for just
that buffer.

## Moving around the project

| Key | Does |
|---|---|
| `Space E` | open the project root in Neovim’s directory browser |
| `Space .` | browse the current file's folder, one level at a time |
| `Space e` | search every folder in the project, then browse from the one you pick |
| `Space z` | recently visited directories, ranked by zoxide |
| `Space W` | switch git worktree (see below) |

Opening a file from another repository makes `Space f`, `Space /` and
`Space E` follow that file's project. Your active worktree stays the same.
Use `Space F` to find files from Neovim's working directory.

Use `:Z` or `Space z` to browse recent directories. Add search terms to
jump directly to the best match. For example, `:Z work api` narrows the
search to an `api` directory under `work`. Escape a space within a term
with a backslash, as in `:Z client\ projects api`. Use `Space F` to pick a
file in the new directory.

### The directory browser

Use `Enter` to open an entry, `-` to go up a directory, and `R` to refresh.
The listing is read-only and uses the browsed directory for buffer-local commands.
`Ctrl-^` returns to the previous buffer. Use `Space g` to browse changed files.

### Worktrees

`Space W` lists the git worktrees of the current repository. Switching saves
your open files and window layout for the worktree you're leaving and
restores the ones for the worktree you're entering — like separate editor
windows, one per branch. The first visit to a worktree opens the file picker.
Save your changes first. Unsaved buffers block switching. If a worktree
disappears while the picker is open, your layout stays in place. Press
`Space W` again to refresh the list.

Claude follows the worktree too. If Claude is running when you switch, it
restarts in the worktree you're entering, picking up the last conversation
you had there or starting a new one, and waits hidden: `:ClaudeCode` shows
it. Earlier conversations aren't lost; switching back brings them back. A
reply Claude is in the middle of writing is cut off, so let it finish before
you switch.

Worktrunk (`wt`, version 0.83 or newer) powers the worktree picker and
manages review checkouts. Each picker row shows uncommitted line counts and commits
against the default branch, such as `+12 -3 uncommitted` and `2 ahead of main`.

`:Wt` opens the same picker. Type a Worktrunk subcommand to run it from
Neovim. The command-line popup suggests subcommands and flags. After
`:Wt switch` it suggests existing worktrees, including paths for detached
checkouts. Add `--branches` to complete branches that still need a worktree.

Use `:WtCreate` to create a branch and enter its worktree. It accepts the
same flags as `:Wt switch -c`, with branch completion after `--base`.

```vim
:WtCreate feature/auth
:WtCreate hotfix/login --base release
:Wt switch existing-branch
```

Worktrunk chooses the path and shows any hook approval prompt in a floating
terminal. On success Neovim opens the workspace. If setup fails after creation,
Neovim reports the path and keeps the current workspace open. Other Worktrunk
subcommands show their output in the terminal. Use `Esc Esc` then `q` to
close it.

Use `:WtRemove` to remove the worktree you're in, or name branches to remove
others. A worktree with uncommitted changes is kept; `:WtRemove!` removes it
anyway and discards those changes.

```vim
:WtRemove
:WtRemove feature/auth hotfix/login
:WtRemove!
```

When `:WtRemove`, `:Wt merge`, or any other Worktrunk command removes the
worktree you're in, Neovim returns to the main worktree and restores its open
files. The removed worktree's saved layout is discarded. Save your changes
before removing or merging; these commands are blocked while buffers are
unsaved.

### Reviewing pull requests

With GitHub CLI (`gh`) installed and authenticated, use `:ReviewPR 123` to
review PR #123 in a separate worktree. The first visit opens the changed-file
picker (`Space g`). See `:help config-review` for the whole workflow.

Run `:ReviewPR 123` again to reopen an existing checkout at its saved
snapshot, even offline. Git verifies the repository and branch. Worktrunk
is needed to create, relocate or remove a checkout. Refreshing a review
in place needs Git and an authenticated GitHub CLI.

```vim
:ReviewPR 123
:ReviewStack 42
:ReviewStack 42 125
:ReviewStackNext
:ReviewStackPrev
:ReviewOpen
:ReviewRefresh
:ReviewApprove
:ReviewDone
```

`ReviewStack` takes GitHub's stack number and an optional starting PR number.
Without a starting PR, it resumes your last position or starts at the first
open PR. The starting PR must belong to the stack and be open.
`ReviewStackNext` and `ReviewStackPrev` follow GitHub's stack order in
either direction, skipping closed and merged PRs; at either end they report
that no PRs remain and stay where you are.
`ReviewOpen` opens the current review's PR in your browser using its saved
GitHub identity. It also follows the current PR as you advance through a stack.
`ReviewRefresh` fetches the current PR's latest commits and target, then
updates the snapshot in place while keeping your layout and stack position.
Save unsaved buffers first. If Git would overwrite a local file, the refresh
stops and reports the conflict.
`ReviewApprove` submits an approval without comments for the PR in your
current review workspace. If the PR head or target commit has changed, run
`ReviewRefresh` and review the updated diff before approving.

Each PR gets its own worktree, with its changes shown against the merge base
with its target branch. Your normal Git tools work there: `Space g` lists
changed files (including new and deleted files), and `]g` / `[g` navigate
changes in tracked files. Save unsaved buffers before entering or leaving.

Switching saves the list of open files and window layout, and a normal
Neovim exit saves the active review's layout too. Each PR uses a dedicated
`review-pr-<number>` branch; if you already have a branch by that name, the
review uses `review-pr-<number>-2` (or the next free number) and leaves yours
alone. Worktrunk chooses the directory using your
configured path template; by default, reviewing PR #123 from `~/code/app`
creates `~/code/app.review-pr-123`. Sessions and review metadata stay in
Neovim's state directory.

To pause a review and preserve its files, switch away with `Space W` or exit
Neovim. Returning restores its session and saved experiments. Moving with
`ReviewStackNext` or `ReviewStackPrev` also preserves the PR worktree you
leave.

`ReviewDone` returns to the original workspace, removes the current PR's
review worktree and branch through Worktrunk, and clears its saved session.
**This discards local experiments in that worktree, even saved edits.**
Earlier PR worktrees in the stack remain available. Revisiting a preserved
review uses its original snapshot; opening a removed review prepares a new one.
Reviews previously created inside Neovim's state directory relocate through
Worktrunk on their next visit after leaving that workspace, preserving files
and the saved layout.

The commands require Git, GitHub CLI (`gh`), and Worktrunk (`wt`). Worktrunk
aliases and the `gh stack` extension are not needed. Review creation and
removal skip development hooks.

## The command line

Typing after `:` shows matching commands as you go — `Ctrl-n` / `Ctrl-p` to
move through them. Up and Down walk your command history whatever you've
typed so far, and `Ctrl-k` deletes to the end of the line. `q:` opens the
history in an editable window.

## Windows and the terminal

`Space w` is the window menu, the same as `Ctrl-w`. Follow either prefix
with `1`–`4` to select windows from left to right, then wrap to the next row
of window top edges. A full-width top window above two splits is numbered
`1` on top, `2` below left, and `3` below right. Missing numbers do nothing.
Numbering follows the current tab's split layout and skips floating windows.
`Ctrl-1`–`Ctrl-4` jump the same way without the prefix, and also work while
typing or inside a terminal. They need a terminal that sends these keys
distinctly (Ghostty and kitty do); elsewhere use the `Ctrl-w` form.
Higher digits after `Ctrl-w` keep their native meaning as a count (for
example, `Ctrl-w 5 >`); to count by 1–4, put the count first (`3 Ctrl-w >`).
`Ctrl-w <` and
`Ctrl-w >` always move the divider left and right, whichever side of it
you're on. `Ctrl-w m` (or `Space w m`, or `:Zoom`) zooms the current window to fill the
screen, with a `ZOOM` badge beside the mode in the statusline; press it
again to put every split back as it was, with the cursor where you left it.

`Ctrl-\` toggles a floating terminal. Press `Esc Esc` to get back to normal
mode inside it.

## Git

| | |
|---|---|
| `:Git` (or `:G`) | interactive status — stage, unstage, commit; `g?` lists the keys |
| `:Git blame` | who changed each line |
| `:Gdiffsplit` | compare the file against what's staged |
| `Space G` | show changes inline in the current file |
| `Space l` | copy a link to the current line on GitHub, GitLab, or Codeberg (select lines first for a range) |
| `Space L` | open that link in the browser |

Links point at the exact commit, so they keep working after the file
changes. You'll get a warning if uncommitted edits mean the link won't
match what you see.

## Claude Code

Neovim talks to Claude Code the same way VS Code does: Claude sees the file
you're in, your selection, and your diagnostics, and proposes edits as diffs
you can review.

- `:ClaudeCode` opens Claude in a split on the right (`--resume` or
  `--continue` to pick up an earlier conversation).
- `:'<,'>ClaudeCodeSend` sends the selected lines.
- `:ClaudeCodeAdd %` adds the current file.

Already running `claude` in another terminal? Type `/ide` there to connect
it. When Claude proposes an edit, `:w` accepts it and `:q` rejects it — and
you can tweak the proposal before saving.

`Ctrl-o` in Claude's window always reaches Claude (its transcript view,
which you can scroll with the keyboard), even after `Esc Esc` has taken
you out of typing mode. The same goes for every terminal: there, `Ctrl-o`
never jumps back to the previous file.

## Annotations

`:Annotate` asks the selected model to explain the current file. Notes appear
above the functions or classes worth explaining, with an overview above the
first line. They show who calls the code, what it calls, and the route that
reaches it, such as `POST /orders → create → place_order`. Unconfirmed
connections are marked "likely".

Move the cursor into a function to expand its note. Move out to fold it back
to one line.

| Command | Action |
|---|---|
| `:Annotate` | Annotate the whole file |
| `:Annotate function` | Explain the function under the cursor in more depth |
| `:'<,'>Annotate` | Explain the selected lines |
| `:Annotate!` | Refresh the file's notes |
| `:Annotate clear` | Clear the displayed notes and their cache entry |
| `:AnnotateBackend codex` | Select Codex for new requests |
| `:AnnotateBackend claude` | Select Claude for new requests |
| `:AnnotateBackend!` | Save the current backend as the default on this machine |
| `:AnnotateBackend` | Show the selected backend and model |

Claude is the default and displays notes as they stream. Codex displays notes
when its reply arrives. Put the selected CLI on your `PATH` and sign in to it.
Choose a backend, then use `:AnnotateBackend!` to save it for future sessions.
You can also select and save in one step with `:AnnotateBackend! codex`.
An explicit `vim.g.annotate_backend` set before startup takes precedence. Set
`vim.g.annotate_models` to a table keyed by backend name to override a model.

Reopening an unchanged file restores the selected backend's notes for that
worktree. Edited notes are drawn fainter and stay that way after you save.
Run `:Annotate!` to refresh them. A new request in a buffer replaces the
one already running there. If a run fails, the last completed notes for
that backend return.

## Reading the screen

**The status bar** keeps the file name centered, with context on either
side:

```
 NOR  main (kelowna) +3 ~1      lua/config/init.lua › M › setup      jdtls 45%  E:1 W:2  12:4  LF  lua
```

Reading left to right: the mode, the git branch (and worktree), lines
changed but not yet staged, the file and the function you're in, a busy
language server, problems, cursor position, line endings, and file type.

- The **mode** badge changes color with the mode; the line:column at the
  right matches it.
- **Changes** count lines added (`+`), changed (`~`), and removed (`-`)
  that aren't staged yet.
- A **`[+]`** after the name means unsaved changes.
- **Problems** in brackets, like `[E:3]`, are project-wide; the plain ones
  are for this file.
- While a language server is loading or indexing, its name and progress
  show on the right.
- Help pages, the terminal, directory listings, and other non-file windows get
  a short label instead — `help › options`, `terminal › zsh`.

There is **no tab bar**. Switch files with `Space b`, which lists the
open buffers, most recent first. Tab pages still work (`gt` cycles
through them); there's just no bar showing them.

**Diagnostics** appear at the end of the offending line. On the line under
the cursor they expand in full below it.

## Themes

The default theme is **redshift-midnight**: red light on a deep space-indigo
night. Keywords
are coral, strings and numbers teal, comments lavender grey, and types and
the names being defined platinum. A crimson block marks the cursor and the
current search match. Every color used for code or status text meets the
WCAG AA contrast minimum; line numbers, punctuation, and indent guides stay
faint on purpose.

**redshift** is the same theme on a lighter night: every background
(editor, panels, selection, diff highlights) is lighter, and the text colors
are unchanged. Switch with `:colorscheme redshift`.

The same colors are available outside Neovim, in `extras/`. `make
install-extras` copies all of them into place; to install one by hand:

- **Ghostty or Rex**: copy `extras/ghostty/redshift` (or
  `extras/ghostty/redshift-midnight`) into `~/.config/ghostty/themes/` and
  set `theme = redshift` (or `theme = redshift-midnight`), or in Rex run
  **Import Theme File** from the command palette. With it in place, choose
  **Dark mode (ANSI colors only)** in Claude Code's `/theme`, and Claude
  Code draws in Redshift's colors too.
- **Zed**: copy `extras/zed/redshift.json` (or
  `extras/zed/redshift-midnight.json`) into `~/.config/zed/themes/` and pick
  **Redshift** (or **Redshift Midnight**) in the theme selector.
- **Sublime Text 4**: copy `extras/sublime/Redshift.sublime-color-scheme`
  into the `Packages/User` folder and pick **Redshift** with **UI: Select
  Color Scheme**.

Protesilaos Stavrou's Emacs themes are installed too
([license](docs/modus-LICENSE)) — switch with `:colorscheme`:

- **Modus**, high-contrast and color-blind friendly: `modus-operandi`
  (light) and `modus-vivendi` (dark), each also as `-tinted`,
  `-deuteranopia` (red–green), and `-tritanopia` (blue–yellow). The
  deuteranopia variants show diffs in blue and yellow instead of green and
  red.
- **Standard**, the look of plain Emacs: `standard-light`, `standard-dark`,
  their `-tinted` variants, `standard-adwaita`, and `standard-wombat`.

Also installed: **anysphere**, a charcoal background with teal keywords,
pink strings, and blue types, ported from an Emacs theme of the same name
([license](docs/anysphere-LICENSE)); plus `rose-pine`, `melange`,
`oshen-night`, and `oshen-day`.

On terminals that support it (Ghostty, for one), the window's tabs and title
bar take on the editor's background color. Run `:TermBackgroundToggle` to
restore the terminal's own color for this Neovim session. Run it again to
follow the current colorscheme immediately.

## Utilities

`:KillPort [port]` stops whatever is listening on a TCP port. It asks for the
port if you leave it out, lets you pick when there are several processes,
and asks before killing anything.

## Hacking on this config

Open `:help config-fennel` or read the [configuration guide](doc/config-fennel.txt)
to build a command, give it a key, and try it in a fresh editor. The guide
also covers Fennel idioms, filetype defaults, autocommands, async tasks,
themes, and how to inspect a macro's output.

The [configuration roadmap](TODO.md) tracks completed work, upcoming
changes, and ideas to revisit.

```sh
make run         # try this checkout without touching ~/.config/nvim
make test        # run the test suite
make check       # type-check the Lua
make bootstrap   # install plugins and wait for parsers to compile
make fennel      # rebuild the Lua modules generated from Fennel
make test-fennel # check generated Lua, macros, and callbacks
```

For a specific task, jump to a section in Neovim or open a working example.

| I want to… | Help | Example |
|---|---|---|
| Change startup order or the leader keys | `:help config-fnl-files` | [Startup](fnl/init.fnl) |
| Understand the syntax and exports | `:help config-fnl-idioms` | [Floating terminal](fnl/config/terminal.fnl) |
| Match incoming events by shape | `:help config-fnl-idioms` | [Annotation streams](fnl/config/annotate/stream.fnl) |
| Add or configure a plugin | `:help config-fnl-plugins` | [Plugin declarations](fnl/config/plugins.fnl) |
| Define a command with input | `:help config-fnl-command` | [KillPort](fnl/config/processes.fnl) |
| Handle a bang or custom completion | `:help config-fnl-command` | [Worktrunk](fnl/config/worktrunk_command.fnl) |
| Add a key or text object | `:help config-fnl-keys` | [Keymaps](fnl/config/keymap_specs.fnl) |
| Handle an event or filetype | `:help config-fnl-events` | [Go](fnl/ftplugin/go.fnl) |
| Configure a language server | `:help config-fnl-lsp` | [Pyright](fnl/config/languages/python.fnl) |
| Run a background task | `:help config-fnl-async` | [Review fetching](fnl/config/review/git.fnl) |
| Change highlight groups | `:help config-fnl-colors` | [Redshift](fnl/config/themes/redshift.fnl) |
| Export Redshift colors | `:help config-fnl-colors` | [Theme exports](fnl/config/redshift.fnl) |
| Write or debug a macro | `:help config-fnl-macros` | [Shared macros](fnl/config/macros.fnlm) |

Neovim starts with `init.lua`, generated from [fnl/init.fnl](fnl/init.fnl).
The `setup` calls run in order. Change the startup colorscheme, language
selection and first-visit actions in that file. New workspaces open the
file picker and PR reviews open the changed-file picker. Saved layouts
skip both.
After editing a Fennel source file or
[the macros](fnl/config/macros.fnlm), run `make fennel` with Fennel 1.6.1
and restart Neovim. Commit changes to `init.lua` and generated files in
`lua/config/`, `colors/`, `after/ftplugin/`, `scripts/` and `tests/` alongside
the source. See `:help config-fnl-check` for how to run
[module tests](fnl/tests/test_git.fnl) and
[tests in a fresh editor](fnl/tests/test_options.fnl).
For Redshift changes, run `make extras` after rebuilding and include any
updated files under `extras/`. Startup needs only Lua.

The review tests use Python 3 for a fixture-backed `gh` executable. Git,
Worktrunk and Neovim run against temporary repositories without GitHub
credentials or network access. To check a real stack, follow the
[fixture guide](tests/fixtures/review/README.md) and run `make test-review-live`.
Edit [the check](fnl/scripts/test_review_live.fnl) in Fennel and run
`make fennel` to regenerate `scripts/test_review_live.lua`.

Worktrunk is required for the integration tests and installed in CI. Tests
check its actual worktree paths, custom path templates, cleanup, diff counts,
and branch divergence. Missing Worktrunk is a test failure.

The plugin choices and keybinding policy are documented in [`docs/adr/`](docs/adr/).

---

_Generated with Claude AI — please review before distribution._
