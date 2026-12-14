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

(fn setup [name ...]
  "Start one feature before loading the next and return its public functions."
  (local feature (require name))
  (feature.setup ...)
  feature)

(setup :config.plugins)
(setup :config.lsp
  {:languages [:go :typescript :python :java :fennel :lua]
   :completion true
   :document_highlight true
   :hover true})
(setup :config.annotate)
(setup :config.keymaps)
(local pickers (setup :config.pickers))
(setup :config.zoxide)
(setup :config.worktrunk_command)
(setup :config.review {:on_first_visit pickers.changed_files})
(setup :config.permalink)
(setup :config.processes)
(setup :config.statusline)
(setup :config.terminal)
(setup :config.zoom)
(setup :config.claude)
(setup :config.termbg)
nil
