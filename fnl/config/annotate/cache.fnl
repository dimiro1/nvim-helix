;; Reuse notes only when the file, worktree, text and model inputs match.
(local uv vim.uv)
(local log (require :config.annotate.log))
(local {: canonical} (require :config.annotate.path))
(local prompt-version (. (require :config.annotate.prompt) :version))

(fn dir []
  "Locate saved annotations under Neovim's cache directory."
  (vim.fs.joinpath (vim.fn.stdpath :cache) :annotate))

(fn content [buf]
  "Join the buffer's current lines without adding a trailing newline."
  (table.concat (vim.api.nvim_buf_get_lines buf 0 -1 false) "\n"))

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
    (local (ok entry) (pcall vim.json.decode text))
    (if (and ok (= :table (type entry)) (= entry.version 1)
             (= :table (type entry.notes)) (vim.islist entry.notes))
        entry
        (do
          (log.warn (if (not text) "could not read annotation cache file"
                        ok "invalid annotation cache entry"
                        "invalid annotation cache JSON"))
          nil))))

(fn unlink [file]
  "Report failed cache cleanup unless the file is already gone."
  (local (ok _ code) (uv.fs_unlink file))
  (when (and (not ok) (not= code :ENOENT))
    (log.warn "could not remove annotation cache file" {: code}))
  nil)

(fn replace [final data]
  "Publish only a complete, closed temporary file and remove it if replacement fails."
  (local (fd tmp) (uv.fs_mkstemp (.. final ".XXXXXX")))
  (if (not (and fd tmp)) false
      (let [written (uv.fs_write fd data 0)
            closed (uv.fs_close fd)]
        (if (and (= written (length data)) closed (uv.fs_rename tmp final)) true
            (do (unlink tmp) false)))))

(fn write [id entry]
  "Save an entry atomically and return false if the cache cannot be written."
  (local (ok data) (pcall vim.json.encode entry))
  (and ok (pcall vim.fn.mkdir (dir) :p) (replace (path id) data)))

(fn delete [id]
  "Forget an entry, ignoring a file that has already disappeared."
  (unlink (path id))
  nil)

{:PROMPT_VERSION prompt-version : dir : content : key : read : write : delete}
