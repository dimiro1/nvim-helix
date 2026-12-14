;; Verify which symbols and call sites reach the annotation prompt.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local {: eq : contains} (dofile "tests/helpers/expect.lua"))
(local ctx-mod (require :config.annotate.context))
(local T (test.new_set))

(deftest T "the original context import and persisted cache use the current prompt version"
  (eq (= (require :config.annotate_context) ctx-mod) true)
  (local cache (require :config.annotate.cache))
  (local prefix (string.format "Prompt version %d.\n\n" cache.PROMPT_VERSION))
  (each [_ mode (ipairs [:file :deep :region])]
    (local prompt (ctx-mod.prompt mode {:symbol "f" :line 1 :end_line 2}))
    (eq (prompt:sub 1 (length prefix)) prefix)))

(fn fixture []
  "Create the source fixture used by context tests."
  {:root "/r"
   :file :service.py
   :symbols []
   :entries [{:symbol :place_order
     :line 12
     :incoming [[{:name :create :file :app.py :line 6}
       {:name :route
        :file :app.py
        :line 4
        :text ["@app.post(\"/orders\")" "def create(cart):"]}]]
     :outgoing [{:name :charge :file :service.py :line 4}]
     :references []}]})

(set T.render (test.new_set))

(deftest T.render "shows the caller chain, root snippet and callees"
  (local out (ctx-mod.render (fixture)))
  (contains out "## place_order (line 12)")
  (contains out "called by: create (app.py:6)")
  (contains out "route (app.py:4)")
  (contains out "  app.py:4 | @app.post(\"/orders\")")
  (contains out "  app.py:5 | def create(cart):")
  (contains out "calls: charge (service.py:4)"))

(deftest T.render "numbers snippets from text_line while labelling the root at its own line"
  (local c (fixture))
  (tset (. c.entries 1 :incoming 1) 2
    {:name :create
     :file :app.py
     :line 6
     :text_line 3
     :text ["from x import y" "" "@app.post(\"/orders\")" "def create(cart):"
      "    return place_order(cart)"]})
  (local out (ctx-mod.render c))
  (contains out "create (app.py:6)")
  (contains out "  app.py:3 | from x import y")
  (contains out "  app.py:5 | @app.post(\"/orders\")")
  (contains out "  app.py:6 | def create(cart):"))

(deftest T.render "omits empty sections"
  (local out (ctx-mod.render (fixture)))
  (eq (out:find "referenced at" 1 true) nil))

(deftest T.render "lists references with snippets"
  (local c (fixture))
  (tset (. c.entries 1) :references
    [{:name "x" :file :b.py :line 9 :text ["place_order(c)"]}])
  (local out (ctx-mod.render c))
  (contains out "referenced at: b.py:9")
  (contains out "  b.py:9 | place_order(c)"))

(deftest T.render "labels root references with the root name, apart from the entry references"
  (local c (fixture))
  (tset (. c.entries 1 :incoming 1 2) :references
    [{:name :route :file :server.py :line 9 :text ["router.add(route)"]}])
  (local out (ctx-mod.render c))
  (contains out "route referenced at: server.py:9")
  (contains out "  server.py:9 | router.add(route)")
  (eq (out:find "\nreferenced at:" 1 true) nil))

(deftest T.render "separates entries with a blank line"
  (local c (fixture))
  (tset c.entries 2
    {:symbol :other :line 30 :incoming [] :outgoing [] :references []})
  (local out (ctx-mod.render c))
  (contains out "\n\n## other (line 30)"))

(deftest T.render "handles an empty context"
  (eq (ctx-mod.render {:root "/r" :file :x.py :symbols [] :entries []})
    "(no LSP context available)"))

(deftest T "numbered"
  (eq (ctx-mod.numbered ["a" "b"]) "    1| a\n    2| b"))

(deftest T "input"
  (local c {:root "/r" :file :x.py :symbols [] :entries []})
  (eq (ctx-mod.input c ["a"])
    "# Context\n(no LSP context available)\n\n# Source: x.py\n    1| a"))

