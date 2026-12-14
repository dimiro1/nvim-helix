;; Each feature registers its groups at setup time. Repeating setup replaces
;; only that feature's hooks. Run `make fennel` to rebuild the Lua module.
(import-macros {: augroup} :fnl.config.macros)

(fn lsp [server]
  "Attach completion and reference highlights, handle doc floats and open Java class URIs."
  (local references (require :config.document_highlight))
  (augroup :config.lsp
    (autocmd :WinEnter {} []
      ;; A second Space k focuses the docs float. Escape closes it there too.
      (when (not= vim.w.lsp_floating_bufnr nil)
        (vim.keymap.set :n "<Esc>" "<Cmd>bdelete<CR>"
                        {:buffer 0 :nowait true :silent true :desc "Close docs"})))

    (autocmd :LspAttach {} [ev]
      (local client (assert (vim.lsp.get_client_by_id ev.data.client_id)))
      (when (client:supports_method :textDocument/completion)
        (vim.lsp.completion.enable true client.id ev.buf))
      (when (client:supports_method :textDocument/documentHighlight ev.buf)
        (references.attach ev.buf)))

    (autocmd :BufReadCmd {:pattern "jdt://*"} [ev]
      (server.open_jdt_class ev.buf ev.match))))

(fn annotate [render unload restore persist]
  "Refresh visible notes and keep their cache in sync with reads, writes and unloads."
  (augroup :config.annotate
    (autocmd :CursorMoved {} [ev]
      (when (. render.state ev.buf)
        (render.refresh 0)))
    (autocmd :WinScrolled {} [ev]
      (when (and (not= ev.win 0) (vim.api.nvim_win_is_valid ev.win)
                 (. render.state (vim.api.nvim_win_get_buf ev.win)))
        (render.refresh ev.win)))
    (autocmd :ColorScheme {} [] (render.highlights))
    ;; :bdelete unloads a buffer without wiping it.
    (autocmd [:BufUnload :BufWipeout] {} [ev] (unload ev.buf))
    (autocmd :BufReadPost {} [ev]
      (unload ev.buf)
      (restore ev.buf))
    (autocmd :BufWritePost {} [ev] (persist ev.buf))))

(fn statusline [line paint update-branch zoomed-tabs]
  "Update cached branch, progress and zoom state and redraw when those values change."
  (augroup :config.statusline.modes
    (autocmd :ColorScheme {} [] (paint)))
  (augroup :config.statusline
    (autocmd [:BufEnter :FocusGained :DirChanged] {} [ev]
      (update-branch ev.buf)))
  (augroup :config.statusline.redraw
    (autocmd :LspProgress {} [ev]
      (line.track_progress ev.data)
      (vim.cmd.redrawstatus))
    (autocmd :LspDetach {} [ev]
      (line.forget_client ev.data.client_id)
      (vim.cmd.redrawstatus))
    (autocmd :User {:pattern :MiniDiffUpdated :command :redrawstatus})
    (autocmd :User {:pattern :WindowZoom} [ev]
      (tset zoomed-tabs ev.data.tab (or ev.data.zoomed nil))
      (vim.cmd.redrawstatus))))

(fn cmdline []
  "Trigger completion as the command line or search pattern changes."
  (augroup :config.cmdlinecomplete
    (autocmd :CmdlineChanged {:pattern [":" "/" "\\?"]} [] (vim.fn.wildtrigger))))

(fn treesitter [plugins]
  "Start highlighting when a buffer gets a filetype with an installed parser."
  (augroup :config.treesitter
    (autocmd :FileType {} [ev]
      ;; A parser may still be compiling on first boot. Keep legacy syntax.
      (let [lang (plugins.treesitter_lang ev.match)]
        (when lang (pcall vim.treesitter.start ev.buf lang))))))

{: lsp : annotate : statusline : cmdline : treesitter}
