;; Compare Anysphere's palette with highlights and terminal colors in a running editor.
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local eq test.expect.equality)

(fn restart []
  "Select Anysphere after normal startup."
  (child.restart ["-u" "init.lua"])
  (child.cmd "colorscheme anysphere"))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))

(fn hl [name]
  "Resolve links to the highlight displayed in the child."
  (child.api.nvim_get_hl 0 {: name :link false}))

(tset T "editor surfaces match the Emacs palette in a real boot"
  (fn []
    (eq child.o.termguicolors true)
    (eq (hl :Normal) {:fg 0xd6d6dd :bg 0x181818})
    (local style (hl :Comment))
    (eq [style.fg style.italic] [0x6d6d6d true])
    (eq (. (hl :Visual) :bg) 0x163761)
    (eq (. (hl :CurSearch) :bg) 0x163764)
    (eq (. (hl :Pmenu) :bg) 0x1d1d1d)
    (eq (. (hl :CursorLine) :bg) 0x181818)
    (eq (. (hl :StatusLine) :bg) 0x1d1d1d)
    (eq (. (hl :StatusLineNC) :bg) 0x1d1d1d)))

(tset T "real Lua captures distinguish declarations, calls, properties and literals"
  (fn []
    (child.api.nvim_buf_set_lines 0 0 -1 false
      ["local function greet(person)"
       "  return \"hi \" .. person.name .. 42"
       "end"
       "greet({ name = \"Ada\" })"
       "print(\"done\")"
       "-- a comment"])
    (set child.bo.filetype :lua)
    (child.lua_func
      (fn []
        (vim.treesitter.start)
        (: (vim.treesitter.get_parser) :parse)
        nil))
    (fn capture? [row col name]
      "Look for a Lua highlight capture at a zero-based position."
      (local captures (vim.treesitter.get_captures 0 [row col]))
      (accumulate [found false _ item (ipairs captures)]
        (or found (= item.capture name))))
    (local samples [[0 0 :keyword 0x83d6c5]
                    [0 15 :function 0xefb080]
                    [1 10 :string 0xe394dc]
                    [1 25 :variable.member 0xaa9bf5]
                    [1 33 :number 0xebc88d]
                    [3 0 :function.call 0xebc88d]
                    [4 0 :function.builtin 0x82d2ce]
                    [5 3 :comment 0x6d6d6d]])
    (each [_ [row col name color] (ipairs samples)]
      (eq (child.lua_func capture? row col name) true (.. name " capture missing"))
      (eq (. (hl (.. "@" name ".lua")) :fg) color name))))

(tset T "semantic function modifiers retain the declaration and call distinction"
  (fn []
    (each [_ kind (ipairs [:function :method])]
      (local prefix (.. "@lsp.typemod." kind "."))
      (local groups [(.. "@lsp.type." kind) (.. prefix :declaration)
                     (.. prefix :definition) (.. prefix :defaultLibrary)])
      (eq (icollect [_ name (ipairs groups)] (. (hl name) :fg))
          [0xebc88d 0xefb080 0xefb080 0x82d2ce]))))

(tset T "switching away and back restores integrations and terminal background"
  (fn []
    (child.cmd "colorscheme oshen-day")
    (child.cmd "colorscheme anysphere")
    (eq child.g.colors_name :anysphere)
    (eq child.o.background :dark)
    (eq (child.lua_func #((. (require :config.termbg) :background))) 0x181818)
    (eq child.g.terminal_color_0 "#181818")
    (eq (. (hl :FzfLuaFzfNormal) :bg) 0x1d1d1d)
    (eq (. (hl :Directory) :fg) 0x87c3ff)
    (eq (. (hl :StatuslineModeNormal) :bg) 0xefb080)
    (eq (. (hl :MiniDiffOverAdd) :bg) 0x25302e)
    (eq (. (hl :MiniDiffOverDelete) :bg) 0x331f1f)
    (eq (. (hl :DiagnosticVirtualTextError) :fg) 0xf14c4c)
    (eq (. (hl :DiagnosticUnderlineError) :sp) 0xf14c4c)))

(tset T "colorscheme loads on its own without plugin setup"
  (fn []
    (child.restart ["-u" "NONE"])
    (child.lua_func (fn [] (vim.opt.runtimepath:prepend (vim.fn.getcwd)) nil))
    (set child.o.background :light)
    (child.cmd "colorscheme anysphere")
    (eq child.g.colors_name :anysphere)
    (eq child.o.background :dark)
    (eq (. (child.api.nvim_get_hl 0 {:name :Normal}) :bg) 0x181818)))

(tset T "the original import shares a theme whose builders leave the editor untouched"
  (fn []
    (child.restart ["-u" "NONE"])
    (child.lua_func
      (fn []
        (vim.opt.runtimepath:prepend ".")
        (local original vim.g.colors_name)
        (local theme (require :config.themes.anysphere))
        (assert (= (require :config.anysphere) theme))
        (assert (and (= theme.name :anysphere) (= theme.background :dark)))
        (local palette (vim.tbl_extend :force theme.palette {:teal "#123456"}))
        (local groups (theme.highlights palette))
        (assert (and (= groups.Statement.fg palette.teal) (= groups.Question.fg palette.teal)))
        (set groups.Question.fg "#000000")
        (assert (= groups.MoreMsg.fg palette.teal))
        (assert (= (. (theme.highlights theme.palette) :Question :fg) "#83d6c5"))
        (assert (= (. (theme.terminal palette) 11) palette.teal))
        (assert (= vim.g.colors_name original))))))

(tset T "the terminal palette preserves all sixteen ANSI slots in order"
  (fn []
    (local slots (fcollect [i 0 15] (. child.g (.. "terminal_color_" i))))
    (eq slots ["#181818" "#f14c4c" "#a8cc7c" "#ebc88d" "#87c3ff" "#e394dc" "#82d2ce" "#d6d6dd"
               "#6d6d6d" "#f14c4c" "#83d6c5" "#efb080" "#228df2" "#aaa0fa" "#83d6c5" "#d6d6dd"])))

(tset T "direct apply from a light theme skips reloading the previous scheme"
  (fn []
    (child.lua_func
      (fn []
        (vim.cmd.colorscheme "modus-operandi")
        (local loads [])
        (vim.api.nvim_create_autocmd :ColorSchemePre
          {:callback (fn [ev] (table.insert loads ev.match))})
        ((. (require :config.anysphere) :apply))
        (assert (= (length loads) 0) (vim.inspect loads))
        (assert (and (= vim.o.background :dark) (= vim.g.colors_name :anysphere)))))))

T
