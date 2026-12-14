;; Match mode badges and statusline highlights to the active colorscheme.
(local api vim.api)

(local labels {})
(local groups {})
(local sources {})

(fn mode [label group source codes]
  "Give related Vim modes a common badge and take its fill from a theme highlight."
  (assert (not (. groups label)) (.. "Duplicate mode label " label))
  (assert (not (. sources group)) (.. "Duplicate mode highlight " group))
  (tset groups label group)
  (tset sources group source)
  (each [_ code (ipairs codes)]
    (assert (not (. labels code)) (.. "Duplicate Vim mode " code))
    (tset labels code label)))

(mode :NOR :StatuslineModeNormal :Function [:n :no :nov :noV "no\022" :niI :niR :niV :nt :ntT])
(mode :INS :StatuslineModeInsert :PreProc [:i :ic :ix])
(mode :VIS :StatuslineModeVisual :Statement [:v :vs :V :Vs "\022" "\022s" :s :S "\019"])
(mode :REP :StatuslineModeReplace :DiagnosticError [:R :Rc :Rx :Rv :Rvc :Rvx])
(mode :CMD :StatuslineModeCommand :Constant [:c :cv])
(mode :PMT :StatuslineModePrompt :DiagnosticInfo [:r :rm :r?])
(mode :SHL :StatuslineModeShell :Operator ["!"])
(mode :TRM :StatuslineModeTerm :Type [:t])

(local badges {:StatuslineZoom :DiagnosticHint})
(local accents
  {:StatuslineError :DiagnosticError :StatuslineWarn :DiagnosticWarn
   :StatuslineModified :DiagnosticWarn
   :StatuslineDiffAdd :Added :StatuslineDiffChange :Changed :StatuslineDiffDelete :Removed})

(fn ink [fill]
  "Choose black or white badge text using the Rec. 601 luma of the RGB fill."
  (local r (% (math.floor (/ fill 65536)) 256))
  (local g (% (math.floor (/ fill 256)) 256))
  (local b (% fill 256))
  (if (>= (+ (* r 299) (* g 587) (* b 114)) 128000) 0 0xffffff))

(fn resolve [name]
  "Follow highlight links to read the current theme's actual colors."
  (api.nvim_get_hl 0 {: name :link false}))

(fn paint []
  "Refresh mode badges and accent text, falling back to StatusLine for unstyled sources."
  (local bar (. (resolve :StatusLine) :bg))
  (each [group source (pairs (vim.tbl_extend :error sources badges))]
    (local fill (. (resolve source) :fg))
    (api.nvim_set_hl 0 group (if fill {:fg (ink fill) :bg fill :bold true} {:link :StatusLine})))
  (each [group source (pairs accents)]
    (local fg (. (resolve source) :fg))
    (api.nvim_set_hl 0 group (if fg {: fg :bg bar} {:link :StatusLine}))))

{:mode_labels labels :mode_groups groups :mode_sources sources
 :badge_sources badges :accent_sources accents : ink : paint}
