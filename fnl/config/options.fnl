(import-macros {: augroup} :fnl.config.macros)

(local defaults
  {:number true :relativenumber true :signcolumn :yes
   :updatetime 250
   :ignorecase true :smartcase true
   :splitright true :splitbelow true

   ;; The statusline already shows the mode and current file.
   :showmode false :showtabline 0 :winborder :single

   ;; Filetype plugins own expandtab so Go keeps real tabs.
   :tabstop 4 :shiftwidth 4
   :wrap true :linebreak true :breakindent true

   ;; Restore the layout without reviving terminal jobs.
   :sessionoptions [:blank :buffers :curdir :folds :help :tabpages :winsize]

   ;; Limit matches from the omnifunc, current buffer, other windows and loaded buffers.
   :autocomplete true
   :complete ["o^10" ".^5" "w^5" "b^5"]
   :completeopt [:menuone :noselect :fuzzy :popup]
   :wildmode ["noselect:lastused" :full]
   :wildcharm 26}) ; Ctrl-Z

(each [name value (vim.spairs defaults)]
  (tset vim.o name value))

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