(deftest T "range input keeps the original line numbers and omits enclosing context"
  (eq
    (ctx-mod.input (fixture) [:before :selected :after] {:start_row 1 :end_row 1})
    "# Selected source: service.py\n    2| selected"))

(set T.prompt (test.new_set))

(deftest T.prompt "file mode states the output contract"
  (local p (ctx-mod.prompt :file))
  (each [_ s
   (ipairs
     ["\"line\"" "\"symbol\"" "\"summary\"" "\"detail\"" :likely "line 0"
      "JSON Lines"])]
    (eq (not= (p:find s 1 true) nil) true s))
  (eq (p:find "exactly one" 1 true) nil))

(deftest T.prompt "file mode asks for sparse notes with information beyond the source"
  (local p (ctx-mod.prompt :file))
  (contains p "one symbol note per 20–30 lines")
  (contains p "Skip a symbol when")
  (contains p "pure function, exposed for tests"))

(deftest T.prompt "deep mode targets one symbol"
  (local p (ctx-mod.prompt :deep {:symbol "f" :line 7 :end_line 20}))
  (contains p "exactly one")
  (contains p "\"line\": 7")
  (contains p "8 sentences")
  (contains p "`f`"))

(deftest T.prompt "region mode asks for one note based on the excerpt"
  (local p (ctx-mod.prompt :region {:line 7 :end_line 9}))
  (each [_ text
   (ipairs
     ["selected lines 7-9" "exactly one" "\"line\": 7" "\"symbol\": \"region\""])]
    (eq (not= (p:find text 1 true) nil) true text))
  (eq (p:find "route trace" 1 true) nil))

(set T.flatten (test.new_set))

(fn sym [name kind start sel finish children]
  "Build a document symbol with an optional list of children."
  {: name
   : kind
   :range {:start {:line start :character 0} :end {:line finish :character 0}}
   :selectionRange {:start {:line sel :character 4} :end {:line sel :character 8}}
   : children})

(deftest T.flatten "keeps callables and classes at any depth, values only at the top"
  (local result
    [(sym :VERSION 14 0 0 0) (sym :cache 13 1 1 1)
     (sym :Shop 5 3 3 20
       [(sym :LIMIT 14 4 4 4) (sym :__init__ 9 5 5 7 [(sym :local_var 13 6 6 6)])
        (sym :buy 6 8 9 12 [(sym :inner 12 10 10 11)])])
     (sym :Status 10 22 22 25) (sym :main 12 27 27 30)])
  (local names (vim.tbl_map (fn [s] s.name) (ctx-mod.flatten result)))
  (eq names [:VERSION :cache :Shop :__init__ :buy :inner :main]))

(deftest T.flatten "converts ranges to 0-based rows and keeps the name column"
  (eq (ctx-mod.flatten [(sym :buy 6 8 9 12)])
    [{:name :buy :kind 6 :start_row 8 :sel_row 9 :sel_col 4 :end_row 12}]))

(deftest T.flatten "tolerates a nil result"
  (eq (ctx-mod.flatten nil) []))

(set T.enclosing (test.new_set))
(local enclosing-symbols
  [{:name :Shop :kind 5 :start_row 0 :sel_row 0 :sel_col 6 :end_row 20}
   {:name :buy :kind 6 :start_row 2 :sel_row 2 :sel_col 6 :end_row 10}
   {:name :inner :kind 12 :start_row 4 :sel_row 4 :sel_col 8 :end_row 6}
   {:name :LIMIT :kind 14 :start_row 22 :sel_row 22 :sel_col 0 :end_row 22}])

(deftest T.enclosing "returns the innermost callable around the row"
  (eq (. (ctx-mod.enclosing enclosing-symbols 5) :name) :inner)
  (eq (. (ctx-mod.enclosing enclosing-symbols 4) :name) :inner)
  (eq (. (ctx-mod.enclosing enclosing-symbols 6) :name) :inner)
  (eq (. (ctx-mod.enclosing enclosing-symbols 8) :name) :buy)
  (eq (. (ctx-mod.enclosing enclosing-symbols 2) :name) :buy))

