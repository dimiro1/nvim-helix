(import-macros {: defasync} :fnl.config.macros)
(local await-system (. (require :config.async) :checked))

(defasync resolve-origin [root]
  "Resolve GitHub metadata for origin even if gh defaults to the fork's upstream."
  (let [opts {:cwd root :text true}
        remote (await-system [:git :remote :get-url :origin] opts)
        repo (await-system [:gh :repo :view (vim.trim remote.stdout)
                            "--json" "nameWithOwner,url"] opts)]
    repo.stdout))

(defasync fetch-snapshot [root snapshot]
  "Fetch the pinned head and base commits before computing their merge base."
  (let [opts {:cwd root :text true}
        head snapshot.head_sha
        base snapshot.base_sha]
    (await-system [:git :fetch "--no-tags" "--no-write-fetch-head" :origin head base] opts)
    (local merge (await-system [:git :merge-base base head] opts))
    (vim.trim merge.stdout)))

(fn command [argv cwd]
  "Yield while the process runs and return trimmed stdout on success."
  (let [out (await-system argv {: cwd :text true})]
    (vim.trim (or out.stdout ""))))

(fn run [root ...]
  "Run Git asynchronously in the given worktree."
  (command [:git "-C" root ...]))

(fn raw [root env ...]
  "Run Git synchronously with a custom environment, preserving NUL-delimited paths."
  (local out (: (vim.system [:git "-C" root ...] {: env}) :wait))
  (if (= out.code 0)
      (or out.stdout "")
      (let [err (vim.trim (or out.stderr ""))]
        (values nil (if (not= err "") err (.. "git " (select 1 ...) " failed"))))))

(fn sync [root ...]
  "Return trimmed output or a Git error without yielding during a refresh."
  (local (out err) (raw root nil ...))
  (values (and out (vim.trim out)) err))

(fn release [data root head]
  "Remove a pinned head only when no remaining review uses it."
  (local used (accumulate [found false _ other (pairs data.reviews)]
                (or found (= other.head_sha head))))
  (local ref (.. "refs/nvim-review/" head))
  (when (and (not used) (= (sync root :rev-parse "--verify" ref) head))
    (sync root :update-ref "-d" ref head)))

{:resolve_origin resolve-origin :fetch_snapshot fetch-snapshot
 : command : run : raw : sync : release}
