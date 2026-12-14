;; Stop a review with a user-facing error, preserving a successful result.
(fn check [ok message]
  "Return a truthy value or stop the review with the supplied message."
  (when (not ok) (error message 0))
  ok)

check
