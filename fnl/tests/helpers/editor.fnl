;; Give each test suite its own child editor through a fresh dofile call.
(local test (require :mini.test))
(local child (test.new_child_neovim))

(fn restart []
  "Boot the real configuration in a fresh child editor before each case."
  (child.restart ["-u" "init.lua"]))

(local suite (test.new_set {:hooks {:pre_case restart :post_once child.stop}}))
(values suite child)
