;; Preview command help and put the selection on the command line for editing.
(local ui (require :config.picker_ui))
(local api vim.api)
(local help-cache {})
(var index nil)

(fn extract-help [lines tag]
  "Read up to 25 lines from a help anchor, stopping at a section rule or a double blank."
  (local anchor (.. "*" tag "*"))
  (local out [])
  (var found? false)
  (var done? false)
  (each [_ line (ipairs lines) :until (or done? (>= (length out) 25))]
    (when (or found? (line:find anchor 1 true))
      (set found? true)
      (local text (-> line (string.gsub "%*[^*%s]-%*" "") (string.gsub "%s+$" "")))
      (local last (. out (length out)))
      (if (= text "")
          (if (= last "") (set done? true)
              last (table.insert out ""))
          (and last (text:match "^[%-=][%-=][%-=]")) (set done? true)
          (table.insert out text))))
  (when (= "" (. out (length out))) (table.remove out))
  (when (> (length out) 0) out))

(fn tag-index []
  "Index help files once, giving the first tag on the runtime path precedence."
  (when (not index)
    (local files {})
    (each [_ path (ipairs (api.nvim_get_runtime_file "doc/tags" true))]
      (local dir (vim.fn.fnamemodify path ":h"))
      (each [_ line (ipairs (vim.fn.readfile path))]
        (local (tag file) (line:match "^([^\t]+)\t([^\t]+)\t"))
        (when (and tag (not (. files tag)))
          (tset files tag (vim.fs.joinpath dir file)))))
    (set index files))
  index)

(fn help-text [name]
  "Look up a command's help entry on demand and cache both hits and misses."
  (when (= nil (. help-cache name))
    (local tag (.. ":" name))
    (local file (. (tag-index) tag))
    (local lines (when file
                   (case (pcall vim.fn.readfile file)
                     (true content) (extract-help content tag))))
    (tset help-cache name (or lines false)))
  (or (. help-cache name) nil))

(fn docs [name definition]
  "Prefer help text, falling back to the command description or definition."
  (or (help-text name) (and definition (vim.split definition "\n")) []))

(fn normalize [dicts names]
  "Combine command dictionaries and completion results, keeping the first definition."
  (local seen {})
  (local items [])
  (fn add [name definition]
    "Add a named command once, preserving its description for the preview."
    (when (and (not= name "") (not (. seen name)))
      (tset seen name true)
      (table.insert items {:kind :command : name :cmd_name name : definition})))
  (each [_ dict (ipairs (or dicts []))]
    (each [name spec (pairs dict)]
      (when (= :table (type spec))
        (add name (if (and spec.desc (not= spec.desc "")) spec.desc spec.definition)))))
  (each [_ name (ipairs (or names []))] (add name nil))
  items)

(fn list []
  "Collect user commands, buffer-local commands and built-in command names."
  (normalize [(api.nvim_get_commands {}) (api.nvim_buf_get_commands 0 {})]
             (vim.fn.getcompletion "" :command)))

(fn prefill [name]
  "Put the command on the command line so the user can supply arguments before running it."
  (vim.cmd :stopinsert)
  (vim.fn.feedkeys (.. ":" name) :nt))

(local palette {: list : prefill : docs :normalize normalize
                :extract_help extract-help :help_text help-text})

(fn pick []
  "Preview sorted commands and prefill the command line only when one is selected."
  (local items (palette.list))
  (table.sort items #(< $1.name $2.name))
  (local (preview close-preview)
    (ui.preview_buffer (fn [{: name : definition}] (values (docs name definition) :help))))
  (vim.ui.select items
    {:kind :command :prompt ui.PROMPTS.command_palette
     :format_item #(. $1 :name) :preview_item preview}
    (fn [item]
      (close-preview)
      (when item (palette.prefill item.name)))))

(doto palette (tset :pick pick))
