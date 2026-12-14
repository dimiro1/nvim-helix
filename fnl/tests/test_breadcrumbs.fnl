;; Check how Tree-sitter scopes become a path in the statusline.
(local test (require :mini.test))
(local T (test.new_set))
(local eq test.expect.equality)
(local bc (require :config.breadcrumbs))
(local (live child) (dofile "tests/helpers/editor.lua"))
(local build (test.new_set))
(set T.build build)

(tset build "joins scopes with the separator"
  (fn []
    (eq (bc.build []) "")
    (eq (bc.build [:alpha]) "alpha")
    (eq (bc.build [:config :render]) "config › render")))

(local scope (test.new_set))
(set T.is_scope scope)

(tset scope "accepts declarations, rejects calls"
  (fn []
    (each [_ kind (ipairs [:function_declaration :method_declaration :type_spec :class_definition
                           :fn_form :lambda_form :macro_form])]
      (eq (bc.is_scope kind) true kind))
    (each [_ kind (ipairs [:list :function_call :call_expression :identifier])]
      (eq (bc.is_scope kind) false kind))))

(local standalone
  (test.new_set {:hooks {:pre_case #(child.restart ["-u" "NONE" "-n"]) :post_once child.stop}}))
(set T.standalone standalone)

(tset standalone "a missing or failing parser leaves the statusline usable and can recover"
  (fn []
    (child.lua_func
      (fn []
        (local trail (dofile "lua/config/breadcrumbs.lua"))
        (local ts vim.treesitter)
        (local original ts.get_parser)
        (vim.api.nvim_buf_set_lines 0 0 -1 false ["local function greet() end"])
        (set vim.bo.filetype :lua)
        (set ts.get_parser (fn [] nil))
        (assert (and (= (trail.trail) "") (= (length (trail.scope_names)) 0)))
        (set ts.get_parser (fn [] {:parse #(error "temporarily unavailable")}))
        (assert (and (= (trail.trail) "") (= (length (trail.scope_names)) 0)))
        (set ts.get_parser original)
        (assert (= (trail.trail) :greet))))))

(tset standalone "redraws reuse the same lookup until the cursor or text changes"
  (fn []
    (child.lua_func
      (fn []
        (local trail (dofile "lua/config/breadcrumbs.lua"))
        (local api vim.api)
        (local parser vim.treesitter.get_parser)
        (local line "local function one() end local function two() end")
        (api.nvim_buf_set_lines 0 0 -1 false [line])
        (set vim.bo.filetype :lua)
        (var count 0)
        (set vim.treesitter.get_parser (fn [...] (set count (+ count 1)) (parser ...)))
        (api.nvim_win_set_cursor 0 [1 (- (line:find "one" 1 true) 1)])
        (assert (= (trail.trail) :one))
        (tset (trail.scope_names) 1 "changed by caller")
        (local before count)
        (assert (and (> before 0) (= (trail.trail) :one) (= count before)))
        (local col (- (line:find "two" 1 true) 1))
        (api.nvim_win_set_cursor 0 [1 col])
        (assert (= (trail.trail) :two))
        (api.nvim_buf_set_text 0 0 col 0 (+ col 3) [:new])
        (api.nvim_win_set_cursor 0 [1 col])
        (assert (= (trail.trail) :new))
        (set vim.bo.filetype :no_such_parser)
        (assert (= (trail.trail) ""))))))

(tset standalone "buffers at the same cursor position have independent trails"
  (fn []
    (child.lua_func
      (fn []
        (local trail (dofile "lua/config/breadcrumbs.lua"))
        (each [_ name (ipairs [:left :right])]
          (local buf (vim.api.nvim_create_buf false true))
          (vim.api.nvim_set_current_buf buf)
          (vim.api.nvim_buf_set_lines buf 0 -1 false [(.. "local function " name "() end")])
          (set vim.bo.filetype :lua)
          (vim.api.nvim_win_set_cursor 0 [1 0])
          (assert (= (trail.trail) name)))))))

(tset T "in a live instance" live)

(fn scopes [line col]
  "Read the child's enclosing declarations at a buffer position."
  (child.api.nvim_win_set_cursor 0 [line col])
  (child.lua_func #((. (require :config.breadcrumbs) :scope_names))))

(fn rendered []
  "Evaluate the active statusline with space to show its trail."
  (. (child.api.nvim_eval_statusline child.o.statusline {:maxwidth 180}) :str))

(fn need-parser [lang]
  "Skip only this language if its optional parser is absent."
  (fn available? [name]
    "Try loading the parser on the child's runtime path."
    (local (ok loaded) (pcall vim.treesitter.language.add name))
    (and ok (= loaded true)))
  (when (not (child.lua_func available? lang)) (test.skip (.. lang " parser not installed"))))

(tset live "Fennel declarations nest without adding anonymous functions or calls"
  (fn []
    (local lines ["(async-fn fetch [id]"
                  "  (fn parse% [x]"
                  "    (print x))"
                  "  (parse% id))"
                  "(defcommand Review \"Review\" [] (run))"
                  "(fn setup [] (command! :Refresh \"Refresh\" (fn [] (run))))"
                  "(lambda greet [x] (print x))"
                  "(macro echo [x] x)"
                  "(fn [x] (run x))"])
    (child.api.nvim_buf_set_lines 0 0 -1 false lines)
    (set child.bo.filetype :fennel)
    (fn at [line word]
      "Place the cursor on the specified word in the Fennel fixture."
      (scopes line (- (string.find (. lines line) word 1 true) 1)))
    (eq (at 3 :print) [:fetch "parse%"])
    (eq (child.lua_func #((. (require :config.breadcrumbs) :trail))) "fetch › parse%%")
    (assert (string.find (rendered) "› fetch › parse%" 1 true))
    (child.lua_func (fn [] (tset (require :config.breadcrumbs) :separator " / ")))
    (eq (child.lua_func #((. (require :config.breadcrumbs) :trail))) "fetch / parse%%")
    (eq (at 4 "parse%") [:fetch])
    (eq (at 5 :run) [:Review])
    (eq (at 6 :run) [:setup :Refresh])
    (eq (at 7 :print) [:greet])
    (eq (at 8 :echo) [:echo])
    (eq (at 9 :run) [])))

(tset live "names the enclosing go function"
  (fn []
    (need-parser :go)
    (child.api.nvim_buf_set_lines 0 0 -1 false
      ["package main" "" "func alpha(count int) {" "\tprintln(count)" "}"])
    (set child.bo.filetype :go)
    (eq (scopes 4 2) [:alpha])
    (assert (string.find (rendered) "› alpha" 1 true))))

(tset live "excludes lua calls from the trail"
  (fn []
    (need-parser :lua)
    (child.cmd "enew")
    (child.api.nvim_buf_set_lines 0 0 -1 false ["local function greet(name)" "  print(name)" "end"])
    (set child.bo.filetype :lua)
    (eq (scopes 2 4) [:greet])))

(tset live "no winbar is set — the trail lives in the statusline"
  (fn []
    (child.cmd "enew")
    (set child.bo.filetype :go)
    (eq child.wo.winbar "")))

T
