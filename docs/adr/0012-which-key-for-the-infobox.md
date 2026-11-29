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
- `Space w` remains a remappable alias for `Ctrl-w`; a which-key proxy
  supplies its window group descriptions.
- The marks and spelling plugins are disabled, preserving the native
  interactions. Mapping icons are disabled, so no icon provider is needed.
- The local Modus, Standard, and Anysphere themes style which-key's keys,
  groups, and separators.
