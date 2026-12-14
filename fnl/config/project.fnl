;; Resolve paths for browsing and searching from the focused buffer.
(fn buffer-dir [handle]
  "Return the file's parent, the browsed directory or the cwd for an unnamed buffer."
  (local buf (or handle 0))
  (local name (vim.api.nvim_buf_get_name buf))
  (if (= name "") (assert (vim.uv.cwd))
      (= (. vim.bo buf :filetype) :directory) (vim.fs.normalize name {:plain true})
      (vim.fs.dirname name)))

(fn root []
  "Find the nearest Git root, falling back to the browsed directory or the editor cwd."
  (local dir (buffer-dir))
  (or (vim.fs.root dir ".git")
      (and (= vim.bo.filetype :directory) dir)
      (assert (vim.uv.cwd))))

{:buffer_dir buffer-dir : root}
