;; Exercise syntax-aware selection and movement alongside native text objects.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local test (require :mini.test))
(local eq test.expect.equality)

(fn source [lang lines]
  "Load a sample in the child, skipping only cases that need an unavailable parser."
  (fn available? [language]
    "A missing parser can return nil without raising an error."
    (local (ok added) (pcall vim.treesitter.language.add language))
    (and ok (= added true)))
  (when (not (child.lua_func available? lang))
    (test.skip (.. lang " parser not installed")))
  (child.api.nvim_buf_set_lines 0 0 -1 false lines)
  (set child.bo.filetype lang)
  (child.api.nvim_win_set_cursor 0 [1 0]))

(fn go-sample []
  "Set up two Go functions for movement and selection."
  (source :go ["package main"
               ""
               "func alpha(count int) {"
               "\tx := count"
               "\t_ = x"
               "}"
               ""
               "func beta() {"
               "}"]))

(fn yank-at [row col keys]
  "Select at the given cursor position and read the unnamed register."
  (child.api.nvim_win_set_cursor 0 [row col])
  (child.type_keys keys "y")
  (child.fn.getreg "\""))

(local syntax (test.new_set))
(set T.tree-sitter syntax)

(tset syntax "]f jumps between function starts"
  (fn []
    (go-sample)
    (child.type_keys "]f")
    (eq (. (child.api.nvim_win_get_cursor 0) 1) 3)
    (child.type_keys "]f")
    (eq (. (child.api.nvim_win_get_cursor 0) 1) 8)
    (child.type_keys "[f")
    (eq (. (child.api.nvim_win_get_cursor 0) 1) 3)))

(tset syntax "vif selects a function body"
  (fn []
    (go-sample)
    (local text (yank-at 4 2 "vif"))
    (eq (not= nil (text:find "x := count" 1 true)) true)
    (eq (text:find "func" 1 true) nil)))

(tset syntax "vaf selects the whole function"
  (fn []
    (go-sample)
    (local text (yank-at 4 2 "vaf"))
    (eq (not= nil (text:find "func alpha(count int)" 1 true)) true)))

(tset syntax "via selects an argument"
  (fn []
    (go-sample)
    (eq (yank-at 3 12 "via") "count int")))

(tset syntax "vif works in lua buffers too"
  (fn []
    (source :lua ["local function greet(name)" "  return name" "end"])
    (local text (yank-at 2 4 "vif"))
    (eq (not= nil (text:find "return name" 1 true)) true)
    (eq (text:find "function" 1 true) nil)))

(local pair (test.new_set))
(set T.pairs pair)

(fn selection [line col keys]
  "Yank a pattern-based text object in a plain buffer without a parser."
  (child.api.nvim_set_current_line line)
  (yank-at 1 col keys))

(local quoted "local s = \"hello world\"")

(tset pair "viq selects inside double quotes"
  #(eq (selection quoted 14 "viq") "hello world"))

(tset pair "vaq includes the quote characters"
  #(eq (selection quoted 14 "vaq") "\"hello world\""))

(tset pair "viq picks the nearest quotes of any kind"
  #(eq (selection "print(\"say 'hi' there\")" 12 "viq") "hi"))

(tset pair "viq matches backticks too"
  #(eq (selection "msg := `raw text`" 8 "viq") "raw text"))

(tset pair "viq seeks forward when the cursor is before the quotes"
  #(eq (selection "local s = \"hello\"" 0 "viq") "hello"))

(fn edit [line col keys]
  "Apply an operator to a text object and read the resulting line."
  (child.api.nvim_set_current_line line)
  (child.api.nvim_win_set_cursor 0 [1 col])
  (child.type_keys keys)
  (child.api.nvim_get_current_line))

(tset pair "diq works from operator-pending mode"
  #(eq (edit quoted 14 "diq") "local s = \"\""))

(tset pair "ciq deletes the quote body and enters insert"
  (fn []
    (eq (edit quoted 14 "ciq") "local s = \"\"")
    (eq (child.fn.mode) "i")))

(tset pair "vim selects inside the closest surrounding pair"
  #(eq (selection "foo(bar[baz])" 9 "vim") "baz"))

(tset pair "vam includes the pair characters"
  #(eq (selection "foo(bar[baz])" 9 "vam") "[baz]"))

(tset pair "m treats quotes as surrounding pairs"
  #(eq (selection "foo(\"baz\")" 6 "vim") "baz"))

(tset pair "dam works from operator-pending mode"
  #(eq (edit "foo(bar[baz])" 9 "dam") "foo(bar)"))

T
