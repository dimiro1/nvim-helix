;; Verify server settings, attachment and buffer-local language features.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq test.expect.equality)

(deftest T "the six servers are configured as system binaries"
  (local cmds
    (child.lua_func
      (fn []
        {:gopls (. vim.lsp.config.gopls.cmd 1)
         :ts_ls (. vim.lsp.config.ts_ls.cmd 1)
         :pyright (. vim.lsp.config.pyright.cmd 1)
         :jdtls (. vim.lsp.config.jdtls.cmd 1)
         :lua_ls (. vim.lsp.config.lua_ls.cmd 1)
         :fennel_ls (. vim.lsp.config.fennel_ls.cmd 1)})))
  (eq cmds
    {:gopls :gopls
     :ts_ls :typescript-language-server
     :pyright :pyright-langserver
     :jdtls :jdtls
     :lua_ls :lua-language-server
     :fennel_ls :fennel-ls}))

(deftest T "servers are enabled"
  (each [_ name (ipairs [:gopls :ts_ls :pyright :jdtls :lua_ls :fennel_ls])]
    (eq (child.lua_func (fn [name] (vim.lsp.is_enabled name)) name) true)))

(deftest T "setup registers each complete server once in a stable order before enabling them"
  (local observed
    (child.lua_func
      (fn []
        (local lsp (require :config.lsp))
        (local config vim.lsp.config)
        (local enable vim.lsp.enable)
        (local calls [])
        (set vim.lsp.config
          (fn [name server]
            (assert (= server (. lsp.servers name)))
            (when (= name :pyright)
              (assert (= server.on_init lsp.use_project_venv)))
            (table.insert calls name)
            nil))
        (set vim.lsp.enable
          (fn [names]
            (table.insert calls names)
            nil))
        (lsp.setup)
        (set vim.lsp.config config)
        (set vim.lsp.enable enable)
        calls)))
  (local names [:fennel_ls :gopls :jdtls :lua_ls :pyright :ts_ls])
  (eq observed (vim.list_extend (vim.deepcopy names) [names])))

(deftest T "the core registers each language module and keeps the original helper entry points"
  (child.lua_func
    (fn []
      (local lsp (require :config.lsp))
      (local modules
        {:gopls :go
         :pyright :python
         :ts_ls :typescript
         :jdtls :java
         :lua_ls :lua
         :fennel_ls :fennel})
      (each [name language (pairs modules)]
        (local server (. (require (.. "config.languages." language)) :server))
        (assert (= server (. lsp.servers name)))
        (assert (vim.deep_equal server.cmd (. vim.lsp.config name :cmd)))
        (assert (vim.deep_equal server.filetypes (. vim.lsp.config name :filetypes)))
        (assert
          (vim.deep_equal server.root_markers (. vim.lsp.config name :root_markers))))
      (local python (require :config.languages.python))
      (assert
        (and (= lsp.venv_python python.venv_python)
          (= lsp.use_project_venv python.use_project_venv)))
      (assert
        (= lsp.open_jdt_class (. (require :config.languages.java) :open_jdt_class)))
      (assert (= lsp.go_format (. (require :config.languages.go) :format)))
      nil))
  (eq (child.lua_func (fn [] vim.lsp.config.ts_ls.filetypes))
    [:javascript :javascriptreact :typescript :typescriptreact]))

(deftest T "lua_ls knows the neovim runtime"
  (local lua-settings (child.lua_func (fn [] vim.lsp.config.lua_ls.settings.Lua)))
  (eq lua-settings.runtime.version :LuaJIT)
  (eq lua-settings.workspace.checkThirdParty false)
  (eq lua-settings.diagnostics.globals [:MiniTest])
  (local has-vimruntime
    (child.lua_func
      (fn []
        (vim.tbl_contains vim.lsp.config.lua_ls.settings.Lua.workspace.library
          vim.env.VIMRUNTIME))))
  (eq has-vimruntime true))

