;; Export Neovim's Redshift palettes to terminal and editor theme files.
(local theme (require :config.themes.redshift))
(local palette theme.palettes.redshift)
(local midnight (. theme.palettes :redshift-midnight))
(local variants
  {:redshift {:name "Redshift" : palette}
   :redshift-midnight {:name "Redshift Midnight" :palette midnight}})

(fn ghostty [p name]
  "Render Ghostty and Rex colors with the same zero-based ANSI slots as Neovim."
  (local lines [(.. "# " (or name variants.redshift.name)
                    ": generated from lua/config/redshift.lua by `make extras`.")
                (.. "background = " p.canvas)
                (.. "foreground = " p.text)
                (.. "cursor-color = " p.fill)
                (.. "cursor-text = " p.fill_ink)
                (.. "selection-background = " p.selection)
                (.. "selection-foreground = " p.strong)])
  (each [i color (ipairs (theme.terminal p))]
    (table.insert lines (string.format "palette = %d=%s" (- i 1) color)))
  lines)

(fn json-lines [value]
  "Keep generated JSON stable across builds for readable diffs."
  (vim.split (vim.json.encode value {:indent "  " :sort_keys true}) "\n" {:plain true}))

(fn zed [p name]
  "Render a named Zed theme family with the selected terminal palette."
  (local render (require :config.themes.redshift.zed))
  (json-lines (render p (or name variants.redshift.name) (theme.terminal p))))

(fn sublime [p]
  "Render the Redshift color scheme for Sublime Text 4."
  (local render (require :config.themes.redshift.sublime))
  (json-lines (render p variants.redshift.name)))

(local extras
  {"extras/sublime/Redshift.sublime-color-scheme" #(sublime palette)})
(each [id {: name : palette} (pairs variants)]
  (tset extras (.. "extras/ghostty/" id) #(ghostty palette name))
  (tset extras (.. "extras/zed/" id ".json") #(zed palette name)))

{: palette : midnight : variants : ghostty : zed : sublime : extras
 :highlights theme.highlights :terminal theme.terminal :apply theme.apply}
