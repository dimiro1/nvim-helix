;; Give the cache and LSP lookups a common path for files behind symlinks.
(fn canonical [path]
  "Resolve symlinks in existing parents even before a new file's first save."
  (local real (vim.uv.fs_realpath path))
  (local parent (vim.fs.dirname path))
  (if (or real (not parent) (= path parent)) (or real path)
      (vim.fs.joinpath (canonical parent) (vim.fs.basename path))))

{: canonical}
