(import-macros {: set-options : augroup} :fnl.config.macros)

(set-options
  (enable number relativenumber)
  (signcolumn :yes)
  (updatetime 250)
  (enable ignorecase smartcase)
  (enable splitright splitbelow)

  ;; The statusline already shows the mode and current file.
  (disable showmode)
  (showtabline 0)
  (winborder :single)

  ;; Filetype plugins own expandtab so Go keeps real tabs.
  (tabstop 4)
  (shiftwidth 4)
  (enable wrap linebreak breakindent)

  ;; Restore the layout without reviving terminal jobs.
  (sessionoptions [:blank :buffers :curdir :folds :help :tabpages :winsize])

  ;; Limit matches from the omnifunc, current buffer, other windows and loaded buffers.
  (enable autocomplete)
  (complete ["o^10" ".^5" "w^5" "b^5"])
  (completeopt [:menuone :noselect :fuzzy :popup])
  (wildmode ["noselect:lastused" :full])
  (wildcharm 26) ; Ctrl-Z
  (append shortmess "cS")
  (append wildoptions :fuzzy))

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
