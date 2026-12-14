;; Check active packages and the behavior of their startup settings.
(import-macros {: deftest} :fnl.tests.macros)
(local (T child) (dofile "tests/helpers/editor.lua"))
(local {: eq : contains : eventually} (dofile "tests/helpers/expect.lua"))

(deftest T "exactly the configured plugins are active"
  (local active
    (child.lua_func
      (fn []
        (local names [])
        (local sources [])
        (each [_ p (ipairs (vim.pack.get nil {:info false}))]
          (when p.active
            (table.insert names p.spec.name)
            (table.insert sources p.spec.src)))
        (table.sort names)
        (table.sort sources)
        {: names : sources})))
  (local declared
    (vim.tbl_map (fn [spec] spec.src) (. (require :config.plugins) :specs)))
  (table.sort declared)
  (eq active.sources declared)
  (eq active.names
    [:Oshen.nvim :claudecode.nvim :flash.nvim :fzf-lua :melange-nvim :mini.nvim
     :nvim-treesitter :nvim-treesitter-context :nvim-treesitter-textobjects
     :rose-pine :vim-fugitive :vim-repeat :vim-surround :which-key.nvim]))

(deftest T "treesitter-context is set up"
  (local commands
    (child.lua_func
      (fn []
        (local out [])
        (each [name (pairs (vim.api.nvim_get_commands []))]
          (when (vim.startswith name :TSContext)
            (table.insert out name)))
        out)))
  (eq (> (length commands) 0) true))

(deftest T "treesitter branches are pinned to main"
  (local versions
    (child.lua_func
      (fn []
        (local out [])
        (each [_ p (ipairs (vim.pack.get))]
          (tset out p.spec.name p.spec.version))
        {:ts (. out :nvim-treesitter) :txo (. out :nvim-treesitter-textobjects)})))
  (eq versions {:ts :main :txo :main}))

