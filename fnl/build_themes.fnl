(local argv _G.arg)
(local tmp (. argv 1))
(local ratio (. (dofile "tests/helpers/contrast.lua") :ratio))
(local ns (vim.api.nvim_create_namespace :validate-highlights))
(local emitted {})

;; Redshift deliberately keeps borders and line numbers faint.
(local decoration {:FloatBorder true :WinSeparator true :TreesitterContextLineNumber true})

(fn hex? [value]
  "Accept an opaque RGB color for Neovim."
  (and (= :string (type value)) (value:match "^#%x%x%x%x%x%x$")))

(fn check [family name palette theme]
  "Catch missing roles at lookup time, before a nil value silently drops a highlight attribute."
  (fn lookup [_ role]
    "Resolve palette roles, including upstream's transparent Modus entries."
    (local value (. palette role))
    (assert (or (hex? value) (and (= family :modus) (= value :NONE)))
            (.. name " invalid palette role " role))
    value)
  (local checked (setmetatable {} {:__index lookup}))
  (local slots (theme.terminal checked))
  (assert (= (length slots) 16) (.. name " needs 16 terminal colors"))
  (for [i 1 16]
    (assert (hex? (. slots i)) (.. name " invalid terminal color " (- i 1))))
  (each [group attrs (pairs (theme.highlights checked))]
    (vim.api.nvim_set_hl ns group attrs)
    (when (and (= family :redshift) attrs.fg attrs.bg (not (. decoration group)))
      (local r (ratio attrs.fg attrs.bg))
      (assert (>= r 4.5) (string.format "%s %s contrast %.2f is below 4.5" name group r)))))

(fn emit [theme name]
  "Write a native colorscheme entry into the staging directory after validating its palette."
  (assert (not (. emitted name)) (.. "Duplicate colorscheme " name))
  (local palette (or theme.palette (assert (. theme.palettes name) (.. "Missing palette " name))))
  (local background (or theme.background palette.background))
  (assert (or (= background :light) (= background :dark)) (.. name " invalid background"))
  (check theme.name name palette theme)
  (local argument (if theme.themes (.. "'" name "'") ""))
  (local file (.. tmp "/colors/" name ".lua"))
  (local lines [(.. "-- Generated from fnl/config/themes/" theme.name ".fnl by make fennel. Edit the Fennel source.")
                (.. "require('config.themes." theme.name "').apply(" argument ")")])
  (assert (= 0 (vim.fn.writefile lines file)) (.. "Cannot write " file))
  (tset emitted name true))

;; Resolve staged builders first, including on a checkout without generated files.
(vim.opt.runtimepath:prepend ".")
(vim.opt.runtimepath:prepend tmp)
(for [i 2 (length argv)]
  (local family (. argv i))
  (local theme (require (.. "config.themes." family)))
  (assert (= family theme.name) (.. "Expected colorscheme name " family))
  (each [_ name (ipairs (or theme.themes [family]))]
    (emit theme name))
  (when theme.themes
    (assert (= (vim.tbl_count theme.palettes) (length theme.themes))
            (.. family " has unlisted palettes"))))

(local redshift (require :config.redshift))
(assert (= redshift.highlights (require :config.redshift_highlights)) "Redshift must use its generated highlights")
(each [name variant (pairs redshift.variants)]
  (check :redshift name variant.palette redshift))
