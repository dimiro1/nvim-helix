;; Fetch the exact commits needed to build a pull request's review diff.
(import-macros {: async-fn} :fnl.config.macros)
(local git (require :config.git))

(async-fn fetch-snapshot [root snapshot]
  "Fetch the pinned head and base commits before computing their merge base."
  (let [head snapshot.head_sha
        base snapshot.base_sha]
    (git.run root :fetch "--no-tags" "--no-write-fetch-head" :origin head base)
    (git.run root :merge-base base head)))

(fn release [data root head]
  "Remove a pinned head only when no remaining review uses it."
  (local used (accumulate [found false _ other (pairs data.reviews)]
                (or found (= other.head_sha head))))
  (local ref (.. "refs/nvim-review/" head))
  (when (and (not used) (= (git.sync root :rev-parse "--verify" ref) head))
    (git.sync root :update-ref "-d" ref head)))

(fn resolve-origin [root]
  "Keep the original lookup entry point without loading GitHub during local cleanup."
  ((. (require :config.github) :resolve_origin) root))

(fn command [...]
  "Forward legacy command calls to the shared async helper."
  ((. (require :config.async) :command) ...))

{:fetch_snapshot fetch-snapshot : release
 :resolve_origin resolve-origin : command :run git.run :raw git.raw :sync git.sync}
