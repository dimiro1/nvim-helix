;; Run the selected CLI and deliver streamed notes as they arrive.
(local stream (require :config.annotate.stream))
(local log (require :config.annotate.log))

(fn exit-error [name out]
  "Prefer the last line of stderr when the model process fails."
  (if (not= out.code 0)
      (or (string.match (vim.trim (or out.stderr "")) "[^\n]+$")
          (string.format "%s exited with code %d" name out.code))
      (not= out.signal 0) (string.format "%s killed by signal %d" name out.signal)))

(fn reader [backend on-note on-exit]
  "Split backend events and model text independently. Only accepted notes count as a result."
  (local events (stream.splitter))
  (local notes (stream.splitter))
  (var problem nil)
  (var done? false)
  (var received? false)
  (var skipped 0)

  (fn consume [text]
    "Ignore blank lines and fences, counting malformed or unplaceable notes."
    (each [_ line (ipairs (notes text))]
      (case (stream.parse_note line)
        (nil :malformed) (set skipped (+ skipped 1))
        (nil _) nil
        note (if (on-note note) (set received? true)
                 (set skipped (+ skipped 1))))))

  (fn feed [chunk]
    "Route text, errors and terminal events from one chunk of stdout."
    (each [_ line (ipairs (events chunk))]
      (case (or ((. stream.backends backend :parse) line) {})
        {:error message} (set problem message)
        {:done true} (set done? true)
        {: text} (consume text))))

  (fn finish [out]
    "Flush both partial lines before deciding whether to keep the streamed notes."
    (feed "\n")
    (consume "\n")
    (on-exit (or problem (exit-error backend out)
                 (when (not done?) (.. backend " exited without a result"))
                 (when (not received?) (.. backend " returned no valid annotations")))
             skipped))
  (values feed finish))

(fn cleanup [dir]
  "Remove an isolated working directory only if empty and log unexpected failures."
  (local (ok _ code) (vim.uv.fs_rmdir dir))
  (when (and (not ok) (not= code :ENOENT))
    (log.warn "could not remove annotation working directory" {: code}))
  nil)

(fn start [{: backend : model : prompt : root : input} on-note on-exit]
  "Launch one CLI and deliver its callbacks on the main loop. Return a process or a launch error."
  (local spec (. stream.backends backend))
  (local argv (spec.argv model prompt))
  (local (cwd err) (if spec.isolated
                       (vim.uv.fs_mkdtemp (.. (vim.fn.tempname) "-annotate-XXXXXX"))
                       (values root nil)))
  (if (not cwd) (values nil (.. "could not create Codex working directory: " (tostring err)))
      (let [(feed finish) (reader backend on-note on-exit)
            release (fn [] (when spec.isolated (cleanup cwd)))
            opts {: cwd :stdin input :text true
                  :stdout (fn [_ data] (when data (vim.schedule #(feed data))))}
            (ok proc) (pcall vim.system argv opts
                        (fn [out]
                          (release)
                          (vim.schedule #(finish out))))]
        (if ok proc
            (do (release) (values nil (tostring proc)))))))

{: start}
