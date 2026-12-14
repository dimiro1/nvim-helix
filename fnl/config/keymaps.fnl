(local specs (require :config.keymap_specs))

;; Remove Neovim's longer gr mappings so references open immediately.
(fn remove-default-gr-family []
  (each [_ mode (ipairs [:n :x])]
    (each [_ mapping (ipairs (vim.api.nvim_get_keymap mode))]
      (when (and (vim.startswith mapping.lhs "gr") (> (length mapping.lhs) 2))
        (pcall vim.keymap.del mode mapping.lhs)))))

(fn setup []
  (remove-default-gr-family)
  (each [_ spec (ipairs specs)]
    (local [modes lhs action desc] spec)
    (vim.keymap.set modes lhs action
      {: desc :silent true :remap spec.remap :expr spec.expr
       :replace_keycodes spec.replace_keycodes})))

{: specs : setup :remove_default_gr_family remove-default-gr-family
 :width_resize_cmd (. (require :config.keymap_actions) :width_resize_cmd)}