(deftest T "every server roots on project markers plus .git"
  (local servers
    (child.lua_func
      (fn []
        (vim.tbl_map
          (fn [server] {:filetypes server.filetypes :root_markers server.root_markers})
          (. (require :config.lsp) :servers)))))
  (each [name cfg (pairs servers)]
    (eq (. cfg.root_markers (length cfg.root_markers)) ".git")
    (eq (> (length cfg.filetypes) 0) true name))
  (eq (vim.tbl_contains servers.gopls.filetypes :go) true)
  (eq (vim.tbl_contains servers.ts_ls.filetypes :typescriptreact) true)
  (eq (vim.tbl_contains servers.pyright.filetypes :python) true)
  (eq (vim.tbl_contains servers.jdtls.filetypes :java) true)
  (eq (vim.tbl_contains servers.lua_ls.filetypes :lua) true)
  (eq servers.fennel_ls.filetypes [:fennel])
  (eq servers.fennel_ls.root_markers [:flsproject.fnl ".git"]))

(deftest T "venv_python finds an executable .venv interpreter under the root"
  (local result
    (child.lua_func
      (fn []
        (local lsp (require :config.lsp))
        (local with-venv (vim.fn.tempname))
        (vim.fn.mkdir (.. with-venv "/.venv/bin") "p")
        (local python (.. with-venv "/.venv/bin/python"))
        (vim.fn.writefile ["#!/bin/sh"] python)
        (vim.fn.setfperm python :rwxr-xr-x)
        (local not-executable (vim.fn.tempname))
        (vim.fn.mkdir (.. not-executable "/.venv/bin") "p")
        (vim.fn.writefile [""] (.. not-executable "/.venv/bin/python"))
        (local without-venv (vim.fn.tempname))
        (vim.fn.mkdir without-venv "p")
        {:found (= (lsp.venv_python with-venv) python)
         :not_executable (= (lsp.venv_python not-executable) nil)
         :missing (= (lsp.venv_python without-venv) nil)
         :no_root (= (lsp.venv_python nil) nil)})))
  (eq result {:found true :not_executable true :missing true :no_root true}))

(deftest T "use_project_venv pushes the venv interpreter to the live client"
  (local result
    (child.lua_func
      (fn []
        (local root (vim.fn.tempname))
        (vim.fn.mkdir (.. root "/.venv/bin") "p")
        (local python (.. root "/.venv/bin/python"))
        (vim.fn.writefile ["#!/bin/sh"] python)
        (vim.fn.setfperm python :rwxr-xr-x)
        (local sent [])
        (local client
          {:root_dir root
           :settings {:python {:analysis {:typeCheckingMode :basic}}}
           :notify (fn [_ method params]
             (table.insert sent [method params])
             nil)})
        ((. (require :config.lsp) :use_project_venv) client)
        {:settings client.settings : sent :expected python})))
  (local expected-settings
    {:python {:analysis {:typeCheckingMode :basic} :pythonPath result.expected}})
  (eq result.settings expected-settings)
  (eq result.sent
    [["workspace/didChangeConfiguration" {:settings expected-settings}]]))

(deftest T "use_project_venv leaves a client without a venv untouched"
  (local result
    (child.lua_func
      (fn []
        (local root (vim.fn.tempname))
        (vim.fn.mkdir root "p")
        (var sent 0)
        (local client {:root_dir root :settings [] :notify (fn [] (set sent (+ sent 1)))})
        ((. (require :config.lsp) :use_project_venv) client)
        {:settings client.settings : sent})))
  (eq result {:settings [] :sent 0}))

(deftest T "pyright points at the project venv on init"
  (eq
    (child.lua_func
      (fn []
        (= vim.lsp.config.pyright.on_init (. (require :config.lsp) :use_project_venv))))
    true))

