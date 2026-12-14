;; Copy or open a link to the current file and lines at a specific commit.
(import-macros {: command!} :fnl.config.macros)
(local levels vim.log.levels)

(local hosts
  [{:name :GitHub :match "github%.com"
    :path_format "%s/blob/%s/%s" :range_format "#L%d-L%d"}
   {:name :GitLab :match "gitlab%.com"
    :path_format "%s/-/blob/%s/%s" :range_format "#L%d-%d"}
   {:name :Codeberg :match "codeberg%.org"
    :path_format "%s/src/commit/%s/%s" :range_format "#L%d-L%d"}])

(fn find-host [host]
  "Return the first host whose Lua pattern matches the remote hostname."
  (: (vim.iter hosts) :find #(host:find $1.match)))

(fn parse-remote [url]
  "Extract the host and repository path from an scp-style remote or URL."
  (local remote (string.gsub (vim.trim url) "%.git$" ""))
  (case (remote:match "^[^@/]+@([^:/]+):(.+)$")
    (host path) {: host : path}
    _ (case (remote:match "^%w+://([^/]+)/(.+)$")
        (authority path)
        {:host (-> authority (string.gsub "^.*@" "") (string.gsub ":%d+$" ""))
         : path})))

(fn encode-path [path]
  "Percent-encode individual filename bytes while preserving directory separators."
  (local encoded (path:gsub "[^%w%-_./]" #(string.format "%%%02X" (string.byte $1))))
  encoded)

(fn anchor [spec range]
  "Format a single line or either direction of a selection for this host."
  (if (not range) ""
      (let [[a b] range]
        (if (= a b) (string.format "#L%d" a)
            (string.format spec.range_format (math.min a b) (math.max a b))))))

(fn build [url opts]
  "Build a repository URL or a commit-pinned file link. Return nil and a message on failure."
  (local {: path : commit : range} (or opts {}))
  (local remote (parse-remote url))
  (local spec (and remote (find-host remote.host)))
  (if (not remote) (values nil (.. "cannot parse git remote: " url))
      (not spec) (values nil (.. "unsupported git host: " remote.host))
      (let [base (.. "https://" remote.host "/" remote.path)]
        (if (not path) base
            (not commit) (values nil "no commit to pin the link to")
            (.. (string.format spec.path_format base commit (encode-path path))
                (anchor spec range))))))

(fn remote-url [root]
  "Return the origin URL when configured."
  (local git (require :config.git))
  (local url (git.origin root))
  (when (not= url "") url))

(fn head-commit [root]
  "Return the commit to link to, or nil for an unborn branch."
  (local git (require :config.git))
  (local sha (git.head root))
  (when (not= sha "") sha))

(fn dirty? [root path]
  "Check whether the linked file has changes missing from the pinned commit."
  (local git (require :config.git))
  (git.dirty root path))

(fn current-range [leave-visual?]
  "Read selection endpoints or the cursor line. Optionally leave Visual mode afterward."
  (local mode (vim.fn.mode))
  (local cursor (vim.fn.line "."))
  (if (or (= mode "v") (= mode "V") (= mode (vim.keycode "<C-v>")))
      (let [start (vim.fn.line :v)]
        (when leave-visual?
          (vim.api.nvim_feedkeys (vim.keycode "<Esc>") :n false))
        [start cursor])
      [cursor cursor]))

(fn get [range]
  "Return the current file's permalink and dirty flag, or nil and a diagnostic."
  (local file (vim.api.nvim_buf_get_name 0))
  (local root (and (not= file "") (vim.fs.root file ".git")))
  (local remote (and root (remote-url root)))
  (if (= file "") (values nil "buffer has no file")
      (not root) (values nil "not in a git repository")
      (not remote) (values nil "no 'origin' remote")
      (let [path (vim.fs.relpath root file)]
        (case (build remote {: path :commit (head-commit root) : range})
          (nil err) (values nil err)
          url {: url :dirty (and (not= path nil) (dirty? root path))}))))

(fn share [range verb action]
  "Run the action on a link and warn about local edits only after success."
  (local (link err) (get (or range (current-range true))))
  (if (not link) (vim.notify (or err "no permalink") levels.ERROR)
      (let [(_ failure) (action link.url)]
        (if failure (vim.notify failure levels.ERROR)
            link.dirty (vim.notify (.. verb " permalink to the last commit — file has uncommitted changes: "
                                       link.url) levels.WARN)
            (vim.notify (.. verb " permalink: " link.url))))))

(fn copy [range]
  "Copy a permalink for the given lines, selection or cursor to the system clipboard."
  (share range :copied #(vim.fn.setreg "+" $1)))

(fn open [range]
  "Open the permalink for the given lines, selection or cursor in the browser."
  (share range :opening vim.ui.open))

(fn setup []
  "Register :Permalink with optional line ranges and action completion."
  (command! :Permalink "Copy (or open) a commit-pinned link to the current file lines"
            (fn [{: args : line1 : line2}]
              ((if (= args :open) open copy) [line1 line2]))
            {:range true :nargs "?" :complete (fn [] [:copy :open])}))

{: hosts :find_host find-host :parse_remote parse-remote : anchor : build
 :remote_url remote-url :head_commit head-commit :dirty dirty?
 :current_range current-range : get : copy : open : setup}
