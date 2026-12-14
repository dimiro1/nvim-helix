;; Check plugin declarations before Neovim loads any packages.
(import-macros {: github-plugins} :fnl.config.pack)
(local fennel (require :fennel))

(local specs
  (github-plugins "ibhagwan/fzf-lua"
                  ["nvim-treesitter/nvim-treesitter" {:version :main}]
                  ["rose-pine/neovim" {:name :rose-pine}]))
(assert (= (length specs) 3))
(assert (= (. specs 1 :src) "https://github.com/ibhagwan/fzf-lua"))
(assert (= (. specs 1 :name) nil))
(assert (= (. specs 2 :version) :main))
(assert (= (. specs 3 :name) :rose-pine))
(assert (= (. specs 3 :src) "https://github.com/rose-pine/neovim"))

(fn reject [entries message]
  "Check that invalid declarations fail during compilation, before vim.pack runs."
  (local src (.. "(import-macros {: github-plugins} :fnl.config.pack) (github-plugins " entries ")"))
  (local (ok result) (pcall fennel.compileString src))
  (assert (and (not ok) (string.find (tostring result) message 1 true)) (tostring result)))

(reject ":missing-owner" "Expected GitHub owner/repo")
(reject ":owner/repo/extra" "Expected GitHub owner/repo")
(reject "[:owner/repo {} {}]" "Expected owner/repo or")
(reject "[:owner/repo :main]" "Expected vim.pack options")
(reject "[:owner/repo {:src :other}]" "already supplies :src")
(reject ":a/project :b/project" "Duplicate plugin name: project")
(reject ":a/project.git :b/project" "Duplicate plugin name: project")
(reject "[:a/one {:name :two}] :b/two" "Duplicate plugin name: two")
(reject "[:owner/repo {:name :bad/path}]" "Invalid plugin name")
(reject "[:owner/repo {:name false}]" "Invalid plugin name")

;; The package list must be readable before Neovim or any plugins are available.
(local plugins (dofile "lua/config/plugins.lua"))
(assert (> (length plugins.specs) 0))
(assert (= (type plugins.setup) :function))
(print "Plugin declarations verified")
