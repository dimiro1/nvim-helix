;; Set up the runtime paths and leaders, then start each feature in order.

;; Resolve the checkout from this file, even under nvim --clean -u /path/to/init.lua.
(local source (. (debug.getinfo 1 "S") :source))
(local root (vim.fn.fnamemodify (source:sub 2) ":p:h"))
(local site (.. (vim.fn.stdpath :data) "/site"))
(vim.opt.runtimepath:prepend root)
(vim.opt.runtimepath:append (.. root "/after"))
;; vim.pack finds plugins on packpath and Tree-sitter finds parsers on runtimepath.
(vim.opt.runtimepath:prepend site)
(vim.opt.packpath:prepend site)

(set vim.g.mapleader " ")
(set vim.g.maplocalleader " ")
(require :config.options)

;; Load each module only when its turn arrives. Plugins install the theme
;; and mappings before features register their own commands and hooks.
(local features
  [:config.plugins
   :config.lsp
   :config.annotate
   :config.keymaps
   :config.pickers
   :config.zoxide
   :config.worktrunk_command
   :config.review
   :config.permalink
   :config.processes
   :config.statusline
   :config.terminal
   :config.zoom
   :config.claude
   :config.termbg])

(each [_ name (ipairs features)]
  (local feature (require name))
  (feature.setup))