(deftest T "installed parsers are discoverable in a clean child"
  (eq (child.lua_func #(= (vim.treesitter.language.add :go) true)) true))

(deftest T "the treesitter FileType hook is registered"
  (local count
    (child.lua_func
      (fn []
        (length (vim.api.nvim_get_autocmds {:group :config.treesitter :event :FileType})))))
  (eq count 1))

(deftest T "every installed parser highlights its filetypes"
  (local got
    (child.lua_func
      (fn []
        (local p (require :config.plugins))
        (local out [])
        (each [_ ft
         (ipairs
           [:go :gomod :java :javascript :javascriptreact :typescript :typescriptreact
            :python :lua :fennel])]
          (tset out ft (or (p.treesitter_lang ft) false)))
        out)))
  (eq got
    {:go :go
     :gomod :gomod
     :java :java
     :javascript :javascript
     :javascriptreact :javascript
     :typescript :typescript
     :typescriptreact :tsx
     :python :python
     :lua :lua
     :fennel :fennel}))

(deftest T "filetypes without an installed parser are left to legacy syntax"
  (eq
    (child.lua_func
      #(= ((. (require :config.plugins) :treesitter_lang) :markdown) nil))
    true)
  (eq
    (child.lua_func #(= ((. (require :config.plugins) :treesitter_lang) :text) nil))
    true))

(deftest T "opening a typescriptreact file starts the tsx highlighter"
  (local lang
    (child.lua_func
      (fn []
        (local path (.. (vim.fn.tempname) ".tsx"))
        (vim.fn.writefile ["export const A = () => <div />"] path)
        (vim.cmd.edit path)
        (local hl (. vim.treesitter.highlighter.active (vim.api.nvim_get_current_buf)))
        (or (and hl (hl.tree:lang)) false))))
  (eq lang :tsx))

(deftest T "Fennel source and macro files get highlighting and Lisp indentation"
  (each [_ file (ipairs [:keymap_specs.fnl :macros.fnlm])]
    (child.cmd (.. "edit fnl/config/" file))
    (eq child.bo.filetype :fennel)
    (eq child.bo.lisp true)
    (eq
      (child.lua_func
        (fn []
          (:
            (. vim.treesitter.highlighter.active (vim.api.nvim_get_current_buf) :tree)
            :lang)))
      :fennel)))

(deftest T "mini.pairs inserts a closing bracket and skips over it when typed"
  (child.type_keys "i(")
  (eq (child.api.nvim_buf_get_lines 0 0 -1 false) ["()"])
  (child.type_keys ")<Esc>")
  (eq (child.api.nvim_buf_get_lines 0 0 -1 false) ["()"]))

(deftest T "claudecode runs Claude in the native terminal, never snacks"
  (eq (child.lua_func #(. (require :claudecode) :state :initialized)) true)
  (eq
    (child.lua_func #(. (require :claudecode.terminal) :defaults :provider))
    :native))

(deftest T "claudecode commands are defined"
  (local commands (child.lua_func #(vim.tbl_keys (vim.api.nvim_get_commands []))))
  (each [_ name
   (ipairs
     [:ClaudeCode :ClaudeCodeFocus :ClaudeCodeSend :ClaudeCodeAdd
      :ClaudeCodeTreeAdd :ClaudeCodeDiffAccept :ClaudeCodeDiffDeny
      :ClaudeCodeStatus])]
    (eq (vim.tbl_contains commands name) true name)))

(deftest T "claudecode is reached by commands only, no mappings"
  (local hits
    (child.lua_func
      (fn []
        (local out [])
        (each [_ mode (ipairs ["n" "x" "o" "i" "t"])]
          (each [_ m (ipairs (vim.api.nvim_get_keymap mode))]
            (when (or (string.find (or m.rhs "") :ClaudeCode) (string.find (or m.desc "") :Claude))
              (table.insert out (.. mode " " m.lhs)))))
        out)))
  (eq hits []))

(deftest T "claudecode server starts at boot and advertises this Neovim to the CLI"
  (local lock
    (child.lua_func
      (fn []
        (local cc (require :claudecode))
        (local dir (. (require :claudecode.lockfile) :lock_dir))
        (local path (.. dir "/" cc.state.port ".lock"))
        (local data (vim.json.decode (table.concat (vim.fn.readfile path) "\n")))
        {: dir :ide data.ideName :pid (= data.pid (vim.fn.getpid))})))
  (eq lock.ide :Neovim)
  (eq lock.pid true)
  (eq (vim.startswith lock.dir (.. (vim.fn.getcwd) "/.testenv/")) true lock.dir))

(deftest T "mini.diff draws gutter signs"
  (eq child.o.number true)
  (eq (child.lua_func (fn [] (. (require :mini.diff) :config :view :style))) :sign)
  (eq (child.lua_func (fn [] (. (require :mini.diff) :config :view :signs)))
    {:add "▍" :change "▍" :delete "▔"}))

(deftest T "mini.diff places a gutter sign for each hunk type"
  (child.lua_func
    (fn []
      (local buf (vim.api.nvim_get_current_buf))
      (vim.api.nvim_buf_set_lines buf 0 -1 false [:one :TWO :three :five :six])
      (local diff (require :mini.diff))
      (tset (. vim.b buf) :minidiff_config {:source (diff.gen_source.none)})
      (diff.enable buf)
      (diff.set_ref_text buf [:one :two :three :four :five])
      (vim.wait 2000
        (fn [] (> (length (. (or (diff.get_buf_data buf) []) :hunks)) 0)))
      nil))
  (local signs
    (child.lua_func
      (fn []
        (local out [])
        (local ns (. (vim.api.nvim_get_namespaces) :MiniDiffViz))
        (each [_ m (ipairs (vim.api.nvim_buf_get_extmarks 0 ns 0 -1 {:details true}))]
          (table.insert out [(+ (. m 2) 1) (. m 4 :sign_text) (. m 4 :sign_hl_group)]))
        (table.sort out (fn [a b] (< (. a 1) (. b 1))))
        out)))
  (eq signs
    [[2 "▍ " :MiniDiffSignChange] [3 "▔ " :MiniDiffSignDelete]
     [5 "▍ " :MiniDiffSignAdd]]))

(deftest T "flash.nvim is set up with the colemak labels and grammar modes off"
  (eq (child.lua_func #(type (. (require :flash) :jump))) :function)
  (eq (child.lua_func #(. (require :flash.config) :labels)) :arstneiodhgm)
  (eq (child.lua_func #(. (require :flash.config) :label :uppercase)) false)
  (eq (child.lua_func #(. (require :flash.config) :modes :char :enabled)) false)
  (eq (child.lua_func #(. (require :flash.config) :modes :search :enabled)) false))

(deftest T "the indent scope guide is the dotted vertical, drawn without animation"
  (eq (child.lua_func (fn [] (. (require :mini.indentscope) :config :symbol))) "┊")
  (eq (child.lua_func #(type (. (require :mini.indentscope) :config :draw :animation))) :function)
  (eq (child.lua_func #((. (require :mini.indentscope) :config :draw :animation) 1 10)) 0))

(deftest T "mini.indentscope is visualization only: no scope mappings"
  (local shadowed
    (child.lua_func
      (fn []
        (local out [])
        (each [_ lhs (ipairs ["[i" "]i"])]
          (when (not= (vim.fn.maparg lhs "n") "")
            (table.insert out (.. "n " lhs))))
        (each [_ mode (ipairs ["x" "o"])]
          (each [_ lhs (ipairs [:ii :ai])]
            (when (not= (vim.fn.maparg lhs mode) "")
              (table.insert out (.. mode " " lhs)))))
        out)))
  (eq shadowed []))

(deftest T "mini.ai leaves the i/a grammar unshadowed"
  (local shadowed
    (child.lua_func
      (fn []
        (local out [])
        (each [_ mode (ipairs ["x" "o"])]
          (each [_ lhs (ipairs ["i" "a" :il :al])]
            (when (not= (vim.fn.maparg lhs mode) "")
              (table.insert out (.. mode " " lhs)))))
        (each [_ lhs (ipairs ["g[" "g]"])]
          (when (not= (vim.fn.maparg lhs "n") "")
            (table.insert out (.. "n " lhs))))
        out)))
  (eq shadowed []))

(deftest T "Neovim node objects in and an keep their defaults"
  (each [_ mode (ipairs ["x" "o"])]
    (eq
      (child.lua_func (fn [mode] (. (vim.fn.maparg :in mode false true) :desc)) mode)
      "Select child (inner) node")
    (eq
      (child.lua_func (fn [mode] (. (vim.fn.maparg :an mode false true) :desc)) mode)
      "Select parent (outer) node")))

(deftest T "the m textobject is the closest-surrounding-pair alternation"
  (eq (child.lua_func (fn [] (. (require :mini.ai) :config :custom_textobjects :m)))
    [["%b()" "%b[]" "%b{}" "%b\"\"" "%b''" "%b``"] "^.().*().$"]))

(deftest T "the built-in oldfiles menu uses the configured fuzzy provider"
  (eq
    (child.lua_func #((. (require :fzf-lua.providers.ui_select) :is_registered)))
    true)
  (set child.o.columns 120)
  (set child.o.lines 35)
  (child.lua_func
    (fn []
      (local dir (vim.fn.tempname))
      (vim.fn.mkdir dir "p")
      (set _G.browse_target (.. dir "/desired.txt"))
      (local other (.. dir "/other.txt"))
      (vim.fn.writefile ["first file"] other)
      (vim.fn.writefile ["second file"] _G.browse_target)
      (vim.cmd.cd dir)
      (set vim.v.oldfiles [:other.txt :desired.txt])
      (vim.cmd "browse oldfiles")
      nil))
  (local ready
    (child.lua_func
      (fn []
        (vim.wait 5000
          (fn []
            (local screen (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
            (and (= vim.bo.filetype :fzf) (not= (screen:find :desired.txt 1 true) nil)))
          20))))
  (eq ready true
    {:fail_reason
       (fn []
           (vim.inspect
             (child.lua_func
               (fn []
                 {:filetype vim.bo.filetype
                  :lines (vim.api.nvim_buf_get_lines 0 0 -1 false)
                  :messages (vim.fn.execute :messages)}))))})
  (child.type_keys :desired)
  (eq
    (child.lua_func
      (fn []
        (vim.wait 5000
          (fn []
            (local screen (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
            (and (not= (screen:find :desired 1 true) nil)
              (= (screen:find :other.txt 1 true) nil)))
          20)))
    true)
  (child.type_keys "<CR>")
  (local opened
    (child.lua_func
      (fn []
        (vim.wait 5000
          (fn []
            (= (vim.uv.fs_realpath (vim.api.nvim_buf_get_name 0))
              (vim.uv.fs_realpath _G.browse_target)))
          20))))
  (eq opened true
    {:fail_reason
       (fn []
           (vim.inspect
             (child.lua_func
               (fn [] {:name (vim.api.nvim_buf_get_name 0) :messages (vim.fn.execute :messages)}))))}))

(deftest T "fzf-lua pickers lead with the path tail (filename_first)"
  (local resolved
    (child.lua_func
      (fn []
        (local config (require :fzf-lua.config))
        (local files (config.normalize_opts [] :files))
        {:files files.formatter
         :files_fmt (and files._fmt (= (type files._fmt.to) :function))})))
  (eq resolved {:files :path.filename_first :files_fmt true}))

(deftest T "ctrl-d/ctrl-u scroll the picker preview by half a page"
  (local km
    (child.lua_func
      (fn []
        (local km (. ((. (require :fzf-lua.config) :normalize_opts) [] :files) :keymap))
        {:b_down (. km.builtin "<c-d>")
         :b_up (. km.builtin "<c-u>")
         :f_down (. km.fzf :ctrl-d)
         :f_up (. km.fzf :ctrl-u)})))
  (eq km
    {:b_down :preview-half-page-down
     :b_up :preview-half-page-up
     :f_down :preview-half-page-down
     :f_up :preview-half-page-up}))

(deftest T "the preview scroll binds keep the fzf-lua defaults"
  (local km
    (child.lua_func
      (fn []
        (local km (. ((. (require :fzf-lua.config) :normalize_opts) [] :files) :keymap))
        {:help (. km.builtin "<f1>")
         :page (. km.builtin "<s-down>")
         :abort (. km.fzf :ctrl-z)
         :first (. km.fzf :alt-g)
         :inherit_flag (and (= (. km.builtin 1) nil) (= (. km.fzf 1) nil))})))
  (eq km
    {:help :toggle-help
     :page :preview-page-down
     :abort :abort
     :first :first
     :inherit_flag true}))

(deftest T "the path tail is rendered ahead of its parent"
  (local rendered
    (child.lua_func
      (fn []
        (local config (require :fzf-lua.config))
        (local files (config.normalize_opts [] :files))
        (local out
          (files._fmt.to "/Users/me/DevPersonal/Saldo/competition" files
            {:path (require :fzf-lua.path) :utils (require :fzf-lua.utils)}))
        (out:gsub "\027%[[0-9;]*m" ""))))
  (eq rendered "competition\t/Users/me/DevPersonal/Saldo"))

(deftest T "the infobox uses the standard wide layout and a short delay"
  (eq (child.lua_func #(. (require :which-key.config) :options :preset)) :classic)
  (eq (child.lua_func #(. (require :which-key.config) :options :delay)) 250))

(deftest T "which-key shows the text operations after Space o"
  (child.lua_func
    (fn []
      (vim.defer_fn
        (fn []
          (local text [])
          (each [_ win (ipairs (vim.api.nvim_list_wins))]
            (local buf (vim.api.nvim_win_get_buf win))
            (when (= (. vim.bo buf :filetype) :wk)
              (vim.list_extend text (vim.api.nvim_buf_get_lines buf 0 -1 false))))
          (set _G.infobox_text (table.concat text "\n"))
          (vim.api.nvim_input "<Esc>")
          nil)
        600)
      nil))
  (child.type_keys "<Space>o")
  (eventually
    (fn [] (and (not (child.is_blocked)) (child.lua_func #(not= _G.infobox_text nil))))
    true 2000)
  (local text (child.lua_func (fn [] _G.infobox_text)))
  (contains text :Align)
  (contains text :Exchange)
  (contains text :Multiply)
  (contains text :Replace)
  (contains text :Sort)
  (contains text :Evaluate))

(deftest T "hunk navigation uses bracket keys"
  (eq (child.lua_func #(not= (vim.fn.maparg "]g" "n") "")) true)
  (eq (child.lua_func #(not= (vim.fn.maparg "[g" "n") "")) true))

(deftest T "the colorscheme is redshift-midnight (dark)"
  (eq child.g.colors_name :redshift-midnight)
  (eq child.o.background :dark))

(deftest T "local and plugin themes provide loadable colorschemes"
  (each [_ name
   (ipairs
     [:redshift :redshift-midnight :anysphere :modus-vivendi-deuteranopia
      :rose-pine :melange :oshen-night :oshen-day])]
    (eq (child.lua_func (fn [name] (pcall vim.cmd.colorscheme name)) name) true)))

(deftest T "surround is the tpope flavor"
  (eq (child.lua_func #(not= (vim.fn.maparg :ys "n") "")) true)
  (eq (child.lua_func #(not= (vim.fn.maparg :cs "n") "")) true)
  (eq (child.lua_func #(not= (vim.fn.maparg :ds "n") "")) true))

T