(deftest T "jdtls roots on the gradle and maven build files"
  (local markers
    (child.lua_func #(. (require :config.lsp) :servers :jdtls :root_markers)))
  (each [_ marker (ipairs [:build.gradle :settings.gradle :pom.xml])]
    (eq (vim.tbl_contains markers marker) true marker)))

(deftest T "jdtls advertises class-file contents support for library gotos"
  (eq
    (child.lua_func
      (fn []
        vim.lsp.config.jdtls.init_options.extendedClientCapabilities.classFileContentsSupport))
    true))

(deftest T "jdt:// class files route through the jdtls reader"
  (child.lua_func
    (fn []
      ((. (require :config.lsp) :setup))
      nil))
  (local patterns
    (child.lua_func
      (fn []
        (vim.tbl_map (fn [a] a.pattern)
          (vim.api.nvim_get_autocmds {:group :config.lsp.java :event :BufReadCmd})))))
  (eq patterns ["jdt://*"]))

(deftest T "the jdt:// reader is a no-op when jdtls is not running"
  (local result
    (child.lua_func
      (fn []
        (local buf (vim.api.nvim_create_buf false true))
        (local uri "jdt://contents/java.base/java.lang/String.class")
        (vim.api.nvim_buf_set_name buf uri)
        (local ok (pcall (. (require :config.lsp) :open_jdt_class) buf uri))
        (and ok (table.concat (vim.api.nvim_buf_get_lines buf 0 -1 false) "")))))
  (eq result ""))

(deftest T "the Java reader requests class contents and reattaches to the read-only buffer"
  (child.lua_func
    (fn []
      (local buf (vim.api.nvim_create_buf false true))
      (local uri "jdt://contents/java.base/java.lang/String.class")
      (local client {:id 42})
      (set client.request_sync
        (fn [_self method params timeout target]
          (assert (and (= method "java/classFileContents") (= params.uri uri)))
          (assert (and (= timeout 5000) (= target buf)))
          {:result "class String {\n}"}))
      (rawset vim.lsp :get_clients (fn [opts] (if (= opts.name :jdtls) [client] [])))
      (var attached false)
      (set vim.lsp.buf_attach_client
        (fn [target id] (set attached (and (= target buf) (= id client.id)))))
      (local reader
        (. (vim.api.nvim_get_autocmds {:group :config.lsp.java :event :BufReadCmd}) 1))
      (reader.callback {: buf :match uri})
      (assert (and attached (= (. vim.bo buf :filetype) :java)))
      (assert (and (not (. vim.bo buf :modifiable)) (not (. vim.bo buf :modified))))
      (assert
        (vim.deep_equal (vim.api.nvim_buf_get_lines buf 0 -1 false)
          ["class String {" "}"]))
      nil)))

(deftest T "dismiss_float closes the doc preview and reports whether one was open"
  (local result
    (child.lua_func
      (fn []
        (local lsp (require :config.lsp))
        (local buf (vim.api.nvim_get_current_buf))
        (local none (lsp.dismiss_float buf))
        (local fbuf (vim.api.nvim_create_buf false true))
        (local win
          (vim.api.nvim_open_win fbuf false
            {:relative :editor :width 10 :height 1 :row 1 :col 1}))
        (tset (. vim.b buf) :lsp_floating_preview win)
        (local closed (lsp.dismiss_float buf))
        [none closed (vim.api.nvim_win_is_valid win)])))
  (eq result [false true false]))

(deftest T "space-k hover wires a single Esc to dismiss the float"
  (eq (child.lua_func #(vim.fn.maparg "<Esc>" "n")) "")
  (child.lua_func
    (fn []
      ((. (require :config.lsp) :hover))
      nil))
  (eq (child.lua_func #(. (vim.fn.maparg "<Esc>" "n" false true) :buffer)) 1)
  (eq (child.lua_func #(. (vim.fn.maparg "<Esc>" "n" false true) :desc))
    "Dismiss hover docs")
  (child.lua_func
    (fn []
      ((fn []
        (local fbuf (vim.api.nvim_create_buf false true))
        (set _G._win
          (vim.api.nvim_open_win fbuf false
            {:relative :editor :width 10 :height 1 :row 1 :col 1}))
        (tset (. vim.b (vim.api.nvim_get_current_buf)) :lsp_floating_preview _G._win)))
      nil))
  (child.type_keys "<Esc>")
  (eq (child.lua_func #(vim.api.nvim_win_is_valid _G._win)) false)
  (eq (child.lua_func #(vim.fn.maparg "<Esc>" "n")) ""))

(deftest T "the hover dismiss mapping tears down with the float on cursor move"
  (child.lua_func
    (fn []
      ((. (require :config.lsp) :hover))
      nil))
  (eq (child.lua_func #(. (vim.fn.maparg "<Esc>" "n" false true) :buffer)) 1)
  (child.lua_func
    (fn []
      (vim.api.nvim_buf_set_lines 0 0 -1 false [:one :two])
      (vim.cmd "doautocmd CursorMoved")
      nil))
  (eq (child.lua_func #(vim.fn.maparg "<Esc>" "n")) ""))

(deftest T "a dismissed hover leaves later buffer-local Esc mappings alone"
  (child.lua_func
    (fn []
      (local lsp (require :config.lsp))
      (set vim.lsp.buf.hover (fn [] nil))
      (lsp.hover)
      (lsp.hover)
      ((. (vim.fn.maparg "<Esc>" "n" false true) :callback))
      (vim.keymap.set "n" "<Esc>" "<Nop>" {:buffer 0 :desc "New action"})
      (vim.cmd "doautocmd CursorMoved")
      nil))
  (eq (child.lua_func #(. (vim.fn.maparg "<Esc>" "n" false true) :desc))
    "New action"))

(deftest T "a replacement mapping survives movement while a hover is pending"
  (child.lua_func
    (fn []
      (set vim.lsp.buf.hover (fn [] nil))
      ((. (require :config.lsp) :hover))
      (vim.keymap.set "n" "<Esc>" "<Nop>" {:buffer 0 :desc :Replacement})
      (vim.cmd "doautocmd CursorMoved")
      nil))
  (eq (child.lua_func #(. (vim.fn.maparg "<Esc>" "n" false true) :desc))
    :Replacement))

(deftest T "a focused doc float closes on Esc as well as q"
  (local result
    (child.lua_func
      (fn []
        (local src (vim.api.nvim_get_current_buf))
        (local fbuf (vim.api.nvim_create_buf false true))
        (local win
          (vim.api.nvim_open_win fbuf false
            {:relative :editor :width 10 :height 1 :row 1 :col 1}))
        (tset (. vim.w win) :lsp_floating_bufnr src)
        (set vim.lsp.buf.hover
          (fn []
            (vim.api.nvim_set_current_win win)
            nil))
        ((. (require :config.lsp) :hover))
        (local map (vim.fn.maparg "<Esc>" "n" false true))
        (assert (= map.desc "Close docs"))
        map.buffer)))
  (eq result 1)
  (child.type_keys "<Esc>")
  (eq (child.lua_func #(length (vim.api.nvim_list_wins))) 1))

(deftest T "completion hooks into LspAttach"
  (local count
    (child.lua_func
      #(length (vim.api.nvim_get_autocmds {:group :config.lsp :event :LspAttach}))))
  (eq count 1))

(deftest T "reattaching replaces only the current buffer highlight group"
  (child.lua_func
    (fn []
      (local api vim.api)
      (local attach
        (assert (. (api.nvim_get_autocmds {:group :config.lsp :event :LspAttach}) 1 :callback)))
      (local first (api.nvim_get_current_buf))
      (local second (api.nvim_create_buf false true))
      (set vim.lsp.get_client_by_id
        (fn []
          {:supports_method (fn [_ method] (= method "textDocument/documentHighlight"))}))
      (each [_ buf (ipairs [first second first])]
        (attach {: buf :data {:client_id 1}}))
      (each [_ buf (ipairs [first second])]
        (local group (.. "config.lsp.highlight." buf))
        (local hooks (api.nvim_get_autocmds {: group}))
        (assert (= (length hooks) 5))
        (each [_ hook (ipairs hooks)]
          (assert (= hook.buf buf))))
      (assert (= (length (api.nvim_get_autocmds {:group :config.lsp})) 2))
      (assert (= (length (api.nvim_get_autocmds {:group :config.lsp.java})) 1))
      nil)))

(deftest T "document highlights toggle per buffer and stay off when another client attaches"
  (child.lua_func
    (fn []
      (local api vim.api)
      (local attach
        (assert (. (api.nvim_get_autocmds {:group :config.lsp :event :LspAttach}) 1 :callback)))
      (local first (api.nvim_get_current_buf))
      (local second (api.nvim_create_buf false true))
      (local refs (require :config.document_highlight))
      (local cleared [])
      (var requested 0)
      (set vim.lsp.util.buf_clear_references
        (fn [buf]
          (table.insert cleared buf)
          nil))
      (set vim.lsp.buf.document_highlight (fn [] (set requested (+ requested 1))))
      (set vim.lsp.get_client_by_id
        (fn [id]
          {:supports_method (fn [_ method] (and (not= id 3) (= method "textDocument/documentHighlight")))}))
      (attach {:buf first :data {:client_id 3}})
      (assert (= (vim.fn.exists ":DocumentHighlightToggle") 0))
      (attach {:buf first :data {:client_id 1}})
      (attach {:buf second :data {:client_id 1}})
      (assert (and (refs.enabled first) (refs.enabled second)))
      (assert (= (vim.fn.exists ":DocumentHighlightToggle") 2))
      (assert (not (. (api.nvim_get_commands []) :DocumentHighlightToggle)))
      (vim.cmd.DocumentHighlightToggle)
      (attach {:buf first :data {:client_id 2}})
      (assert (and (not (refs.enabled first)) (refs.enabled second)))
      (assert (vim.deep_equal cleared [first]))
      (assert (= (vim.fn.exists (.. "#config.lsp.highlight." first)) 0))
      (assert
        (=
          (length (api.nvim_get_autocmds {:group (.. "config.lsp.highlight." second)}))
          5))
      (vim.cmd.DocumentHighlightToggle)
      (api.nvim_exec_autocmds :CursorHold
        {:group (.. "config.lsp.highlight." first) :buf first})
      (assert (= requested 1))
      (api.nvim_buf_delete second {:force true})
      (assert (= (vim.fn.exists (.. "#config.lsp.highlight." second)) 0))
      (assert (refs.enabled first))
      nil)))

(deftest T "document highlights follow the last provider and remember a manual opt-out"
  (child.lua_func
    (fn []
      (local api vim.api)
      (local buf (api.nvim_get_current_buf))
      (local refs (require :config.document_highlight))
      (var clients [{:id 1} {:id 2}])
      (local get-clients vim.lsp.get_clients)
      (rawset vim.lsp :get_clients
        (fn [opts]
          (assert (and (= opts.bufnr buf) (= opts.method "textDocument/documentHighlight")))
          clients))
      (fn detach [id]
        "Simulate detaching a language server from the buffer."
        (api.nvim_exec_autocmds :LspDetach
          {:group (.. "config.lsp.providers." buf) : buf :data {:client_id id}})
        nil)
      (refs.attach buf)
      (detach 1)
      (assert (refs.enabled buf))
      (set clients [{:id 2}])
      (detach 2)
      (assert
        (and (not (refs.enabled buf)) (= (vim.fn.exists ":DocumentHighlightToggle") 0)))
      (refs.attach buf)
      (assert (refs.enabled buf))
      (vim.cmd.DocumentHighlightToggle)
      (detach 2)
      (refs.attach buf)
      (assert
        (and (not (refs.enabled buf)) (= (vim.fn.exists ":DocumentHighlightToggle") 2)))
      (rawset vim.lsp :get_clients get-clients)
      nil)))

(deftest T "go buffers format on save, others do not"
  (child.lua_func
    (fn []
      (local api vim.api)
      (assert
        (= (length (api.nvim_get_autocmds {:group :config.lsp :event :BufWritePre})) 0))
      (set vim.bo.filetype :go)
      (local buf (api.nvim_get_current_buf))
      (local group (.. "config.go.format." buf))
      (local hooks (api.nvim_get_autocmds {: group :event :BufWritePre}))
      (assert (and (= (length hooks) 1) (= (. hooks 1 :buf) buf)))
      (set vim.bo.filetype :text)
      (assert (= (vim.fn.exists (.. "#" group)) 0))
      nil)))

(deftest T "lua_ls actually attaches to a lua buffer"
  (when (not= (child.fn.executable :lua-language-server) 1)
    (test.skip "lua-language-server not on PATH"))
  (child.lua_func
    (fn []
      (vim.cmd.edit :init.lua)
      nil))
  (local attached
    (child.lua_func
      (fn []
        (vim.wait 15000
          (fn [] (> (length (vim.lsp.get_clients {:bufnr 0 :name :lua_ls})) 0))
          100))))
  (eq attached true))

(deftest T "fennel-ls attaches to the keymap source and offers completion"
  (when (not= (child.fn.executable :fennel-ls) 1)
    (test.skip "fennel-ls not on PATH"))
  (child.cmd "edit fnl/config/keymap_specs.fnl")
  (local attached
    (child.lua_func
      (fn []
        (vim.wait 10000
          (fn []
            (local client (. (vim.lsp.get_clients {:bufnr 0 :name :fennel_ls}) 1))
            (and client (client:supports_method "textDocument/completion")))
          100))))
  (eq attached true))

(deftest T "fennel-ls shows a shared module docstring at the calling site"
  (when (not= (child.fn.executable :fennel-ls) 1)
    (test.skip "fennel-ls not on PATH"))
  (child.cmd "edit fnl/config/review/github.fnl")
  (eq
    (child.lua_func
      (fn []
        (var client nil)
        (assert
          (vim.wait 10000
            (fn []
              (set client (. (vim.lsp.get_clients {:bufnr 0 :name :fennel_ls}) 1))
              (and client (client:supports_method "textDocument/hover")))))
        (assert (> (vim.fn.search "github[.]\\zsgraphql" "w") 0))
        (assert client)
        (local params (vim.lsp.util.make_position_params 0 client.offset_encoding))
        (local reply (assert (client:request_sync "textDocument/hover" params 5000 0)))
        (not= (string.find (vim.inspect reply.result) "Send a GraphQL query" 1 true) nil)))
    true))

(deftest T "gopls actually attaches to a go buffer"
  (when (not= (child.fn.executable :gopls) 1)
    (test.skip "gopls not on PATH"))
  (child.lua_func
    (fn []
      ((fn []
        (local root (vim.fn.tempname))
        (vim.fn.mkdir root "p")
        (vim.fn.writefile ["module example.com/demo" "" "go 1.22"] (.. root "/go.mod"))
        (vim.fn.writefile ["package main" "" "func main(){fmt.Println(42)}"]
          (.. root "/main.go"))
        (vim.cmd.edit (.. root "/main.go"))
        nil))
      nil))
  (local attached
    (child.lua_func
      (fn []
        (vim.wait 15000
          (fn [] (> (length (vim.lsp.get_clients {:bufnr 0 :name :gopls})) 0))
          100))))
  (eq attached true)
  (local highlight-hooks
    (child.lua_func #(length (vim.api.nvim_get_autocmds {:event :CursorHold :buf 0}))))
  (eq (> highlight-hooks 0) true)
  (child.cmd "silent write")
  (eq (child.lua_func #(vim.fn.readfile (vim.api.nvim_buf_get_name 0)))
    ["package main" "" "import \"fmt\"" "" "func main() { fmt.Println(42) }"]))

(deftest T "pyright attaches with the project venv as its interpreter"
  (when (not= (child.fn.executable :pyright-langserver) 1)
    (test.skip "pyright-langserver not on PATH"))
  (local python
    (child.lua_func
      (fn []
        (local root (vim.fn.resolve (vim.fn.tempname)))
        (vim.fn.mkdir (.. root "/.venv/bin") "p")
        (local python (.. root "/.venv/bin/python"))
        (vim.fn.writefile ["#!/bin/sh"] python)
        (vim.fn.setfperm python :rwxr-xr-x)
        (vim.fn.writefile ["[project]" "name = \"demo\""] (.. root "/pyproject.toml"))
        (vim.fn.writefile ["x = 1"] (.. root "/main.py"))
        (vim.cmd.edit (.. root "/main.py"))
        python)))
  (local configured
    (child.lua_func
      (fn []
        (vim.wait 15000
          (fn []
            (local client (. (vim.lsp.get_clients {:bufnr 0 :name :pyright}) 1))
            (and (not= client nil) client.initialized
              (not= (vim.tbl_get client.settings :python :pythonPath) nil)))
          100))))
  (eq configured true)
  (eq
    (child.lua_func
      (fn []
        (vim.tbl_get (vim.lsp.get_clients {:bufnr 0 :name :pyright}) 1 :settings :python :pythonPath)))
    python))

(deftest T "jdtls actually attaches to a java buffer"
  (when (not= (child.fn.executable :jdtls) 1)
    (test.skip "jdtls not on PATH"))
  (child.lua_func
    (fn []
      ((fn []
        (local root (vim.fn.tempname))
        (vim.fn.mkdir root "p")
        (vim.fn.writefile
          ["<project>" "  <modelVersion>4.0.0</modelVersion>"
           "  <groupId>com.example</groupId>" "  <artifactId>demo</artifactId>"
           "  <version>1.0</version>"]
          (.. root "/pom.xml"))
        (vim.fn.mkdir (.. root "/src") "p")
        (vim.fn.writefile
          ["public class Demo {" "  public static void main(String[] a) {}" "}"]
          (.. root "/src/Demo.java"))
        (vim.cmd.edit (.. root "/src/Demo.java"))
        nil))
      nil))
  (local attached
    (child.lua_func
      (fn []
        (vim.wait 30000
          (fn [] (> (length (vim.lsp.get_clients {:bufnr 0 :name :jdtls})) 0))
          100))))
  (eq attached true))

T
