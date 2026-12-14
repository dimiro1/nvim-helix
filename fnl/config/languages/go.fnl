;; Register gopls without loading Go's buffer commands and save hooks.
(fn buffer-action [key]
  "Keep the original Lua entry points available to callers outside the ftplugin."
  (fn [...] ((. (require :config.go) key) ...)))

(local format (buffer-action :format))

{:name :gopls
 :server {:cmd [:gopls]
          :filetypes [:go :gomod :gowork :gotmpl]
          :root_markers ["go.work" "go.mod" ".git"]}
 :legacy {:go_format format}
 : format
 :setup_format (buffer-action :setup_format)
 :toggle_format (buffer-action :toggle_format)
 :alternate_path (buffer-action :alternate_path)
 :alternate (buffer-action :alternate)
 :attach (buffer-action :attach)
 :undo (buffer-action :undo)}
