;; Check that cached notes survive restarts and expire when their inputs change.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local child (test.new_child_neovim))
(local {: eq : neq : matches : contains} (dofile "tests/helpers/expect.lua"))

(fn prepare []
  "Give the child a private cache and one reusable source buffer."
  (local root (vim.fn.tempname))
  (local stdpath vim.fn.stdpath)
  (set vim.fn.stdpath (fn [what] (if (= what :cache) root (stdpath what))))
  (local cache (require :config.annotate.cache))
  (assert (= cache (require :config.annotate_cache)))
  (local buf (vim.api.nvim_create_buf false true))
  (vim.api.nvim_buf_set_name buf (.. root "/source.lua"))
  (fn key [model content backend]
    "Derive a key from the requested model, text and optional backend."
    (vim.api.nvim_buf_set_lines buf 0 -1 false [content])
    (cache.key buf (or backend :claude) model))
  (fn seed [data]
    "Write raw JSON to test the reader independently of the writer."
    (local id (key :m :x))
    (local path (.. (cache.dir) "/" id ".json"))
    (vim.fn.mkdir (cache.dir) :p)
    (vim.fn.writefile [data] path)
    (values (cache.read id) path))
  (set _G.fixture {: root : cache : key : seed}))

(fn restart []
  "Start each case with an empty cache."
  (child.restart ["--cmd" "let $XDG_STATE_HOME = tempname()" "-u" "init.lua"])
  (child.lua_func prepare))

(fn log-path []
  "Locate this child's private annotation log."
  (.. (child.fn.stdpath :log) "/annotate.log"))

(local T (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))
(local entry
  {:version 1 :file_done true
   :notes [{:line 3 :symbol :foo :summary "does foo" :detail "long foo" :scope :file :end_line 9}
           {:line 12 :symbol :bar :summary "does bar" :detail "long bar" :scope :deep :stale true}]})

(fn write-entry []
  "Store the same pair of notes for read, delete and temporary file checks."
  (child.lua_func
    (fn [data]
      (local {: cache : key} _G.fixture)
      (assert (cache.write (key :m :x) data)))
    entry))

(deftest T "PROMPT_VERSION is 3"
  (eq (child.lua_func (fn [] _G.fixture.cache.PROMPT_VERSION)) 3))

