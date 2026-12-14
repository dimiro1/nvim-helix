;; Track visited directories and let :Z jump to a match or open a ranked list.
(import-macros {: augroup : defcommand} :fnl.config.macros)
(local log (vim.log.new {:name :zoxide}))

(fn available? []
  "Check whether zoxide is executable on PATH."
  (= 1 (vim.fn.executable :zoxide)))

(fn missing []
  "Tell the user that zoxide is missing."
  (vim.notify "zoxide not found on PATH" vim.log.levels.ERROR))

(fn track [dir]
  "Keep directory changes working even when Zoxide fails."
  (local ok (pcall vim.fn.system [:zoxide :add dir]))
  (local code vim.v.shell_error)
  (if (not ok) (log.warn "could not start zoxide add")
      (not= code 0) (log.warn "zoxide add failed" {: code}))
  nil)

(fn cd [dir]
  "Change directory literally, preserving spaces, # and | in the name. Return whether it worked."
  (let [ok (pcall vim.cmd.cd {:args [dir] :magic {:file false :bar false}})]
    (if ok
        (vim.notify (vim.fn.fnamemodify dir ":~"))
        (vim.notify (.. "zoxide could not change directory to " dir) vim.log.levels.WARN))
    ok))

(fn query [words]
  "Return matching directories in Zoxide order or nil when the query has no usable result."
  (let [dirs (vim.fn.systemlist (vim.list_extend [:zoxide :query] words))]
    (when (and (= 0 vim.v.shell_error) (> (length dirs) 0) (not= "" (. dirs 1)))
      dirs)))

(fn jump [words]
  "Change to the best match for the search terms or report why the jump failed."
  (if (not (available?)) (missing)
      (let [dirs (query words)]
        (if dirs (cd (. dirs 1))
            (vim.notify (.. "zoxide: no match for " (table.concat words " ")) vim.log.levels.WARN)))))

(fn top []
  "Return the highest-ranked directory if Zoxide has one."
  (when (available?)
    (local dirs (query []))
    (and dirs (. dirs 1))))

(fn start-in-top []
  "Jump to the top directory only when Neovide starts without file arguments."
  (let [dir (and vim.g.neovide (= 0 (vim.fn.argc)) (top))]
    (if dir (cd dir) false)))

(fn label [dir]
  "Show the directory name first and its parent alongside it."
  (let [path (vim.fn.fnamemodify dir ":~")
        parent (vim.fs.dirname path)]
    (if (or (= parent ".") (= parent path)) path
        (.. (vim.fs.basename path) "  " parent))))

(fn select-directory [dirs]
  "Preview candidates and release the preview on selection or cancellation."
  (local ui (require :config.picker_ui))
  (ui.select_with_preview dirs
    {:kind :zoxide :prompt ui.PROMPTS.zoxide :format_item label :contents ui.path_contents}
    cd))

(fn pick []
  "Offer the ranked directory list or explain why it is unavailable."
  (if (not (available?)) (missing)
      (let [dirs (query ["--list"])]
        (if dirs (select-directory dirs)
            (vim.notify "zoxide: no recent directories" vim.log.levels.WARN)))))

(defcommand Z
  "Jump to a recent directory (zoxide)"
  [words {:nargs "*"}]
  (if (= 0 (length words)) (pick) (jump words)))

(fn setup []
  "Register :Z and track visited directories when Zoxide is installed."
  (Z.setup)
  (augroup :config.zoxide
    (autocmd :VimEnter {} [] (start-in-top))
    (autocmd :DirChanged {:when (available?)} [] (track vim.v.event.cwd))))

{: setup : pick : jump : top :start_in_top start-in-top}
