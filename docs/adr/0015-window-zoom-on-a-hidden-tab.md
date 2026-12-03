# Window zoom on a hidden tab page

`Ctrl-w m` (and `Space w m`, or `:Zoom`) zooms the current window to fill the screen
and toggles back. mini.misc's `zoom()` was the first candidate, since
mini.nvim is already installed, but it draws a full-screen floating window:
the statusline disappears while zoomed (mode badge, file name, diagnostics),
and the `'winborder'` frame adds a `Zoom` title. A native `:tab split` covers
the behavior with better fidelity (ADR 0004): the zoomed window is an
ordinary window with its own statusline and breadcrumbs, the original tab
page is never touched, and with `'showtabline'` at `0` (ADR 0011) the extra
tab page never shows.

## Consequences

- Unzooming restores the exact layout, sizes, and focus. The zoom is a
  separate window, so unzoom copies its buffer and view (cursor, scroll)
  back to the original window; the other windows keep their buffers.
- `Ctrl-w m` is unused in stock Vim, so no window command is shadowed.
- A lone window, or a floating one, does not zoom.
- Saving a workspace ends every zoom first: a session would store the zoom
  as a plain tab page and lose the link back to its layout.
- Tab-page commands see the zoom as a tab: `gt` leaves it, and `:tabonly`
  from it drops the original layout.
- With the tab bar hidden, the statusline marks a zoom: a `ZOOM` badge
  beside the mode badge, filled from `DiagnosticHint` like the mode badges.
- Integrations follow zooms through a native `User WindowZoom { tab, zoomed }`
  autocmd, fired after a zoom tab opens and after it ends, the same way
  workspaces announce `WorkspaceSave` (ADR 0005). The statusline learns which
  tabs are zooms from it and never loads the zoom module; zoom in turn knows
  workspaces only through `WorkspaceSave`.