(deftest T "dir lives under the cache directory"
  (eq (child.lua_func #(_G.fixture.cache.dir))
      (.. (child.lua_func (fn [] _G.fixture.root)) "/annotate")))

(deftest T "content joins buffer lines with newlines"
  (local buf (child.api.nvim_create_buf false true))
  (child.api.nvim_buf_set_lines buf 0 -1 false [:a :b :c])
  (eq (child.lua_func (fn [b] (_G.fixture.cache.content b)) buf) "a\nb\nc"))

(deftest T "key is 64 hex characters"
  (local key (child.lua_func #(_G.fixture.key :sonnet :a)))
  (eq (length key) 64)
  (matches key "^%x+$"))

(deftest T "key differs by backend, model and content"
  (local keys
    (child.lua_func
      (fn []
        (local key _G.fixture.key)
        [(key :sonnet :a) (key :haiku :a) (key :sonnet :b) (key :sonnet :a :codex)])))
  (eq (length (vim.fn.uniq (vim.fn.sort keys))) 4))

(deftest T "key differs for the same canonical source in two worktrees"
  (local keys
    (child.lua_func
      (fn []
        (local base (vim.fn.tempname))
        (local file (.. base "/source.lua"))
        (vim.fn.mkdir (.. base "/left/.git") :p)
        (vim.fn.mkdir (.. base "/right/.git") :p)
        (vim.fn.writefile ["return 1"] file)
        (fn worktree-key [worktree]
          "Read the key through a symlink in a distinct repository."
          (local name (.. base "/" worktree "/source.lua"))
          (assert (vim.uv.fs_symlink file name))
          (local buf (vim.api.nvim_create_buf false true))
          (vim.api.nvim_buf_set_name buf name)
          (vim.api.nvim_buf_set_lines buf 0 -1 false ["return 1"])
          (assert (= (vim.uv.fs_realpath name) (vim.uv.fs_realpath file)))
          (local id (_G.fixture.cache.key buf :claude :sonnet))
          (vim.api.nvim_buf_delete buf {:force true})
          id)
        {:left (worktree-key :left) :right (worktree-key :right)})))
  (neq keys.left keys.right))

(deftest T "key uses canonical paths even before a new file exists"
  (child.lua_func
    (fn []
      (local {:root dir : key : cache} _G.fixture)
      (local parent (vim.uv.fs_realpath (vim.fs.dirname dir)))
      (local root (vim.fs.joinpath parent (vim.fs.basename dir)))
      (local file (.. root "/source.lua"))
      (local fields [cache.PROMPT_VERSION :claude :m root file :c])
      (local before (key :m :c))
      (assert (= before (vim.fn.sha256 (table.concat fields "\0"))))
      (vim.fn.mkdir root :p)
      (vim.fn.writefile [:c] file)
      (assert (= (key :m :c) before)))))

(deftest T "write then read round-trips an entry"
  (write-entry)
  (eq (child.lua_func #(_G.fixture.cache.read (_G.fixture.key :m :x))) entry))

(deftest T "read of an unwritten key is nil"
  (eq (child.lua_func #(= (_G.fixture.cache.read (_G.fixture.key :m :never)) nil)) true)
  (eq (child.fn.filereadable (log-path)) 0))

(deftest T "reads an existing version 1 entry without rewriting it"
  (child.lua_func
    (fn []
      (local data "{\"version\":1,\"file_done\":false,\"notes\":[{\"line\":3,\"symbol\":\"x\",\"summary\":\"a\",\"detail\":\"b\"}]}")
      (local (stored path) (_G.fixture.seed data))
      (assert (vim.deep_equal stored (vim.json.decode data)))
      (assert (= (. (vim.fn.readfile path) 1) data)))))

(fn rejected? [json]
  "Check whether the cache treats a malformed entry as a miss."
  (child.lua_func (fn [data] (= (_G.fixture.seed data) nil)) json))

(deftest T "corrupt JSON is a cache miss with a warning that omits the notes"
  (child.lua_func (fn [] (set vim.notify (fn [msg] (error msg)))))
  (eq (rejected? "{\"notes\":[\"private note\"") true)
  (local warning (. (child.fn.readfile (log-path)) 2))
  (contains warning "[WARN]")
  (contains warning "invalid annotation cache JSON")
  (eq (warning:find "private note" 1 true) nil))

(deftest T "read of a wrong version is nil"
  (eq (rejected? (vim.json.encode {:version 2})) true))

(deftest T "read of an entry whose notes are not a list is nil"
  (eq (rejected? (vim.json.encode {:version 1 :file_done true :notes :x})) true)
  (contains (. (child.fn.readfile (log-path)) 2) "invalid annotation cache entry"))

(deftest T "delete removes the entry and is idempotent"
  (write-entry)
  (child.lua_func
    (fn []
      (local {: cache : key} _G.fixture)
      (local id (key :m :x))
      (cache.delete id)
      (assert (= (cache.read id) nil))
      (assert (pcall cache.delete id))))
  (eq (child.fn.filereadable (log-path)) 0))

(deftest T "a failed delete records the filesystem code without the cache path"
  (child.lua_func
    (fn []
      (set vim.uv.fs_unlink (fn [] (values nil "permission denied: private-path" :EACCES)))
      (_G.fixture.cache.delete :private-key)))
  (local warning (. (child.fn.readfile (log-path)) 2))
  (contains warning "could not remove annotation cache file")
  (contains warning "EACCES")
  (eq (warning:find "private-" 1 true) nil))

(deftest T "notes must be an array, even when empty"
  (local prefix "{\"version\":1,\"file_done\":true,\"notes\":")
  (each [_ notes (ipairs ["{}" "{\"line\":1}" "null"])]
    (eq (rejected? (.. prefix notes "}")) true notes))
  (eq (child.lua_func (fn [data] (_G.fixture.seed data)) (.. prefix "[]}"))
      {:version 1 :file_done true :notes []}))

(deftest T "failed replacement leaves the previous entry intact and cleans up the temporary file"
  (child.lua_func
    (fn []
      (local {: key : cache} _G.fixture)
      (local id (key :m :x))
      (local original {:version 1 :file_done true :notes []})
      (assert (cache.write id original))
      (local rename vim.uv.fs_rename)
      (set vim.uv.fs_rename (fn [] (values nil "simulated failure")))
      (local saved (cache.write id {:version 1 :file_done false :notes []}))
      (set vim.uv.fs_rename rename)
      (assert (and (= saved false) (vim.deep_equal (cache.read id) original)))
      (assert (= (length (vim.fn.readdir (cache.dir))) 1)))))

(deftest T "an unavailable cache directory returns failure without raising"
  (child.lua_func
    (fn []
      (local {: key : cache : root} _G.fixture)
      (vim.fn.writefile ["not a directory"] root)
      (assert (= (cache.write (key :m :x) {:version 1 :file_done true :notes []}) false)))))

(deftest T "write leaves no tmp file behind"
  (write-entry)
  (local dir (child.lua_func #(_G.fixture.cache.dir)))
  (eq (length (child.fn.glob (.. dir "/*") false true)) 1)
  (eq (length (child.fn.glob (.. dir "/*.json") false true)) 1))

T
