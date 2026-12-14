;; Preserve the original Lua task entry points without loading unrelated features.
{:directory_entries (fn [root] ((. (require :config.explorer) :directory_entries) root))
 :listeners (fn [port parser] ((. (require :config.processes) :processes_on_port) port parser))}
