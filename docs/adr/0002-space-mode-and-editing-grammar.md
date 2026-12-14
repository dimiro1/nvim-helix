# Space mode and Vim editing grammar

The leader layer and `g`-prefixed LSP jumps provide custom navigation. Vim's motions, operators, text objects, marks, registers, and search keys form the editing grammar. Add Vim-style text objects where useful and document deliberate overrides here.

## Consequences

- `m` sets marks. Surround uses `ys`, `cs`, and `ds`.
- `gd`, `gy`, `gi`, and `gr` jump to definitions, type definitions, implementations, and references. `gi` replaces the jump to the last insert position. Removing Neovim's default `gr*` mappings lets `gr` run immediately. A custom mapping with that prefix survives setup and can delay `gr`.
- `ge`, `ga`, `gm`, `gn`, `gp` keep their Vim meanings; buffer navigation uses Neovim's native `]b`/`[b`, alternate file is `Ctrl-^`.
- `gw` becomes a daily-driven label jump (flash.nvim; see ADR 0007), knowingly sacrificing Vim's `gw` format-in-place operator — `gq` remains for formatting. Like `gi`, an explicit casualty, not an oversight.
- In terminal buffers only, normal-mode `Ctrl-o` goes to the running program (Claude Code's transcript view, for one) and returns to terminal mode. Vim's jump-back there swaps the terminal out of its window, which is never what you want from a terminal. Everywhere else `Ctrl-o` is Vim's jumplist. Unlike `gi`/`gw`, this gives up nothing you'd use.
