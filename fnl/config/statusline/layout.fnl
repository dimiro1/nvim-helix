;; Choose which statusline details fit in the available display columns.
(local {: mode_groups} (require :config.statusline.style))
(local path-max-width 40)
(local right-min-width {})
(local metadata [])

(fn field [name min-width]
  "Append a right-side field in display order and record its minimum width in columns."
  (assert (not (. right-min-width name)) (.. "Duplicate statusline field " name))
  (table.insert metadata name)
  (tset right-min-width name min-width))

(field :encoding 80)
(field :line_ending 90)
(field :filetype 60)

(fn escape [text]
  "Keep literal text from becoming a statusline item when Neovim expands the result."
  (local escaped (text:gsub "%%" "%%%%"))
  escaped)

(fn display-width [segment]
  "Count display cells, protecting literal percent signs before removing highlight switches."
  (local literal (segment:gsub "%%%%" "_"))
  (local plain (literal:gsub "%%#[^#]*#" ""))
  (vim.fn.strdisplaywidth plain))

(fn tint [text group colored]
  "Wrap active text in a highlight group and return to the bar's base color."
  (if colored (.. "%#" group "#" text "%#StatusLine#") text))

(fn badge [text group]
  "Pad a colored mode or position badge on both sides."
  (if group (tint (.. " " text " ") group true) text))

(fn zoom-badge [colored]
  "Keep the zoom indicator visible even in an inactive split."
  (.. " " (badge :ZOOM (and colored :StatuslineZoom))))

(local diff-fields [[:add "+" :StatuslineDiffAdd] [:change "~" :StatuslineDiffChange]
                    [:delete "-" :StatuslineDiffDelete]])

(fn diff-segment [summary colored]
  "Format nonzero mini.diff counts in add, change, delete order."
  (if (not= :table (type summary)) ""
      (table.concat
        (icollect [_ [field prefix group] (ipairs diff-fields)]
          (let [n (or (. summary field) 0)]
            (when (> n 0) (tint (.. prefix n) group colored)))) " ")))

(fn diag-segment [errors warnings colored]
  "Show only the diagnostic severities that have a positive count."
  (local parts [])
  (when (> (or errors 0) 0)
    (table.insert parts (tint (.. "E:" errors) :StatuslineError colored)))
  (when (> (or warnings 0) 0)
    (table.insert parts (tint (.. "W:" warnings) :StatuslineWarn colored)))
  (table.concat parts " "))

(fn progress-segment [entries]
  "Display the first active language server and the number of additional tasks."
  (local first (and entries (. entries 1)))
  (if first
      (.. (escape first.name) " " (if first.percentage (.. first.percentage "%%") "…")
          (if (> (length entries) 1) (.. " +" (- (length entries) 1)) ""))
      ""))

(fn search-segment [current total]
  "Show the current search match and total only while matches exist."
  (if (> (or total 0) 0) (string.format "[%d/%d]" (or current 0) total) ""))

(fn encoding-label [encoding fallback]
  "Use the editor encoding for an empty buffer setting and omit UTF-8."
  (local enc (if (and encoding (not= encoding "")) encoding fallback))
  (when (not= enc :utf-8) enc))

(fn short-name [name]
  "Take the last path component after dropping any language server URI query."
  (local path (name:gsub "%?.*$" ""))
  (if (= name "") "[scratch]" (or (path:match "[^/\\]+$") path)))

(fn file-label [name]
  "Keep ordinary paths relative to the project or home and leave URI escaping intact."
  (if (or (= name "") (name:match "^%a[%w+.-]*://")) (short-name name)
      (vim.fn.fnamemodify name ":~:.")))

(fn dependency-hint [name]
  "Identify a decompiled Java class by Maven artifact and version or its containing module."
  (when (name:match "^jdt://")
    (local query (or (name:match "%?(.*)$") ""))
    (local artifact (query:match "maven%.artifactId=/([^=/]+)"))
    (if artifact
        (let [version (query:match "maven%.version=/([^=/]+)")]
          (if version (.. artifact "-" version) artifact))
        (name:match "^jdt://contents/([^/]+)"))))

(fn initial [part]
  "Keep the first character of a directory name and any leading dot."
  (local dot (if (= (part:sub 1 1) ".") "." ""))
  (.. dot (vim.fn.strcharpart part (length dot) 1)))

(fn fit-path [path budget]
  "Abbreviate the least specific directories first, always preserving the final file name."
  (if (< budget 1) path
      (let [width (vim.fn.strdisplaywidth path)]
        (if (<= width budget) path
            (let [parts (vim.split path "/" {:plain true})]
              (var excess (- width budget))
              (for [i 1 (- (length parts) 1) :until (<= excess 0)]
                (local part (. parts i))
                (when (not= part "")
                  (local short (initial part))
                  (tset parts i short)
                  (set excess (+ (- excess (vim.fn.strdisplaywidth part)) (vim.fn.strdisplaywidth short)))))
              (table.concat parts "/"))))))

