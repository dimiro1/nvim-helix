;; Collect window, Git and LSP state and refresh the statusline as it changes.
(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)
(local layout (require :config.statusline.layout))
(local style (require :config.statusline.style))
(var features {:git true :breadcrumbs true})
(var crumbs nil)
(local endings {:unix :LF :dos :CRLF :mac :CR})
(local severity vim.diagnostic.severity)
(local progress {})
(var progress-text "")

(fn parse-head [content]
  "Keep the Lua helper available even when branch tracking is disabled."
  ((. (require :config.git) :parse_head) content))

(fn branch [root]
  "Load the Git reader only for a repository, never during redraw."
  (when root ((. (require :config.git) :branch) root)))

(fn detect-branch [path]
  "Find the branch or detached commit for a path without launching a process."
  (branch (vim.fs.root path ".git")))

(fn update-branch [buf]
  "Read Git metadata on buffer and directory events and clear it for non-file windows."
  (local root (when (= "" (. vim.bo buf :buftype)) (vim.fs.root buf ".git")))
  (tset vim.b buf :config_branch (branch root))
  (tset vim.b buf :config_worktree (and root (vim.fs.basename root))))

(fn progress-entries []
  "Order active jobs by client and token so the first label stays stable across reports."
  (local keys (vim.tbl_keys progress))
  (table.sort keys)
  (icollect [_ key (ipairs keys)] (. progress key)))

(fn update-progress []
  "Format progress once per event so redraws never sort client tokens."
  (set progress-text (layout.progress_segment (progress-entries))))

(fn track-progress [data]
  "Track one client token and preserve its percentage across message-only reports."
  (case data
    (where {: client_id :params {: token : value}} (= :table (type value)))
    (let [key (.. client_id ":" token)
          previous (. progress key)]
      (if (= value.kind :end) (tset progress key nil)
          (let [client (vim.lsp.get_client_by_id client_id)]
            (tset progress key {:name (or (and client client.name) :lsp)
                                :percentage (or value.percentage (and previous previous.percentage))})))
      (update-progress))))

(fn forget-client [id]
  "Drop unfinished progress tokens when a language server detaches."
  (local prefix (.. id ":"))
  (each [key (pairs progress)]
    (when (vim.startswith key prefix) (tset progress key nil)))
  (update-progress))

(fn search-count []
  "Report matches for an active search, tolerating an incomplete pattern."
  (if (= vim.v.hlsearch 1)
      (case (pcall vim.fn.searchcount {:recompute true :maxcount 999})
        (true {: current : total}) (layout.search_segment current total)
        _ "")
      ""))

(fn special-info [buf win]
  "Read compact labels from the window that owns a quickfix list or terminal."
  (local opts (. vim.bo buf))
  (local buftype opts.buftype)
  (local filetype opts.filetype)
  (when (or (not= "" buftype) (. layout.filetype_kinds filetype))
    (local info {: buftype : filetype :name (api.nvim_buf_get_name buf)})
    (if (= buftype :quickfix)
        (let [loc (= 1 (. (or (. (vim.fn.getwininfo win) 1) {}) :loclist))
              what {:title 0 :idx 0 :size 0}
              list (if loc (vim.fn.getloclist win what) (vim.fn.getqflist what))]
          (set info.list {: loc :title list.title :idx list.idx :size list.size}))
        (= buftype :terminal) (set info.title (. vim.b buf :term_title)))
    info))

(local statusline (vim.tbl_extend :error layout style
                    {:parse_head parse-head :detect_branch detect-branch
                     : progress :track_progress track-progress :forget_client forget-client
                     :progress_entries progress-entries :search_count search-count :special_info special-info}))

(fn build [snapshot]
  "Use the configured path limit and the live breadcrumb separator for this layout."
  (layout.build snapshot (and crumbs crumbs.separator) statusline.path_max_width))

(fn file-state [buf win active]
  "Read file information and cached event data for the window Neovim is drawing."
  (local name (api.nvim_buf_get_name buf))
  (local opts (. vim.bo buf))
  (local vars (. vim.b buf))
  (local counts (vim.diagnostic.count buf))
  (local workspace (vim.diagnostic.count nil))
  (local show-git (and active features.git))
  {:branch (and show-git vars.config_branch)
   :worktree (and show-git vars.config_worktree)
   :diff (and show-git vars.minidiff_summary)
   :file (layout.file_label name)
   :dependency (layout.dependency_hint name)
   :modified opts.modified :readonly opts.readonly
   :crumbs (and active crumbs (crumbs.trail))
   :ws_errors (. workspace severity.ERROR) :ws_warnings (. workspace severity.WARN)
   :errors (. counts severity.ERROR) :warnings (. counts severity.WARN)
   :line (. (api.nvim_win_get_cursor win) 1)
   :col (vim.fn.virtcol "." false win)
   :encoding (layout.encoding_label opts.fileencoding vim.o.encoding)
   :line_ending (. endings opts.fileformat) :filetype opts.filetype
   :search (and active (search-count)) :progress (and active progress-text)})

(fn render []
  "Render the target window, keeping active-only details on the focused split."
  (local win (api.nvim_get_current_win))
  (local buf (api.nvim_win_get_buf win))
  (local active (= win (or (tonumber vim.g.actual_curwin) win)))
  (local info (special-info buf win))
  (local snapshot (if info {:special (layout.special_label info)} (file-state buf win active)))
  (set snapshot.mode_label (when active (. style.mode_labels (. (api.nvim_get_mode) :mode))))
  (set snapshot.color active)
  (set snapshot.zoomed (. vim.t (api.nvim_win_get_tabpage win) :statusline_zoom))
  (set snapshot.width (if (= vim.o.laststatus 3) vim.o.columns (api.nvim_win_get_width win)))
  (build snapshot))

(fn setup [opts]
  "Install the statusline, preserving the choice of Git and breadcrumb integrations on reload."
  (when opts (set features (vim.tbl_extend :force features opts)))
  (set crumbs (and features.breadcrumbs (require :config.breadcrumbs)))
  (style.paint)
  (augroup :config.statusline.modes
    (autocmd :ColorScheme {} [] (style.paint)))
  (augroup :config.statusline
    (autocmd [:BufEnter :FocusGained :DirChanged :BufFilePost] {:when features.git} [ev]
      (update-branch ev.buf)))
  (when features.git (update-branch (api.nvim_get_current_buf)))
  (augroup :config.statusline.redraw
    (autocmd :LspProgress {} [ev]
      (track-progress ev.data)
      (vim.cmd.redrawstatus))
    (autocmd :LspDetach {} [ev]
      (forget-client ev.data.client_id)
      (vim.cmd.redrawstatus))
    (autocmd :User {:pattern :MiniDiffUpdated :command :redrawstatus})
    (autocmd :User {:pattern :WindowZoom} [ev]
      ;; A zoom tab can already be closed when its final notification arrives.
      (when (api.nvim_tabpage_is_valid ev.data.tab)
        (tset vim.t ev.data.tab :statusline_zoom (or ev.data.zoomed nil)))
      (vim.cmd.redrawstatus)))
  (set vim.g.qf_disable_statusline 1)
  (set vim.o.statusline "%{%v:lua.require'config.statusline'.render()%}"))

(doto statusline
  (tset :build build)
  (tset :render render)
  (tset :setup setup))
