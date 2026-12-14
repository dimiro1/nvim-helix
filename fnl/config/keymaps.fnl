;; Install global mappings and resolve conflicts with Neovim's defaults.
(local specs (require :config.keymap_specs))

(fn default-gr? [{: lhs : callback}]
  "Recognize Neovim's gr callbacks even when a replacement uses the same description."
  (and (lhs:match "^gr.") (= :function (type callback))
       (let [source (. (debug.getinfo callback "S") :source)]
         ;; Neovim ships this module either embedded or as a runtime file.
         (or (= source "@vim/_core/defaults")
             (vim.endswith source "/vim/_core/defaults.lua")))))

(fn remove-default-gr-family []
  "Remove Neovim's longer gr shortcuts and preserve user and plugin mappings."
  (each [_ mode (ipairs [:n :x])]
    (each [_ mapping (ipairs (vim.api.nvim_get_keymap mode))]
      (when (default-gr? mapping)
        (vim.keymap.del mode mapping.lhs)))))

(fn setup []
  "Install the global mappings with their descriptions and per-binding options."
  (remove-default-gr-family)
  (each [_ spec (ipairs specs)]
    (local [modes lhs action desc] spec)
    (vim.keymap.set modes lhs action
      {: desc :silent true :remap spec.remap :expr spec.expr
       :replace_keycodes spec.replace_keycodes})))

{: specs : setup :remove_default_gr_family remove-default-gr-family
 :width_resize_cmd (. (require :config.keymap_actions) :width_resize_cmd)}
