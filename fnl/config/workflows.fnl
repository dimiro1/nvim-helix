;; Run directory scans and port lookups separately from their interactive UIs.
(import-macros {: async-fn} :fnl.config.macros)
(local await-system (. (require :config.async) :checked))

(async-fn directory-entries [root]
  "List unique directories using NUL-delimited paths so filenames may contain newlines."
  (let [files (await-system [:rg "--files" "--hidden" "-g" "!.git" "-0"] {:cwd root} 1)
        dirs {}]
    (each [path (vim.gsplit files.stdout "\0" {:plain true :trimempty true})]
      (tset dirs (vim.fs.dirname path) true))
    (doto (vim.tbl_keys dirs) (table.sort))))

(async-fn listeners [port parse-pids]
  "Resolve each listening PID once, using ? if the process exits before ps runs."
  (let [sockets (await-system [:lsof "-nP" (.. "-iTCP:" port) "-sTCP:LISTEN" "-t"] {} 1)
        pids (parse-pids (vim.split sockets.stdout "\n"))]
    (icollect [_ pid (ipairs pids)]
      (let [proc (await-system [:ps "-p" (tostring pid) "-o" "comm="] {} 1)
            name (proc.stdout:gsub "%s+$" "")]
        {: pid :name (if (= name "") "?" (vim.fs.basename name))}))))

{:directory_entries directory-entries : listeners}
