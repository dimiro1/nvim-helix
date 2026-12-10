# Additional mini.nvim editing utilities

Enable mini.splitjoin, mini.bufremove, mini.align, mini.hipatterns,
mini.move, and mini.operators from the existing pinned mini.nvim package.
They add argument layout toggling, buffer removal that preserves windows,
interactive alignment, pattern and color previews, selection movement, and
operators that compose with motions and text objects.

## Consequences

- `gS` toggles single/multiline arguments; `Space q` closes a buffer while
  preserving the window layout and prompts before discarding unsaved text.
- `Alt-h/j/k/l` moves lines or visual selections with reindentation.
  `Space o m h/j/k/l` provides the same actions through ordinary keys, so
  movement also works in terminals that use Option for composed characters.
  Neovide explicitly sends both Option keys as Meta.
- `Space o` groups text operations in normal and visual modes: `a` aligns
  with preview, `x` exchanges, `d` duplicates, `r` replaces from a register,
  `s` sorts, and `=` evaluates Lua. Module-created mappings retain native
  operator-pending plumbing, counts, and dot-repeat where supported.
- These are additions to Space mode. The default mini.align and
  mini.operators mappings are replaced so `ga`, `gm`, `gx`, and the configured
  LSP `gr` keep their current meanings.
- mini.hipatterns highlights whole-word TODO/FIXME/HACK/NOTE markers and
  adds inline swatches for hex colors. Text is not changed.