(deftest T.enclosing "ignores classes and values"
  (eq (ctx-mod.enclosing enclosing-symbols 15) nil)
  (eq (ctx-mod.enclosing enclosing-symbols 22) nil)
  (eq (ctx-mod.enclosing enclosing-symbols 40) nil))

(deftest T "limits"
  (eq ctx-mod.limits
    {:file {:depth_in 3
      :depth_out 1
      :callers 5
      :callees 10
      :symbols 40
      :budget_ms 1500}
     :deep {:depth_in 5 :depth_out 1 :callers 5 :callees 10 :symbols 1 :budget_ms 3000}}))

(local child (test.new_child_neovim))

(fn start-gather []
  "Set up an isolated project and record the language server requests in the child."
  (child.restart ["-u" "init.lua"])
  (child.lua_func
    (fn []
      (set _G.ac (require :config.annotate.context))
      (set _G.open_fixture
        (fn [name file]
          (local dir (vim.fn.tempname))
          (vim.fn.mkdir dir "p")
          (vim.fn.system
            [:cp "-R" (.. (vim.fn.getcwd) "/tests/fixtures/annotate/" name "/.") dir])
          (vim.fn.system [:git :init "-q" dir])
          (vim.cmd.edit (.. dir "/" file))
          nil))
      (set _G.gather_until
        (fn [mode row pred]
          (vim.wait 15000 (fn [] (> (length (vim.lsp.get_clients {:bufnr 0})) 0)) 50)
          (var found nil)
          (var running false)
          (var last 0)
          (vim.wait 30000
            (fn []
              (if found true
                (do
                  (when (and (not running) (>= (- (vim.uv.now) last) 250))
                    (set running true)
                    (set last (vim.uv.now))
                    (_G.ac.gather 0 mode row
                      (fn [ctx]
                        (set running false)
                        (when (pred ctx)
                          (set found ctx)))))
                  false)))
            50)
          found))
      (set _G.root_references
        (fn [ctx]
          (local e (. ctx.entries 1))
          (local path (and e (. e.incoming 1)))
          (local root (and path (. path (length path))))
          (or (and root root.references (length root.references)) 0)))
      (set _G.watch_documents
        (fn [basename]
          (local log [])
          (local client (. (vim.lsp.get_clients {:bufnr 0}) 1))
          (local notify client.notify)
          (set client.notify
            (fn [self method params]
              (local uri (vim.tbl_get (or params []) :textDocument :uri))
              (when (and uri (= (vim.fs.basename uri) basename) (method:find "^textDocument/did[OC]"))
                (table.insert log (method:sub (+ (length "textDocument/") 1))))
              (notify self method params)))
          log))
      (set _G.mock_hierarchy
        (fn [respond]
          (var requests 0)
          (local cancelled [])
          (rawset vim.lsp :get_clients
            (fn []
              [{:supports_method (fn [] true)
                :request (fn [_ method params cb]
                  (set requests (+ requests 1))
                  (local response (respond method params))
                  (when response
                    (vim.schedule
                      (fn []
                        (cb nil response)
                        nil)))
                  (values true requests))
                :cancel_request (fn [_ id] (table.insert cancelled id))}]))
          cancelled))
      (set _G.entry
        (fn [ctx symbol]
          (: (vim.iter ctx.entries) :find (fn [e] (= e.symbol symbol)))))))
  nil)

(set T.gather (test.new_set {:hooks {:pre_case start-gather :post_once child.stop}}))

(fn skip-without [binary]
  "Skip only cases that require a missing external binary."
  (when (not= (child.fn.executable binary) 1)
    (test.skip (.. binary " not on PATH"))
    nil))

(deftest T.gather "symbols: lists the buffer symbols from the server"
  (skip-without :pyright-langserver)
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local symbols
    (child.lua_func
      (fn []
        (vim.wait 15000 (fn [] (> (length (vim.lsp.get_clients {:bufnr 0})) 0)) 50)
        (var got nil)
        (_G.ac.symbols 0 (fn [s] (set got s)))
        (vim.wait 10000 (fn [] (not= got nil)) 50)
        got)))
  (eq symbols
    [{:name :charge :kind 12 :start_row 0 :sel_row 0 :sel_col 4 :end_row 1}
     {:name :place_order :kind 12 :start_row 4 :sel_row 4 :sel_col 4 :end_row 5}]))

