# which-key.nvim for the infobox

which-key.nvim replaces mini.clue as the infobox engine. Its standard wide
layout provides the continuation-key panel, with built-in descriptions for Vim's
prefixes and register previews. Native Neovim has no equivalent panel, so
this remains a plugin under the native-first rule.

## Consequences

- Native vim.pack manages which-key.nvim and pins it in nvim-pack-lock.json.
  mini.nvim stays for pairs, diffs, text objects, indent guides, and tests.
- The delay stays at 250 ms. Explicit triggers retain Space mode, window
  mode, `g`, `z`, `[`, `]`, and register hints without adding operator hints.
- `Space w` opens the `Ctrl-w` infobox directly (`which-key.show`), and a
  which-key proxy names it as a group in the Space infobox. A plain remap to
  `Ctrl-w` was tried first and was unreliable: when a key is both a mapping
  and a group, which-key runs the mapping if it's typed within
  `'timeoutlen'`, feeding the keys with its triggers suspended. That left a
  bare pending `^W`, with no infobox and the next key racing Vim's own
  timeout. Window keys the infobox doesn't list still go through as
  `Ctrl-w` plus that key.
- The marks and spelling plugins are disabled, preserving the native
  interactions. Mapping icons are disabled, so no icon provider is needed.
- The local Modus, Standard, and Anysphere themes style which-key's keys,
  groups, and separators.
