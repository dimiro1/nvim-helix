;; Share prompts and scratch previews without loading the picker registry.
(local api vim.api)

(local prompts
  {:files "Files> " :files_cwd "Files (cwd)> " :buffers "Buffers> " :jumps "Jumps> "
   :changed_files "Changed files> " :document_symbols "Symbols> "
   :workspace_symbols "Workspace symbols> " :diagnostics_buffer "Diagnostics> "
   :diagnostics_workspace "Workspace diagnostics> " :global_search "Search> "
   :command_palette "Commands> " :definitions "Definitions> "
   :type_definitions "Type definitions> " :implementations "Implementations> "
   :references "References> " :zoxide "Zoxide> " :worktrees "Worktrees> "})

(fn path-contents [path]
  "Read directory entries or a text file up to 10 MiB. Skip missing and binary files."
  (local stat (vim.uv.fs_stat path))
  (if (not stat) nil
      (= stat.type :directory)
      (case (pcall vim.fn.readdir path)
        (true names) (vim.tbl_map vim.fn.strtrans names))
      (and (= stat.type :file) (<= stat.size (* 10 1024 1024)))
      (case (pcall vim.fn.readfile path)
        ;; readfile represents embedded NUL bytes as newlines within a line.
        (true lines) (when (not (: (vim.iter lines) :any #(string.find $1 "\n" 1 true)))
                       (values lines (vim.filetype.match {:filename path}))))))

(fn preview-buffer [contents]
  "Return a preview callback and a cleanup function sharing one scratch buffer per picker."
  (var buf nil)
  (fn preview [item]
    "Show the item's lines and reset highlighting when the filetype changes."
    (local (lines ft) (contents item))
    (if (not lines) {}
        (let [filetype (or ft "")]
          (when (not (and buf (api.nvim_buf_is_loaded buf)))
            (set buf (api.nvim_create_buf false true))
            (tset vim.bo buf :bufhidden :wipe))
          (api.nvim_buf_set_lines buf 0 -1 false lines)
          (when (not= (. vim.bo buf :filetype) filetype)
            (vim.treesitter.stop buf)
            (tset vim.bo buf :syntax "")
            (tset vim.bo buf :filetype filetype))
          {: buf})))
  (fn close []
    "Release the scratch buffer even if the picker only copied its contents."
    (when (and buf (api.nvim_buf_is_valid buf))
      (api.nvim_buf_delete buf {:force true}))
    (set buf nil))
  (values preview close))

(fn select-with-preview [items {: kind : prompt : format_item : contents} accept]
  "Own one scratch preview per menu and release it before the chosen action runs."
  (local (preview close) (preview-buffer contents))
  (local opts {: kind : prompt : format_item :preview_item preview})
  (fn choose [item index]
    "Close on cancellation too. A selection may immediately open the next menu."
    (close)
    (when (not= item nil) (accept item index)))
  (local (ok err) (pcall vim.ui.select items opts choose))
  (when (not ok)
    (close)
    (error err 0)))

{:PROMPTS prompts :select_with_preview select-with-preview :path_contents path-contents
 :preview_buffer preview-buffer :path_preview #(preview-buffer path-contents)}
