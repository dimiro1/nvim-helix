;; Check key callbacks, split actions and mapping ownership in a clean Neovim.
(var calls [])
(var actions nil)
(var loading true)

(fn spy [module]
  "Record plugin calls without opening a picker, changing a buffer or touching the clipboard."
  (when loading
    (assert (= module :config.keymap_actions) (.. "Unexpected keymap dependency: " module)))
  (if (= module :config.keymap_actions) actions
      (setmetatable {}
        {:__index (fn [_ method]
                    (fn [...]
                      (table.insert calls [module method ...])))})))

(var mode :n)
(local editor {:fn {:mode (fn [] mode)} :v {:count1 1} :lsp vim.lsp})
(local env {:require spy :vim editor})

(fn load-module [path]
  "Load compiled Lua with the same editor state and plugin spies for every callback."
  ((_G.setfenv (assert (loadfile path)) env)))

(set actions (load-module "lua/config/keymap_actions.lua"))
(local specs (load-module "lua/config/keymap_specs.lua"))
(set loading false)
(assert (= 0 (length calls)) "Callbacks ran when the module loaded")

(fn check [lhs modes desc ...]
  "Find a mapping by key and mode and verify its description and exact call arguments."
  (local spec (: (vim.iter specs) :find
                 (fn [[keys key]] (and (= key lhs) (vim.deep_equal keys modes)))))
  (assert (and spec (= (. spec 4) desc)) (.. "Mapping differs for " lhs))
  (set calls [])
  ((. spec 3))
  (assert (vim.deep_equal calls [[...]]) (.. "Callback differs for " lhs)))

(check "<Leader>f" :n "Open file picker (workspace root)" :config.pickers :files)
(check "<Leader>F" :n "Open file picker (current dir)" :config.pickers :files_cwd)
(check "<Leader>g" :n "Open changed file picker" :config.pickers :changed_files)
(check "<Leader>w" :n "Window mode" :which-key :show {:keys "<C-w>"})
(check "<C-w><" :n "Move vertical separator left" :config.windows :resize_width "<")
(check "<C-w>>" :n "Move vertical separator right" :config.windows :resize_width ">")
(for [index 1 4]
  (local desc (.. "Go to window " index))
  (check (.. "<C-w>" index) :n desc :config.windows :focus index)
  (check (.. "<C-" index ">") [:n :i :t] desc :config.windows :focus index))
(check "gr" :n "Goto references" :config.pickers :references)
(check "gw" [:n :x] "Jump (flash)" :flash :jump)
(check "<Leader>q" :n "Close buffer (keep splits)" :mini.bufremove :delete)
(check "<Leader>G" :n "Toggle git diff overlay" :mini.diff :toggle_overlay 0)
(check "<Leader>l" [:n :x] "Copy git permalink" :config.permalink :copy)
(check "<Leader>L" [:n :x] "Open git permalink in browser" :config.permalink :open)

;; The same callback must read mode and count afresh on each invocation.
(check "<Leader>omj" [:n :x] "Move text down" :mini.move :move_line :down)
(set mode :v)
(check "<Leader>omj" [:n :x] "Move text down" :mini.move :move_selection :down)

(fn quotes [opts]
  "Verify the inner quote object forwards the current count and selection mode."
  (check "iq" [:x :o] "Quotes (inner)" :mini.ai :select_textobject :i :q opts))

(quotes {:n_times 1})
(set editor.v.count1 3)
(each [_ forced (ipairs ["" :v :V "\022"])]
  (set mode (.. "no" forced))
  (quotes {:n_times 3 :operator_pending true :vis_mode (if (= forced "") :v forced)}))

(fn object [key label query]
  "Check both inner and outer Tree-sitter selections."
  (local module :nvim-treesitter-textobjects.select)
  (check (.. "i" key) [:x :o] (.. label " (inner)") module :select_textobject (.. query ".inner") :textobjects)
  (check (.. "a" key) [:x :o] (.. label " (around)") module :select_textobject (.. query ".outer") :textobjects))

(object "f" "Function" "@function")
(object "c" "Type" "@class")
(object "a" "Argument" "@parameter")

(fn motion [key label query]
  "Check both directions of each Tree-sitter motion."
  (local module :nvim-treesitter-textobjects.move)
  (check (.. "]" key) [:n :x :o] (.. "Next " label) module :goto_next_start query :textobjects)
  (check (.. "[" key) [:n :x :o] (.. "Previous " label) module :goto_previous_start query :textobjects))

(motion "f" "function" "@function.outer")
(motion "t" "type" "@class.outer")
(motion "a" "argument" "@parameter.inner")
;; A standalone window module must work before any mappings or plugins are installed.
(local windows (dofile "lua/config/windows.lua"))
(vim.cmd "rightbelow vsplit")
(local right (vim.api.nvim_get_current_win))
(windows.focus 1)
(local left (vim.api.nvim_get_current_win))
(assert (not= left right))
(local width (vim.api.nvim_win_get_width left))
(windows.resize_width ">" 3)
(assert (= (+ width 3) (vim.api.nvim_win_get_width left)))
(windows.focus 2)
(assert (= right (vim.api.nvim_get_current_win)))
(windows.resize_width "<" 3)
(assert (= width (vim.api.nvim_win_get_width left)))
(vim.cmd.only)

;; Only the built-in LSP mappings should yield their prefix to the references picker.
(vim.opt.runtimepath:prepend (assert (vim.uv.cwd)))
(local keymaps (require :config.keymaps))
(local replacement (fn [] nil))
(vim.keymap.set :n :grn replacement {:desc "vim.lsp.buf.rename()"})
(vim.keymap.set :x :grz ":echo 'example'<CR>")
(keymaps.setup)
(keymaps.setup)
(assert (= replacement (. (vim.fn.maparg :grn :n false true) :callback)))
(assert (= ":echo 'example'<CR>" (vim.fn.maparg :grz :x)))
(assert (= "" (vim.fn.maparg :gra :n) (vim.fn.maparg :gra :x)))
(assert (not (. package.loaded :config.windows)))
(print "Generated keymaps, standalone window actions and mapping ownership verified")
