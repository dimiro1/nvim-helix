(import-macros {: github-plugins} :fnl.config.pack
               {: augroup} :fnl.config.macros)

(local specs
  (github-plugins
    "ibhagwan/fzf-lua"
    ;; Both default branches are frozen legacy versions.
    ["nvim-treesitter/nvim-treesitter" {:version :main}]
    ["nvim-treesitter/nvim-treesitter-textobjects" {:version :main}]
    "nvim-treesitter/nvim-treesitter-context"
    "tpope/vim-surround"
    "tpope/vim-repeat"
    "tpope/vim-fugitive"
    "coder/claudecode.nvim"
    "folke/which-key.nvim"
    "nvim-mini/mini.nvim"
    "folke/flash.nvim"
    ["rose-pine/neovim" {:name :rose-pine}]
    "savq/melange-nvim"
    "54L1M/Oshen.nvim"))

(local parsers [:go :gomod :java :javascript :typescript :tsx :python :lua :fennel])
(local plugins {: specs : parsers})

(fn backup-tree [path]
  "Move the retired nvim-tree checkout to a backup before removing its lock entry."
  (local name "nvim-tree.lua")
  (local (dir err) (vim.uv.fs_mkdtemp (.. (vim.fn.stdpath :data) "/nvim-tree-backup.XXXXXX")))
  (if (not dir)
      (vim.notify (.. "Could not back up nvim-tree: " (tostring err)) vim.log.levels.WARN)
      (let [saved (vim.fs.joinpath dir name)
            (moved move-err) (vim.uv.fs_rename path saved)]
        (if (not moved)
            (do
              (vim.uv.fs_rmdir dir)
              (vim.notify (.. "Could not move nvim-tree to its backup: " (tostring move-err))
                          vim.log.levels.WARN))
            (case (pcall vim.pack.del [name])
              (false reason)
              (do
                (when (vim.uv.fs_rename saved path) (vim.uv.fs_rmdir dir))
                (vim.notify (.. "Could not remove nvim-tree from the lockfile: " (tostring reason))
                            vim.log.levels.WARN)))))))

(fn setup-packages []
  "Load the configured packages and back up an inactive nvim-tree left by an older checkout."
  (vim.pack.add plugins.specs)
  ;; vim.pack rediscovers installed checkouts even when the lockfile omits them.
  (local installed (vim.pack.get nil {:info false}))
  (local tree (: (vim.iter installed) :find
                 #(and (= $1.spec.name "nvim-tree.lua")
                       (= $1.spec.src "https://github.com/nvim-tree/nvim-tree.lua")
                       (not $1.active))))
  (when tree (backup-tree tree.path)))

(fn configure [module ...]
  "Load a plugin at its place in the startup sequence and pass its native setup arguments."
  ((. (require module) :setup) ...))

(fn treesitter-lang [filetype]
  "Resolve filetype aliases after plugin startup and restrict highlighting to configured parsers."
  (local lang (vim.treesitter.language.get_lang filetype))
  (when (and lang (vim.tbl_contains parsers lang)) lang))

(fn setup-treesitter []
  "Install parsers and enable highlighting, syntax-aware navigation and sticky scope headers."
  ((. (require :nvim-treesitter) :install) parsers)
  (augroup :config.treesitter
    (autocmd :FileType {} [ev]
      ;; Keep legacy syntax while the parser is compiling on first boot.
      (local lang (treesitter-lang ev.match))
      (when lang (pcall vim.treesitter.start ev.buf lang))))
  (configure :nvim-treesitter-textobjects {:select {:lookahead true} :move {:set_jumps true}})
  (configure :treesitter-context {:max_lines 3}))

(fn setup-fzf []
  "Lead with filenames, keep Zoxide ranking and scroll both previewers by half a page."
  (configure :fzf-lua
    {:defaults {:formatter :path.filename_first}
     :ui_select (fn [{: kind}] (if (= kind :zoxide) {:fzf_opts {"--no-sort" true}} {}))
     ;; The first element keeps the plugin's default key bindings.
     :keymap {:builtin {1 true "<C-d>" :preview-half-page-down "<C-u>" :preview-half-page-up}
              :fzf {1 true :ctrl-d :preview-half-page-down :ctrl-u :preview-half-page-up}}}))

