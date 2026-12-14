;; Exercise the compiled statusline without the config, plugins or external tools.
(local api vim.api)
(set vim.env.PATH (vim.fn.tempname))
(tset package.loaded :config.statusline.style (dofile "lua/config/statusline/style.lua"))
(local layout (dofile "lua/config/statusline/layout.lua"))
(tset package.loaded :config.statusline.layout layout)

(fn tail [width]
  "Read the visible metadata after the cursor position at a given window width."
  (local line (layout.build {:file :main :line 12 :col 3 : width
                             :encoding :latin1 :line_ending :LF :filetype :lua}))
  (line:match "12:3(.*)$"))

(assert (= (tail 59) " "))
(assert (= (tail 60) (tail 79) "  lua "))
(assert (= (tail 80) (tail 89) "  latin1  lua "))
(assert (= (tail 90) "  latin1  LF  lua "))
(assert (= (layout.build {:mode_label :NOR :file :example :crumbs :scope :line 1 :col 2})
           " NOR %=example › scope%=1:2 "))

(local line (dofile "lua/config/statusline.lua"))
(tset package.loaded :config.statusline line)
(local root (vim.fn.tempname))
(vim.fn.mkdir (.. root "/.git") :p)
(local head (.. root "/.git/HEAD"))
(vim.fn.writefile ["ref: refs/heads/example-branch"] head)
(api.nvim_buf_set_name 0 (.. root "/demo.txt"))
(set vim.b.config_branch :stale-branch)
(set vim.o.columns 160)

(fn hooks []
  "Count the buffer and directory events used to refresh Git metadata."
  (length (api.nvim_get_autocmds {:group :config.statusline})))

(fn visible? [text]
  "Evaluate the installed expression as Neovim does when drawing a window."
  (local result (api.nvim_eval_statusline vim.o.statusline {:maxwidth vim.o.columns}))
  (not= nil (result.str:find text 1 true)))

(line.setup {:git false :breadcrumbs false})
(line.setup)
(assert (and (= 0 (hooks)) (visible? "demo.txt") (not (visible? :stale-branch))))
(assert (not (or (. package.loaded :config.git) (. package.loaded :config.breadcrumbs))))

;; Turn the integrations on independently and keep the previous choice on partial setup.
(tset package.loaded :config.git (dofile "lua/config/git.lua"))
(line.setup {:git true})
(assert (and (= 4 (hooks)) (visible? :example-branch)))
(assert (not (. package.loaded :config.async)))
(tset package.loaded :config.breadcrumbs {:separator " / " :trail (fn [] "demo-scope")})
(line.setup {:breadcrumbs true})
(assert (and (visible? :example-branch) (visible? "demo.txt / demo-scope")))
(line.setup {:git false})
(assert (and (= 0 (hooks)) (not (visible? :example-branch)) (visible? :demo-scope)))
(vim.fn.writefile ["ref: refs/heads/new-branch"] head)
(line.setup {:git true :breadcrumbs false})
(assert (and (= 4 (hooks)) (visible? :new-branch) (not (visible? :demo-scope))))
(print "Standalone statusline and field widths verified")