(deftest T.gather "symbols: without a client calls back with none"
  (child.lua_func
    (fn []
      (vim.cmd.edit (.. (vim.fn.tempname) ".txt"))
      nil))
  (eq
    (child.lua_func
      (fn []
        (var got nil)
        (_G.ac.symbols 0 (fn [s] (set got s)))
        got))
    []))

(deftest T.gather "a rejected symbol request finishes both APIs without waiting for the timer"
  (child.lua_func
    (fn []
      (local client {:supports_method (fn [] true) :request (fn [] false)})
      (rawset vim.lsp :get_clients (fn [] [client]))
      (var listed 0)
      (var gathered 0)
      (_G.ac.symbols 0
        (fn [symbols]
          (assert (= (length symbols) 0))
          (set listed (+ listed 1))))
      (local cancel
        (_G.ac.gather 0 :file nil
          (fn [ctx]
            (assert (and (= (length ctx.entries) 0) (not ctx.incomplete)))
            (set gathered (+ gathered 1)))))
      (cancel)
      (assert (and (= listed 1) (= gathered 1)))
      nil)))

(deftest T.gather "a cancelled region skips LSP and suppresses its scheduled callback"
  (child.lua_func
    (fn []
      (rawset vim.lsp :get_clients
        (fn []
          (error "region requested LSP context")
          nil))
      (var finished false)
      (var delivered false)
      (local cancel (_G.ac.gather 0 :region nil (fn [] (set delivered true))))
      (cancel)
      (cancel)
      (vim.schedule (fn [] (set finished true)))
      (assert (vim.wait 1000 (fn [] finished) 5))
      (assert (not delivered))
      nil)))

(deftest T.gather "nested replies keep the original buffer and finish after both call directions"
  (child.lua_func
    (fn []
      (local buf (vim.api.nvim_get_current_buf))
      (local dir (vim.fn.tempname))
      (vim.fn.mkdir (.. dir "/project") "p")
      (assert (vim.uv.fs_symlink (.. dir "/project") (.. dir "/alias")))
      (local file (.. dir "/alias/new.txt"))
      (vim.api.nvim_buf_set_name buf file)
      (local pos {:line 0 :character 0})
      (local range {:start pos :end pos})
      (local item
        {:name "f"
         :kind 12
         : range
         :selectionRange range
         :uri (vim.uri.from_fname file)})
      (var deliver nil)
      (var result nil)
      (local client {:root_dir (vim.fs.dirname file) :supports_method (fn [] true)})
      (var requests 0)
      (set client.request
        (fn [_self method _ respond target]
          (assert (= target buf))
          (set requests (+ requests 1))
          (local id requests)
          (if (= method "textDocument/documentSymbol") (set deliver respond)
            (= method "textDocument/prepareCallHierarchy")
            (respond nil [item])
            (= method "callHierarchy/incomingCalls")
            (respond nil [])
            (= method "callHierarchy/outgoingCalls")
            (respond nil [{:to item}]))
          (values true id)))
      (local get-clients vim.lsp.get_clients)
      (rawset vim.lsp :get_clients (fn [] [client]))
      (local cancel
        (_G.ac.gather 0 :file nil
          (fn [ctx]
            (assert (and (not result) (= requests 4)))
            (set result ctx))))
      (vim.api.nvim_set_current_buf (vim.api.nvim_create_buf false true))
      ((assert deliver) nil [item])
      (rawset vim.lsp :get_clients get-clients)
      (assert
        (and result (= result.file :new.txt) (= (. result.entries 1 :symbol) "f")))
      (assert (= (. result.entries 1 :outgoing 1 :file) :new.txt))
      (cancel)
      nil)))

