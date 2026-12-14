;; Check language selection and shared LSP hooks without plugins or server binaries.
(local api vim.api)
(vim.opt.runtimepath:prepend (assert (vim.uv.cwd)))
(set vim.env.PATH (vim.fn.tempname))
(local lsp (require :config.lsp))
(local buf (api.nvim_get_current_buf))

(fn hooks []
  "Count the shared hooks independently of the language-specific ones."
  (length (api.nvim_get_autocmds {:group :config.lsp})))

(vim.lsp.config :unrelated {:cmd [:unrelated] :filetypes [:unrelated]})
(vim.lsp.enable :unrelated)
(lsp.setup {:languages [:python :fennel]
            :completion false :document_highlight false :hover false})
(lsp.setup)
(assert (and (= 0 (hooks)) (vim.lsp.is_enabled :pyright) (vim.lsp.is_enabled :fennel_ls)))
(assert (= lsp.use_project_venv lsp.servers.pyright.on_init))
(each [_ key (ipairs [:go :typescript :java :lua])]
  (assert (not (. package.loaded (.. "config.languages." key)))))
(assert (not (. package.loaded :config.document_highlight)))

(var requests 0)
(set vim.lsp.buf.hover (fn [] (set requests (+ requests 1))))
(lsp.hover)
(assert (and (= requests 1) (= "" (vim.fn.maparg "<Esc>" :n))))

;; Reject a bad selection before disabling anything in the current one.
(assert (not (pcall lsp.setup {:languages [:python :python]})))
(assert (not (pcall lsp.setup {:languages [:missing_language]})))
(assert (and (vim.lsp.is_enabled :fennel_ls) (vim.lsp.is_enabled :pyright)))

(lsp.setup {:languages [:java]})
(lsp.setup)
(assert (= 1 (length (api.nvim_get_autocmds {:group :config.lsp.java}))))
(assert (and (vim.lsp.is_enabled :jdtls) (not (vim.lsp.is_enabled :pyright))))
(assert (not (or lsp.servers.pyright lsp.use_project_venv (vim.lsp.is_enabled :fennel_ls))))
(lsp.setup {:languages []})
(assert (and (= 0 (vim.fn.exists "#config.lsp.java")) (not (next lsp.servers))))
(assert (and (not (vim.lsp.is_enabled :jdtls)) (vim.lsp.is_enabled :unrelated)))

;; Selecting gopls must leave the buffer tools unloaded until a caller uses them.
(lsp.setup {:languages [:go]})
(local go (require :config.languages.go))
(assert (and (vim.lsp.is_enabled :gopls) (= lsp.go_format go.format)))
(assert (not (. package.loaded :config.go)))
(assert (= "main_test.go" (go.alternate_path "main.go")))
(assert (= 0 (vim.fn.exists ":GoAlternate")))
(lsp.setup {:languages []})
(assert (and (not lsp.go_format) (not (vim.lsp.is_enabled :gopls))))

;; An existing client should see changed settings without another LspAttach.
(local client {:id 42 :attached_buffers {buf true} :supports_method (fn [] true)})
(local get-clients vim.lsp.get_clients)
(set vim.lsp.get_clients (fn [] [client]))
(local changes [])
(set vim.lsp.completion.enable
  (fn [on id target]
    (assert (and (= id client.id) (= target buf)))
    (table.insert changes on)))
(lsp.setup {:completion true})
(assert (and (= 1 (hooks)) (not (. package.loaded :config.document_highlight))))
(lsp.setup {:document_highlight true})
(assert (and vim.b.config_document_highlight (= 2 (vim.fn.exists ":DocumentHighlightToggle"))))
(lsp.setup {:completion false :document_highlight false})
(set vim.lsp.get_clients get-clients)
(assert (and (= 0 (hooks)) (vim.deep_equal changes [true false])))
(assert (and (not vim.b.config_document_highlight) (= 0 (vim.fn.exists ":DocumentHighlightToggle"))))
(print "Standalone LSP selection and hook reloads verified")