(fn setup-hipatterns []
  "Match whole words such as TODO and preview hex colors inline."
  (local hipatterns (require :mini.hipatterns))
  (local highlighters
    (collect [_ name (ipairs [:Fixme :Hack :Todo :Note])]
      (values (name:lower) {:pattern (.. "%f[%w]()" (name:upper) "()%f[%W]")
                            :group (.. "MiniHipatterns" name)})))
  (set highlighters.hex_color (hipatterns.gen_highlighter.hex_color {:style :inline}))
  (hipatterns.setup {: highlighters}))

(fn setup-indentscope []
  "Draw the current indentation scope without taking over motions or text objects."
  (local scope (require :mini.indentscope))
  (scope.setup {:symbol "┊" :draw {:animation (scope.gen_animation.none)}
                :mappings {:object_scope "" :object_scope_with_border "" :goto_top "" :goto_bottom ""}}))

(fn setup-editing []
  "Group text operations under Space o and leave native operators and motions available."
  (configure :mini.pairs)
  (configure :mini.splitjoin)
  (configure :mini.bufremove)
  (configure :mini.move)
  (configure :mini.align {:mappings {:start "" :start_with_preview "<Leader>oa"}})
  (configure :mini.operators
    {:evaluate {:prefix "<Leader>o="} :exchange {:prefix "<Leader>ox"}
     :multiply {:prefix "<Leader>od"} :replace {:prefix "<Leader>or"} :sort {:prefix "<Leader>os"}})

  (setup-hipatterns)
  (setup-indentscope)

  ;; Only the explicitly mapped quote and pair objects use mini.ai. Angle brackets
  ;; are often comparisons, so leave them out of the closest-pair search.
  (configure :mini.ai
    {:custom_textobjects {:m [["%b()" "%b[]" "%b{}" "%b\"\"" "%b''" "%b``"] "^.().*().$"]}
     :mappings {:around "" :inside "" :around_next "" :inside_next ""
                :around_last "" :inside_last "" :goto_left "" :goto_right ""}})
  (configure :flash {:labels :arstneiodhgm :label {:uppercase false}
                     :modes {:char {:enabled false} :search {:enabled false}}})
  (configure :mini.diff
    {:view {:style :sign :signs {:add "▍" :change "▍" :delete "▔"}}
     :mappings {:goto_first "[G" :goto_prev "[g" :goto_next "]g" :goto_last "]G"}}))

(fn setup-which-key []
  "Show key hints on selected prefixes and name the window and text operation groups."
  (configure :which-key
    {:preset :classic :delay 250 :icons {:mappings false}
     :plugins {:marks false :spelling {:enabled false}}
     :triggers [{1 "<Leader>" :mode [:n :x]} {1 "<C-w>" :mode :n}
                {1 :g :mode [:n :x]} {1 :z :mode [:n :x]}
                {1 "]" :mode :n} {1 "[" :mode :n} {1 "\"" :mode :n} {1 "<C-r>" :mode :i}]
     :spec [{1 "<Leader>w" :group :window :proxy "<C-w>"}
            {1 "<Leader>o" :group "text operations" :mode [:n :x]}
            {1 "<Leader>om" :group "move text" :mode [:n :x]}]}))

(fn setup []
  "Load packages before configuring them and apply the theme after plugin defaults."
  (setup-packages)
  (setup-treesitter)
  (setup-fzf)
  (setup-editing)
  (configure :claudecode {:terminal {:provider :native}})
  (setup-which-key)
  (configure :oshen)
  (vim.cmd.colorscheme :redshift-midnight))

(doto plugins
  (tset :treesitter_lang treesitter-lang)
  (tset :setup_packages setup-packages)
  (tset :setup setup))
