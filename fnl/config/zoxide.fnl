(import-macros {: augroup : defcommand} :fnl.config.macros)

(fn available? []
  (= 1 (vim.fn.executable :zoxide)))

(fn missing []
  (vim.notify "zoxide not found on PATH" vim.log.levels.ERROR))

;; Keep #, | and spaces in directory names literal on the Ex command line.
(fn cd [dir]
  (let [ok (pcall vim.cmd.cd {:args [dir] :magic {:file false :bar false}})]
    (if ok
        (vim.notify (vim.fn.fnamemodify dir ":~"))
        (vim.notify (.. "zoxide could not change directory to " dir) vim.log.levels.WARN))
    ok))

(fn query [words]
  (let [dirs (vim.fn.systemlist (vim.list_extend [:zoxide :query] words))]
    (when (and (= 0 vim.v.shell_error) (> (length dirs) 0) (not= "" (. dirs 1)))
      dirs)))

(fn jump [words]
  (if (not (available?)) (missing)
      (let [dirs (query words)]
        (if dirs (cd (. dirs 1))
            (vim.notify (.. "zoxide: no match for " (table.concat words " ")) vim.log.levels.WARN)))))

(fn top []
  (when (available?)
    (local dirs (query []))
    (and dirs (. dirs 1))))

;; Only a bare Neovide launch has an incidental working directory.
(fn start-in-top []
  (let [dir (and vim.g.neovide (= 0 (vim.fn.argc)) (top))]
    (if dir (cd dir) false)))

(fn label [dir]
  (let [path (vim.fn.fnamemodify dir ":~")
        parent (vim.fs.dirname path)]
    (if (or (= parent ".") (= parent path)) path
        (.. (vim.fs.basename path) "  " parent))))

(fn select-directory [dirs]
  (local pickers (require :config.pickers))
  (local (preview close-preview) (pickers.path_preview))
  (vim.ui.select dirs {:kind :zoxide :prompt pickers.PROMPTS.zoxide
                       :format_item label :preview_item preview}
    (fn [dir]
      (close-preview)
      (when dir (cd dir)))))

(fn pick []
  (if (not (available?)) (missing)
      (let [dirs (query ["--list"])]
        (if dirs (select-directory dirs)
            (vim.notify "zoxide: no recent directories" vim.log.levels.WARN)))))

(defcommand Z
  "Jump to a recent directory (zoxide)"
  [words {:nargs "*"}]
  (if (= 0 (length words)) (pick) (jump words)))

(fn setup []
  (Z.setup)
  (augroup :config.zoxide
    (autocmd :VimEnter {} [] (start-in-top))
    (autocmd :DirChanged {:when (available?)} []
      (vim.fn.system [:zoxide :add vim.v.event.cwd]))))

{: setup : pick : jump : top :start_in_top start-in-top}