(deftest T.gather "pyright: caller chain ends at the decorated route"
  (skip-without :pyright-langserver)
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local ctx
    (child.lua_func
      (fn []
        (_G.gather_until :file nil
          (fn [ctx]
            (local e (_G.entry ctx :place_order))
            (and (not= e nil) (> (length e.incoming) 0) (> (length e.outgoing) 0)))))))
  (eq (type ctx) :table)
  (eq ctx.file :service.py)
  (local e (assert (: (vim.iter ctx.entries) :find (fn [x] (= x.symbol :place_order)))))
  (eq e.line 5)
  (eq (. e.incoming 1 1 :name) :create)
  (eq (. e.incoming 1 1 :file) :app.py)
  (eq (. e.incoming 1 1 :line) 7)
  (local root (. e.incoming 1 (length (. e.incoming 1))))
  (eq root.text_line 4)
  (eq (vim.tbl_contains root.text "@app.post(\"/orders\")") true)
  (eq (vim.tbl_contains root.text "def create(cart):") true)
  (local callees (vim.tbl_map (fn [r] r.name) e.outgoing))
  (eq (vim.tbl_contains callees :charge) true)
  (local names (vim.tbl_map (fn [s] s.name) ctx.symbols))
  (eq names [:charge :place_order])
  (eq ctx.root (child.lua_func #(vim.uv.fs_realpath (assert (vim.fs.root 0 ".git"))))))

(deftest T.gather "ts_ls: deep run reaches the router registration"
  (skip-without :typescript-language-server)
  (child.lua_func
    (fn []
      (_G.open_fixture :ts :service.ts)
      nil))
  (local ctx
    (child.lua_func
      #(_G.gather_until :deep 5 (fn [ctx] (> (_G.root_references ctx) 0)))))
  (eq (type ctx) :table)
  (eq (length ctx.entries) 1)
  (local e (. ctx.entries 1))
  (eq e.symbol :placeOrder)
  (local path (vim.tbl_map (fn [r] r.name) (. e.incoming 1)))
  (eq (vim.tbl_contains path :create) true)
  (local root (. e.incoming 1 (length (. e.incoming 1))))
  (eq root.file :handlers.ts)
  (eq (vim.tbl_contains root.text "export function create(c) {") true)
  (eq e.references [])
  (var registration nil)
  (each [_ ref (ipairs root.references)]
    (each [_ line (ipairs ref.text)]
      (when (line:find "router.post('/orders', create)" 1 true)
        (set registration ref))))
  (assert registration "Missing router registration")
  (eq registration.file :server.ts)
  (eq registration.text_line registration.line))

(deftest T.gather "ts_ls: a root file opened for references is closed after each run"
  (skip-without :typescript-language-server)
  (child.lua_func
    (fn []
      (_G.open_fixture :ts :service.ts)
      nil))
  (local got
    (child.lua_func
      (fn []
        (vim.wait 15000 (fn [] (> (length (vim.lsp.get_clients {:bufnr 0})) 0)) 50)
        (local log (_G.watch_documents :handlers.ts))
        (local ctx (_G.gather_until :deep 5 (fn [ctx] (> (_G.root_references ctx) 0))))
        {:found (not= ctx nil) : log})))
  (eq got.found true)
  (eq (>= (length got.log) 2) true)
  (each [i method (ipairs got.log)]
    (eq method (or (and (= (% i 2) 1) :didOpen) :didClose)))
  (eq (% (length got.log) 2) 0))

(deftest T.gather "ts_ls: a root file the user opens mid-run stays open"
  (skip-without :typescript-language-server)
  (child.lua_func
    (fn []
      (_G.open_fixture :ts :service.ts)
      nil))
  (local got
    (child.lua_func
      (fn []
        (_G.gather_until :deep 5 (fn [ctx] (> (_G.root_references ctx) 0)))
        (local log (_G.watch_documents :handlers.ts))
        (local client (. (vim.lsp.get_clients {:bufnr 0}) 1))
        (local notify client.notify)
        (set client.notify
          (fn [self method params]
            (local r (notify self method params))
            (when (and (= method "textDocument/didOpen") (= (length log) 1))
              (vim.schedule
                (fn []
                  (vim.cmd
                    (.. "split "
                      (vim.fn.fnameescape
                        (.. (vim.fs.dirname (vim.api.nvim_buf_get_name 0)) "/handlers.ts"))))
                  (vim.cmd "wincmd p")
                  nil)))
            r))
        (var ctx nil)
        (_G.ac.gather 0 :deep 5 (fn [c] (set ctx c)))
        (vim.wait 10000 (fn [] (not= ctx nil)) 20)
        (vim.wait 500)
        {:refs (or (and ctx (_G.root_references ctx)) -1) : log})))
  (eq (> got.refs 0) true)
  (eq got.log [:didOpen :didOpen]))

(deftest T.gather "ts_ls: overlapping runs share one open of the root file"
  (skip-without :typescript-language-server)
  (child.lua_func
    (fn []
      (_G.open_fixture :ts :service.ts)
      nil))
  (local got
    (child.lua_func
      (fn []
        (_G.gather_until :deep 5 (fn [ctx] (> (_G.root_references ctx) 0)))
        (set _G.ac.limits.deep.budget_ms 20000)
        (local log (_G.watch_documents :handlers.ts))
        (local client (. (vim.lsp.get_clients {:bufnr 0}) 1))
        (local request client.request)
        (local held [])
        (set client.request
          (fn [self method params callback bufnr]
            (var handler callback)
            (when (= method "textDocument/references")
              (local inner handler)
              (set handler
                (fn [err result ctx config]
                  (table.insert held
                    (fn []
                      (inner err result ctx config)
                      nil)))))
            (request self method params handler bufnr)))
        (local results [])
        (each [_ name (ipairs ["a" "b"])]
          (_G.ac.gather 0 :deep 5
            (fn [c]
              (table.insert log (.. "finish " name))
              (tset results name (_G.root_references c)))))
        (local both (vim.wait 10000 (fn [] (= (length held) 2)) 20))
        (each [_ release (ipairs held)]
          (release))
        {: both : log : results})))
  (eq got.both true)
  (eq (> got.results.a 0) true)
  (eq (> got.results.b 0) true)
  (eq got.log [:didOpen "finish a" :didClose "finish b"]))

(deftest T.gather "lua_ls: falls back to references without a call hierarchy"
  (skip-without :lua-language-server)
  (child.lua_func
    (fn []
      (_G.open_fixture :lua :mod.lua)
      nil))
  (local ctx
    (child.lua_func
      (fn []
        (_G.gather_until :file nil
          (fn [ctx]
            (local e (_G.entry ctx :helper))
            (and (not= e nil) (>= (length e.references) 2)))))))
  (eq (type ctx) :table)
  (local e (assert (: (vim.iter ctx.entries) :find (fn [x] (= x.symbol :helper)))))
  (eq (>= (length e.references) 2) true)
  (eq e.incoming [])
  (eq (. e.references 1 :file) :mod.lua)
  (eq (not= (string.find (. e.references 1 :text 1) "helper()" 1 true) nil) true))

(deftest T.gather "without an LSP client calls back at once with no entries"
  (child.lua_func
    (fn []
      (vim.cmd.edit (.. (vim.fn.tempname) ".txt"))
      nil))
  (local got
    (child.lua_func
      (fn []
        (var ctx nil)
        (local start (vim.uv.hrtime))
        (_G.ac.gather 0 :file nil (fn [c] (set ctx c)))
        (vim.wait 100 (fn [] (not= ctx nil)) 5)
        {: ctx :ms (/ (- (vim.uv.hrtime) start) 1000000)})))
  (eq got.ctx.entries [])
  (eq got.ctx.symbols [])
  (eq (< got.ms 100) true))

(deftest T.gather "only workspace callees count toward the cap"
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local got
    (child.lua_func
      (fn []
        (local root (vim.fs.root 0 ".git"))
        (local uri (. (vim.lsp.util.make_text_document_params 0) :uri))
        (local pos {:line 0 :character 4})
        (local range {:start pos :end pos})
        (local target {:name :charge : uri :selectionRange range})
        (local calls [])
        (for [i 1 10]
          (tset calls i
            {:to {:name (.. :external i)
              :uri (vim.uri.from_fname (.. root "-outside/lib.py"))
              :selectionRange range}}))
        (tset calls 11 {:to target})
        (local responses
          {"textDocument/documentSymbol" [{:name :charge :kind 12 : range :selectionRange range}]
           "textDocument/prepareCallHierarchy" [target]
           "callHierarchy/incomingCalls" []
           "callHierarchy/outgoingCalls" calls})
        (_G.mock_hierarchy (fn [method] (. responses method)))
        (local deprecated-uri-calls [])
        (local deprecate vim.deprecate)
        (set vim.deprecate
          (fn [name ...]
            (when (name:match "^vim%.uri_")
              (table.insert deprecated-uri-calls name))
            (deprecate name ...)))
        (var ctx nil)
        (_G.ac.gather (vim.api.nvim_get_current_buf) :file nil (fn [c] (set ctx c)))
        (vim.wait 100 (fn [] (not= ctx nil)) 5)
        (set vim.deprecate deprecate)
        (assert ctx)
        {:outgoing (. ctx.entries 1 :outgoing)
         :rendered (_G.ac.render ctx)
         :deprecated_uri_calls deprecated-uri-calls})))
  (eq got.outgoing [{:name :charge :file :service.py :line 1}])
  (eq (got.rendered:find :external 1 true) nil)
  (eq got.deprecated_uri_calls []))

(deftest T.gather "the budget marks only entries with outstanding requests as incomplete"
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local got
    (child.lua_func
      (fn []
        (local uri (. (vim.lsp.util.make_text_document_params 0) :uri))
        (local symbols [])
        (local items [])
        (each [i name (ipairs [:charge :place_order])]
          (local pos {:line (- i 1) :character 4})
          (local range {:start pos :end pos})
          (tset symbols i {: name :kind 12 : range :selectionRange range})
          (tset items i {: name : uri :selectionRange range}))
        (local cancelled
          (_G.mock_hierarchy
            (fn [method params]
              (if (= method "textDocument/documentSymbol") symbols
                (if (= method "textDocument/prepareCallHierarchy")
                  [(. items (+ params.position.line 1))]
                  (if
                    (and (= method "callHierarchy/incomingCalls") (= params.item.name :place_order))
                    nil
                    []))))))
        (set _G.ac.limits.file.budget_ms 25)
        (var ctx nil)
        (_G.ac.gather (vim.api.nvim_get_current_buf) :file nil (fn [c] (set ctx c)))
        (vim.wait 300 (fn [] (not= ctx nil)) 5)
        {:rendered (_G.ac.render ctx) :cancelled (length cancelled)})))
  (eq got.rendered
    "## charge (line 1)\n\n## place_order (line 2) (context incomplete)")
  (eq got.cancelled 1))

(deftest T.gather "cancellation cancels outstanding requests and suppresses the result"
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local got
    (child.lua_func
      (fn []
        (local cancelled (_G.mock_hierarchy (fn [] nil)))
        (var completed false)
        (local cancel
          (_G.ac.gather (vim.api.nvim_get_current_buf) :file nil
            (fn [] (set completed true))))
        (cancel)
        (cancel)
        [cancelled completed])))
  (eq got [[1] false]))

(deftest T.gather "the budget cuts gathering short and calls back exactly once"
  (skip-without :pyright-langserver)
  (child.lua_func
    (fn []
      (_G.open_fixture :py :service.py)
      nil))
  (local got
    (child.lua_func
      (fn []
        (vim.wait 15000 (fn [] (> (length (vim.lsp.get_clients {:bufnr 0})) 0)) 20)
        (set _G.ac.limits.file.budget_ms 1)
        (var calls 0)
        (var first-ms nil)
        (local start (vim.uv.hrtime))
        (_G.ac.gather 0 :file nil
          (fn []
            (set calls (+ calls 1))
            (set first-ms (or first-ms (/ (- (vim.uv.hrtime) start) 1000000)))))
        (vim.wait 200 (fn [] (> calls 0)) 5)
        (vim.wait 3000)
        {: calls :ms first-ms :attached (length (vim.lsp.get_clients {:bufnr 0}))})))
  (eq got.attached 1)
  (eq got.calls 1)
  (eq (< got.ms 200) true))

T
