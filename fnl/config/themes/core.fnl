;; Apply a theme's highlights and terminal colors when its variant is selected.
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
  (fn activate [variant]
    "Resolve the requested palette before changing any editor state."
    (local name (or (and theme.palettes variant) theme.name))
    (local palette (if theme.palettes
                       (assert (. theme.palettes name) (.. "unknown theme " name))
                       theme.palette))
    (apply name (or theme.background palette.background)
           (theme.highlights palette) (theme.terminal palette)))
  (doto theme (tset :apply activate)))

{: apply : define}
