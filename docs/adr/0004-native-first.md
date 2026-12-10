# Prefer built-in Neovim features

Use Neovim's built-in features when they meet the configuration's needs. Completion uses `'autocomplete'`, an LSP-first `'complete'` source list, and `vim.snippet`. File path completion and signature help are available on demand with `CTRL-X CTRL-F` and insert-mode `CTRL-S`. Plugins fill specific gaps, such as fzf-lua's picker previews, Tree-sitter text objects, and editing surrounds.

## Consequences

- Reversal per-feature is cheap and contained (e.g. blink.cmp could replace native completion without touching pickers or keymaps) — but the default posture is "exhaust the built-in first."
- Tune the options of a built-in feature before adding a plugin for it.
