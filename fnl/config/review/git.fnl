;; Fetch the exact commits needed to build a pull request's review diff.
(import-macros {: async-fn} :fnl.config.macros)
(local git (require :config.git))
(local github (require :config.github))
(local async (require :config.async))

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

{:fetch_snapshot fetch-snapshot : release
 :resolve_origin github.resolve_origin :command async.command :run git.run :raw git.raw :sync git.sync}
