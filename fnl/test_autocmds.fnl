;; Check that repeated setup leaves one working handler for each editor event.
(vim.opt.runtimepath:prepend ".")
(local api vim.api)

(fn load-feature [name editor io-override]
  "Run the generated module against a partial editor while keeping real Neovim autocommands."
  (local env (setmetatable {:vim (setmetatable editor {:__index vim}) :io io-override}
                           {:__index _G}))
  ((_G.setfenv (assert (loadfile (.. "lua/config/" name ".lua"))) env)))

;; Simulate startup before UIEnter, even in a -l test script.
(local editor
  {:v {:vim_did_enter 0}
   :api (setmetatable {:nvim_list_uis (fn [] [{:stdout_tty true}])
                       :nvim_get_hl (fn [] {:bg 0x123456})}
                      {:__index api})})
(var reports 0)
(fn record [_ seq]
  "Count terminal background updates, excluding the reset sequence."
  (when (not= seq "\027]111\027\\") (set reports (+ reports 1))))

(local bg (load-feature :termbg editor {:stdout {:write record}}))
(bg.setup)
(bg.setup)
(assert (= 0 reports) "Startup must wait for UIEnter")
(set editor.v.vim_did_enter 1)
(api.nvim_exec_autocmds :UIEnter {:group :config.termbg})
(assert (= 1 reports) "Expected one initial sync")

;; A truthy callback result must not unregister its handler.
(set reports 0)
(for [_ 1 2]
  (api.nvim_exec_autocmds :ColorScheme {:group :config.termbg}))
(assert (= 2 reports) "Expected one report per event after repeated setup")

(var installed true)
(fn executable [name]
  "Simulate uninstalling Zoxide between setup calls."
  (assert (= name :zoxide))
  (if installed 1 0))

(fn hooks [group event]
  "Count active handlers in a group, optionally restricted to one event."
  (length (api.nvim_get_autocmds {: group : event})))

(local dirs (load-feature :zoxide {:fn {: executable}}))
(dirs.setup)
(dirs.setup)
(assert (= 1 (hooks :config.zoxide :DirChanged)))
(set installed false)
(dirs.setup)
(assert (= 0 (hooks :config.zoxide :DirChanged)))
(assert (= 1 (hooks :config.zoxide :VimEnter)))

(local line (require :config.statusline))
(line.setup)
(line.setup)
(assert (= 1 (hooks :config.statusline.modes)))

(fn repaint [color]
  "Trigger every ColorScheme subscriber and read the repainted statusline badge."
  (api.nvim_set_hl 0 :Function {:fg color})
  (api.nvim_exec_autocmds :ColorScheme {})
  (. (api.nvim_get_hl 0 {:name :StatuslineModeNormal :link false}) :bg))

(assert (and (= (repaint 0x123456) 0x123456) (= reports 3)))
(bg.disable)
(assert (and (= (repaint 0xabcdef) 0xabcdef) (= reports 3))
        "Disabling sync must leave other groups intact")

;; Buffer zero must resolve at attachment, even across a later switch and unload.
(local refs (require :config.document_highlight))
(local original (api.nvim_get_current_buf))
(local buf (api.nvim_create_buf true false))
(api.nvim_set_current_buf buf)
(refs.attach 0)
(assert (refs.enabled buf))
(refs.toggle 0)
(assert (not (refs.enabled)))
(refs.toggle)
(api.nvim_set_current_buf original)
(assert (and (not (refs.enabled)) (refs.enabled buf)))
(api.nvim_buf_delete buf {:force true :unload true})
(assert (= 0 (vim.fn.exists (.. "#config.lsp.highlight." buf))))
(assert (= 0 (vim.fn.exists (.. "#config.lsp.providers." buf))))
(api.nvim_buf_delete buf {:force true})
(print "Generated autocommands verified")
