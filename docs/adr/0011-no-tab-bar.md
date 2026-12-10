# No tab bar

This config previously listed open buffers in a tab bar. The user switches
buffers with the `Space b` picker. The bar duplicated the statusline, which shows
the current file's path (shortened to 40 columns) and the breadcrumbs. It
broke down when two buffers shared a file name across worktrees: telling
them apart took every directory up to the worktree folder, so a single tab
spanned most of the screen. `'showtabline'` is now `0`, even with
several tab pages open.

## Consequences

- One option line replaces a 256-line module and its tests (ADR 0004).
- Seeing that another buffer has unsaved changes needs `Space b`; `:qa`
  still refuses to quit while one is unsaved.
- Tab pages still work (`Ctrl-t` from a picker opens one, `gt` switches)
  but nothing on screen shows how many exist. If that matters, the
  statusline is the place to show it, not a returning tab bar.
- Themes keep their `TabLine*` groups: they are standard Neovim groups,
  and `:set showtabline=2` still draws a themed bar.
