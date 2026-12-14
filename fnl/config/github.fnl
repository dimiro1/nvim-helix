;; Resolve the origin repository and run REST and GraphQL requests through gh.
(import-macros {: async-fn} :fnl.config.macros)
(local async (require :config.async))

(fn decode [raw]
  "Decode a GitHub JSON response and report malformed output at the CLI boundary."
  (local (ok value) (pcall vim.json.decode raw {:luanil {:object true :array true}}))
  (when (or (not ok) (not= :table (type value))) (error "invalid JSON response" 0))
  value)

(async-fn resolve-origin [root]
  "Fetch metadata for origin even if gh defaults to the fork's upstream."
  (local git (require :config.git))
  (local remote (git.origin root git.run))
  (local repo (async.checked [:gh :repo :view remote "--json" "nameWithOwner,url"]
                             {:cwd root :text true}))
  repo.stdout)

(fn repository [root]
  "Resolve the GitHub host and owner/repository name inside a running task."
  (local repo (decode (vim.async.await (resolve-origin root))))
  (local host (and (= :string (type repo.url)) (repo.url:match "^https?://([^/]+)")))
  (when (not (and host (= :string (type repo.nameWithOwner))
                  (repo.nameWithOwner:match "^[%w_.-]+/[%w_.-]+$")))
    (error "invalid GitHub repository response" 0))
  {: host :name repo.nameWithOwner})

(fn api [repo endpoint root ...]
  "Request a repository-relative REST endpoint, forwarding extra gh arguments unchanged."
  (decode (async.command [:gh :api "--hostname" repo.host
                          "-H" "Accept: application/vnd.github+json" "-H" "X-GitHub-Api-Version: 2026-03-10"
                          (.. "repos/" repo.name "/" endpoint) ...] root)))

(fn graphql [repo root query variables]
  "Send a GraphQL query with string variables and reject partial responses containing errors."
  (local argv [:gh :api "--hostname" repo.host :graphql "-f" (.. "query=" query)])
  (each [key value (pairs variables)]
    (vim.list_extend argv ["-f" (.. key "=" value)]))
  (local page (decode (async.command argv root)))
  (when page.errors (error "GitHub GraphQL returned errors" 0))
  page.data)

{:resolve_origin resolve-origin : repository : api : graphql}
