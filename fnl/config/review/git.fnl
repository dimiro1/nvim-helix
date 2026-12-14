(import-macros {: defasync} :fnl.config.macros)
(local git (require :config.git))
(local await-system (. (require :config.async) :checked))

(defasync resolve-origin [root]
  "Resolve GitHub metadata for origin even if gh defaults to the fork's upstream."
  (let [opts {:cwd root :text true}
        remote (git.origin root git.run)
        repo (await-system [:gh :repo :view remote
                            "--json" "nameWithOwner,url"] opts)]
    repo.stdout))

(defasync fetch-snapshot [root snapshot]
  "Fetch the pinned head and base commits before computing their merge base."
  (let [head snapshot.head_sha
        base snapshot.base_sha]
    (git.run root :fetch "--no-tags" "--no-write-fetch-head" :origin head base)
    (git.run root :merge-base base head)))

(fn command [argv cwd]
  "Yield while the process runs and return trimmed stdout on success."
  (let [out (await-system argv {: cwd :text true})]
    (vim.trim (or out.stdout ""))))

(fn release [data root head]
  "Remove a pinned head only when no remaining review uses it."
  (local used (accumulate [found false _ other (pairs data.reviews)]
                (or found (= other.head_sha head))))
  (local ref (.. "refs/nvim-review/" head))
  (when (and (not used) (= (git.sync root :rev-parse "--verify" ref) head))
    (git.sync root :update-ref "-d" ref head)))

{:resolve_origin resolve-origin :fetch_snapshot fetch-snapshot
 : command :run git.run :raw git.raw :sync git.sync : release}
