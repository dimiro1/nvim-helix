(local uv vim.uv)
(local prompt-version 3)

(fn dir []
  "Locate saved annotations under Neovim's cache directory."
  (vim.fs.joinpath (vim.fn.stdpath :cache) :annotate))

(fn content [buf]
  "Join the buffer's current lines without adding a trailing newline."
  (table.concat (vim.api.nvim_buf_get_lines buf 0 -1 false) "\n"))

(fn canonical [path]
  "Resolve symlinks in existing parents even before a new file's first save."
  (local real (uv.fs_realpath path))
  (local parent (vim.fs.dirname path))
  (if (or real (not parent) (= path parent)) (or real path)
      (vim.fs.joinpath (canonical parent) (vim.fs.basename path))))

(fn key [buf backend model]
  "Hash the prompt, backend, model, worktree, file and current text in cache-key order."
  (local file (vim.api.nvim_buf_get_name buf))
  (local root (or (vim.fs.root file ".git") (vim.fs.dirname file)))
  (local identity [prompt-version backend model (canonical root) (canonical file) (content buf)])
  (vim.fn.sha256 (table.concat identity "\0")))

(fn path [id]
  "Return the JSON file for one cache key."
  (vim.fs.joinpath (dir) (.. id ".json")))

(fn read [id]
  "Return a version 1 entry with a list of notes. Treat missing or corrupt data as a cache miss."
  (local file (io.open (path id) :r))
  (when file
    (local text (file:read "*a"))
    (file:close)
    (case (pcall vim.json.decode text)
      (true entry) (when (and (= :table (type entry)) (= entry.version 1)
                              (= :table (type entry.notes)) (vim.islist entry.notes))
                     entry))))

(fn replace [final data]
  "Publish only a complete, closed temporary file and remove it if replacement fails."
  (local (fd tmp) (uv.fs_mkstemp (.. final ".XXXXXX")))
  (if (not (and fd tmp)) false
      (let [written (uv.fs_write fd data 0)
            closed (uv.fs_close fd)]
        (if (and (= written (length data)) closed (uv.fs_rename tmp final)) true
            (do (uv.fs_unlink tmp) false)))))

(fn write [id entry]
  "Save an entry atomically and return false if the cache cannot be written."
  (local (ok data) (pcall vim.json.encode entry))
  (and ok (pcall vim.fn.mkdir (dir) :p) (replace (path id) data)))

(fn delete [id]
  "Forget an entry, ignoring a file that has already disappeared."
  (uv.fs_unlink (path id))
  nil)

{:PROMPT_VERSION prompt-version : dir : content : key : read : write : delete}
