(fn apply [name background groups terminal]
  "Install prepared highlights and the zero-based ANSI palette in the current editor."
  (set vim.o.termguicolors true)
  ;; Changing background can reload the previous colorscheme while its name is set.
  (set vim.g.colors_name nil)
  (set vim.o.background background)
  (vim.cmd "highlight clear")
  (set vim.g.colors_name name)
  (each [group attrs (pairs groups)]
    (vim.api.nvim_set_hl 0 group attrs))
  (each [i color (ipairs terminal)]
    (tset vim.g (.. "terminal_color_" (- i 1)) color)))

(fn define [theme]
  "Keep palette inspection side-effect free until the colorscheme calls apply."
  (fn activate []
    "Build fresh groups and terminal colors from this theme's palette."
    (apply theme.name theme.background (theme.highlights theme.palette) (theme.terminal theme.palette)))
  (doto theme (tset :apply activate)))

{: apply : define}
