# Built-in directory browser

`Space E` opens the workspace root with Neovim 0.13’s directory browser.
Use `Space g` for review navigation and the existing fuzzy pickers on `Space e`
and `Space .` for directory search and previews.

The browser uses a buffer-local working directory. File pickers use the
browsed repository, while worktree operations use the window’s working directory.
