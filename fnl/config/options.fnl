;; Set editor defaults before plugins and filetype settings take effect.
(import-macros {: augroup} :fnl.config.macros)

(set vim.o.number true)
(set vim.o.relativenumber true)
(set vim.o.signcolumn :yes)
(set vim.o.updatetime 250)

(set vim.o.ignorecase true)
(set vim.o.smartcase true)
(set vim.o.splitright true)
(set vim.o.splitbelow true)

;; The statusline already shows the mode and current file.
(set vim.o.showmode false)
(set vim.o.showtabline 0)
(set vim.o.winborder :single)

;; Filetype plugins own expandtab so Go keeps real tabs.
(set vim.o.tabstop 4)
(set vim.o.shiftwidth 4)
(set vim.o.wrap true)
(set vim.o.linebreak true)
(set vim.o.breakindent true)

;; Restore the layout without reviving terminal jobs.
(set vim.o.sessionoptions [:blank :buffers :curdir :folds :help :tabpages :winsize])

;; Limit matches from the omnifunc, current buffer, other windows and loaded buffers.
(set vim.o.autocomplete true)
(set vim.o.complete ["o^10" ".^5" "w^5" "b^5"])
(set vim.o.completeopt [:menuone :noselect :fuzzy :popup])
(set vim.o.wildmode ["noselect:lastused" :full])
(set vim.o.wildcharm 26) ; Ctrl-Z

(vim.opt.shortmess:append "cS")
(vim.opt.wildoptions:append :fuzzy)

(each [_ side (ipairs [:top :bottom :left :right])]
  (tset vim.g (.. "neovide_padding_" side) 15))
(set vim.g.neovide_input_macos_option_key_is_meta :both)

(augroup :config.cmdlinecomplete
  (autocmd :CmdlineChanged {:pattern [":" "/" "\\?"]} [] (vim.fn.wildtrigger)))

(vim.diagnostic.config {:severity_sort true :signs true
                        :virtual_text {:current_line false}
                        :virtual_lines {:current_line true}})

(fn enable-ui2 []
  "Enable the message pager and command line for an attached UI. Headless callers can retry later."
  ((. (require :vim._core.ui2) :enable)))

(enable-ui2)
{:enable_ui2 enable-ui2}
