;; Check floating terminal reuse and how terminal buffers handle keys.
(local (T child) (dofile "tests/helpers/editor.lua"))
(local eq (. (require :mini.test) :expect :equality))

(fn toggle []
  "Toggle the child editor's terminal and return its buffer and window handles."
  (child.lua_func
    (fn []
      (local term (require :config.terminal))
      (term.toggle)
      term.state)))

(tset T "repeated setup leaves one TermOpen hook and keeps the floating terminal"
  (fn []
    (local first (toggle))
    (local result
      (child.lua_func
        (fn []
          (local term (require :config.terminal))
          (term.setup)
          (term.setup)
          (local hooks (vim.api.nvim_get_autocmds {:group :config.terminal :event :TermOpen}))
          {:hooks (length hooks) :state term.state})))
    (eq result.hooks 1)
    (eq result.state first)
    (eq (child.api.nvim_win_get_buf first.win) first.buf)))

(tset T "Ctrl-o in a terminal goes to the program, not the jumplist"
  (fn []
    (child.cmd (.. "edit " (child.fn.fnameescape (child.fn.tempname))))
    (local file (child.api.nvim_get_current_buf))
    (child.cmd "enew")
    (child.fn.jobstart [:cat] {:term true})
    (local term (child.api.nvim_get_current_buf))
    (child.cmd "stopinsert")
    (child.api.nvim_feedkeys (vim.keycode "<C-o>") "x" false)
    (fn echoed? [buf]
      "Wait for the tty to echo the Ctrl-o byte sent to cat."
      (vim.wait 2000
        (fn []
          (local lines (vim.api.nvim_buf_get_lines buf 0 -1 false))
          (not= nil (string.find (table.concat lines "\n") "^O" 1 true)))))
    (eq (child.lua_func echoed? term) true)
    (eq (child.api.nvim_get_current_buf) term)
    (eq (not= term file) true)
    (eq (. (child.api.nvim_get_mode) :mode) :t)))

(fn mapped? []
  "Check for the buffer-local Ctrl-o mapping in the active window."
  (child.lua_func #(= 1 (. (vim.fn.maparg "<C-o>" :n false true) :buffer))))

(tset T "every terminal gets the Ctrl-o mapping, other buffers keep the jumplist"
  (fn []
    (child.cmd "terminal")
    (eq (mapped?) true)
    (toggle)
    (eq (mapped?) true)
    (toggle)
    (child.cmd "enew")
    (eq (mapped?) false)
    (eq (child.fn.maparg "<C-o>" :n) "")))

(tset T "toggle opens a floating terminal"
  (fn []
    (local {: win : buf} (toggle))
    (eq (child.api.nvim_win_is_valid win) true)
    (eq (. (child.api.nvim_win_get_config win) :relative) :editor)
    (eq (child.api.nvim_get_option_value :buftype {: buf}) :terminal)))

(tset T "toggle closes and reopens the same terminal"
  (fn []
    (local first (toggle))
    (eq (. (toggle) :win) nil)
    (eq (. (toggle) :buf) first.buf)))

T
