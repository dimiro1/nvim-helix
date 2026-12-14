;; Share temporary LSP documents across overlapping annotation requests.
(local api vim.api)
(local {: canonical} (require :config.annotate.path))
(local borrowed {})

(fn attached? [client file]
  "Check whether Neovim already owns this document for the language server."
  (local target (canonical file))
  (accumulate [found false buf (pairs client.attached_buffers)]
    (or found (and (api.nvim_buf_is_valid buf) (= target (canonical (api.nvim_buf_get_name buf)))))))

(fn read-lines [file]
  "Prefer unsaved buffer text and tolerate a file disappearing during a lookup."
  (local buf (vim.fn.bufnr file))
  (if (and (not= buf -1) (api.nvim_buf_is_loaded buf))
      (api.nvim_buf_get_lines buf 0 -1 false)
      (case (pcall vim.fn.readfile file)
        (true lines) lines
        _ [])))

(fn borrow [client uri lines]
  "Share a temporary didOpen across overlapping lookups for the same client and URI."
  (local counts (or (. borrowed client.id) {}))
  (local count (. counts uri))
  (local file (vim.uri.to_fname uri))
  (if count (do (tset counts uri (+ count 1)) true)
      (attached? client file) false
      (do
        (tset borrowed client.id counts)
        (tset counts uri 1)
        ;; TypeScript requires an open document to find a caller's references.
        (client:notify :textDocument/didOpen
          {:textDocument {: uri :version 0
                          :languageId (or (vim.filetype.match {:filename file}) "")
                          :text (.. (table.concat (lines uri) "\n") "\n")}})
        true)))

(fn release [client uri]
  "Close the last temporary reference unless the user has since opened the file."
  (local counts (. borrowed client.id))
  (local remaining (- (. counts uri) 1))
  (if (> remaining 0) (tset counts uri remaining)
      (do
        (tset counts uri nil)
        (when (not (next counts)) (tset borrowed client.id nil))
        (when (not (attached? client (vim.uri.to_fname uri)))
          (client:notify :textDocument/didClose {:textDocument {: uri}})))))

(fn for-run [client root]
  "Keep a snapshot per file and borrow each document at most once in this run."
  (local files {})
  (local opened {})
  (fn lines [uri]
    "Read the file on first access, then reuse the same lines for snippets and didOpen."
    (when (not (. files uri))
      (tset files uri (read-lines (vim.uri.to_fname uri))))
    (. files uri))
  (fn slice [uri first last]
    "Return an inclusive zero-based range clipped to the available lines."
    (local text (lines uri))
    (vim.list_slice text (math.max 1 (+ first 1)) (math.min (length text) (+ last 1))))
  (fn relative [uri]
    "Prefer a project-relative path while retaining outside caller locations."
    (local file (canonical (vim.uri.to_fname uri)))
    (or (vim.fs.relpath root file) file))
  (fn inside [uri]
    "Return a relative path only for file URIs inside the workspace."
    (when (vim.startswith uri "file:")
      (vim.fs.relpath root (canonical (vim.uri.to_fname uri)))))
  (fn ensure-open [uri]
    "Open a document for references when the server has no attached buffer."
    (when (and (not (. opened uri)) (borrow client uri lines))
      (tset opened uri true)))
  (fn close []
    "Release every temporary document after completion, cancellation or timeout."
    (each [uri (pairs opened)]
      (tset opened uri nil)
      (release client uri)))
  {: slice : relative : inside :ensure_open ensure-open : close})

{:for_run for-run}