(fn terminal-title [title name]
  "Use the program's title or extract its executable name from a terminal URI."
  (local text (if (and title (not= title "")) title (or name "")))
  (if (text:match "^term://")
      (vim.fs.basename (or (text:match ":([^: ]*)[^:]*$") ""))
      text))

(fn list-label [info]
  "Distinguish quickfix and location lists and include the selected entry when present."
  (local list (or info.list {}))
  (local title (vim.trim (or list.title "")))
  (local pos (search-segment list.idx list.size))
  (values (if list.loc :location :quickfix) (vim.trim (.. title " " pos))))

(local filetype-kinds
  {:directory (fn [info] (values :directory (vim.fs.basename (vim.fs.normalize info.name {:plain true}))))
   :fugitive (fn [] :git) :fugitiveblame (fn [] :blame) :checkhealth (fn [] :health)})

(local buftype-kinds
  {:help (fn [info] (values :help (vim.fn.fnamemodify info.name ":t:r")))
   :quickfix list-label
   :terminal (fn [info] (values :terminal (terminal-title info.title info.name)))})

(fn special-label [info]
  "Prefer filetype rules over buffer kinds and reserve the full layout for regular files."
  (local rule (or (. filetype-kinds info.filetype) (. buftype-kinds info.buftype)))
  (if rule
      (let [(kind detail) (rule info)]
        (escape (if (and detail (not= detail "")) (.. kind " › " detail) kind)))
      (not= info.buftype "")
      (escape (if (= info.filetype "") (file-label info.name) info.filetype))))

(fn compose [left center right width lw rw]
  "Center on the window midpoint if both gaps fit, falling back to native balancing."
  (local free (and width (- width (display-width center))))
  (local gap (and free (math.floor (/ free 2))))
  (local before (and gap (- gap (or lw (display-width left)))))
  (local after (and gap (- free gap (or rw (display-width right)))))
  (if (and before (>= before 1) (>= after 1))
      (.. left (string.rep " " before) center (string.rep " " after) right)
      (.. left " %=" center "%=" right)))

(fn vcs [s]
  "Keep the worktree and diff counts with the active branch."
  (if s.branch
      (let [diff (diff-segment s.diff s.color)]
        (.. "  " (escape s.branch)
            (if s.worktree (.. " (" (escape s.worktree) ")") "")
            (if (= "" diff) "" (.. " " diff))))
      ""))

(fn extras [s separator]
  "Measure the dependency, file flags and already escaped breadcrumbs beside the path."
  (.. (if s.dependency (.. " (" (escape s.dependency) ")") "")
      (if s.modified (.. " " (tint "[+]" :StatuslineModified s.color)) "")
      (if s.readonly " [RO]" "")
      (if (and s.crumbs (not= "" s.crumbs)) (.. (escape separator) s.crumbs) "")))

(fn right-side [s group]
  "Keep progress, search, diagnostics and position visible while shedding metadata by width."
  (local parts [])
  (fn add [text]
    "Ignore empty segments so only visible items contribute spacing."
    (when (and text (not= text "")) (table.insert parts text)))
  (add s.progress)
  (add s.search)
  (local workspace (diag-segment s.ws_errors s.ws_warnings s.color))
  (when (not= workspace "") (add (.. "[" workspace "]")))
  (add (diag-segment s.errors s.warnings s.color))
  (add (badge (string.format "%d:%d" s.line s.col) group))
  (each [_ key (ipairs metadata)]
    (when (and (. s key) (or (not s.width) (>= s.width (. right-min-width key))))
      (add (escape (. s key)))))
  (.. (table.concat parts "  ") " "))

(fn build [s separator cap]
  "Arrange a compact label or a complete file statusline from a snapshot of window state."
  (local group (and s.color (. mode_groups s.mode_label)))
  (local mode (.. " " (badge (or s.mode_label "     ") group) (if s.zoomed (zoom-badge s.color) "")))
  (if s.special (compose mode s.special " " s.width)
      (let [left (.. mode (vcs s))
            tail (extras s (or separator " › "))
            right (right-side s group)
            lw (and s.width (display-width left))
            rw (and s.width (display-width right))
            budget (and s.width (- s.width lw rw (display-width tail) 2))
            file (if budget (fit-path s.file (math.min (or cap path-max-width) budget)) s.file)]
        (compose left (.. (escape file) tail) right s.width lw rw))))

{: build :path_max_width path-max-width : compose : tint : initial :zoom_badge zoom-badge :diag_segment diag-segment
 :diff_segment diff-segment :progress_segment progress-segment :search_segment search-segment
 :encoding_label encoding-label :display_width display-width :fit_path fit-path
 :file_label file-label :short_name short-name :dependency_hint dependency-hint
 :terminal_title terminal-title :special_label special-label
 :filetype_kinds filetype-kinds :buftype_kinds buftype-kinds :right_min_width right-min-width}
