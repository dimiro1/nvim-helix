;; Configure jdtls so definitions inside JARs open as readable source.
(import-macros {: augroup} :fnl.config.macros)
(local api vim.api)
(local name :jdtls)
(local server
  {:cmd [name]
   :filetypes [:java]
   :root_markers ["settings.gradle" "settings.gradle.kts" "build.gradle" "build.gradle.kts"
                  "pom.xml" "mvnw" "gradlew" ".git"]
   ;; Advertise the jdt:// reader so definitions inside jars are reachable.
   :init_options {:extendedClientCapabilities {:classFileContentsSupport true}}})

(fn class-contents [client uri buf]
  "Ask the Java server for source or decompiled text using its class-file extension."
  (local reply (client:request_sync :java/classFileContents {: uri} 5000 buf))
  (or (and reply reply.result) ""))

(fn open-jdt-class [buf uri]
  "Fill a read-only jdt:// buffer and attach the server for further navigation."
  (local client (. (vim.lsp.get_clients {: name}) 1))
  (when client
    (local lines (vim.split (class-contents client uri buf) "\n" {:plain true}))
    (local opts (. vim.bo buf))
    (set opts.modifiable true)
    (api.nvim_buf_set_lines buf 0 -1 false lines)
    (set opts.filetype :java)
    (set opts.modifiable false)
    (set opts.modified false)
    (vim.lsp.buf_attach_client buf client.id)))

(fn setup []
  "Read class files from JDK and dependency jars through the Java server."
  (augroup :config.lsp.java
    (autocmd :BufReadCmd {:pattern "jdt://*"} [ev]
      (open-jdt-class ev.buf ev.match))))

(fn teardown []
  "Release the class reader when Java leaves the server selection."
  (when (= 1 (vim.fn.exists "#config.lsp.java"))
    (api.nvim_del_augroup_by_name :config.lsp.java)))

{: name : server : setup : teardown :open_jdt_class open-jdt-class
 :legacy {:open_jdt_class open-jdt-class}}
