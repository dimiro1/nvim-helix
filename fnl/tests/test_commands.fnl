;; Check command discovery, help previews and command-line insertion.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local commands (require :config.commands))
(local T (test.new_set))
(local {: eq : eventually} (dofile "tests/helpers/expect.lua"))

(deftest T "extract_help takes the prose after an anchor-only line"
  (local lines ["                    *:restart*"
                ":restart [+cmd] [command]" "Restarts Nvim. See also |ZR|."
                "" "" "A later paragraph that should not appear."])
  (eq (commands.extract_help lines ":restart")
      [":restart [+cmd] [command]" "Restarts Nvim. See also |ZR|."]))

(deftest T "extract_help skips stacked tag/error lines before the prose"
  (local lines ["                    *:w* *:write*"
                "                    *E502* *E503*"
                ":w[rite] [++opt]  Write the whole buffer." ""])
  (eq (commands.extract_help lines ":write") [":w[rite] [++opt]  Write the whole buffer."]))

(deftest T "extract_help keeps content sharing the anchor line, strips the tags"
  (local lines [":[N]sp[lit] [++opt]\t\t\t*:sp* *:split*" "Split current window in two." ""])
  (eq (commands.extract_help lines ":split") [":[N]sp[lit] [++opt]" "Split current window in two."]))

(deftest T "extract_help returns nil when the tag is absent"
  (eq (commands.extract_help ["nothing here"] ":nope") nil))

(deftest T "extract_help stops at a section rule"
  (local lines ["                    *:restart*" ":restart" "Restarts Nvim."
                "" (string.rep "-" 78) "A new section heading"])
  (eq (commands.extract_help lines ":restart") [":restart" "Restarts Nvim."]))

(deftest T "extract_help preserves a paragraph break and caps long entries at 25 lines"
  (local lines ["*:Demo*" "First paragraph" ""])
  (for [n 1 50] (table.insert lines (.. "Line " n)))
  (local result (assert (commands.extract_help lines ":Demo")))
  (eq (length result) 25)
  (eq (. result 2) "")
  (eq (. result 25) "Line 23"))

(deftest T "normalize keeps a defined command over a bare built-in of the same name"
  (local rows (commands.normalize [{:Z {:definition "jump to dir"}}] [:Z :edit]))
  (eq (icollect [_ row (ipairs rows)] [row.cmd_name (or row.definition false)])
      [[:Z "jump to dir"] [:edit false]]))

(local (live child) (dofile "tests/helpers/editor.lua"))
(tset T "in a live editor" live)

(deftest live "config.commands is wired"
  (fn missing []
    "Report any entry points missing from the configured editor."
    (local palette (require :config.commands))
    (local names [:extract_help :help_text :docs :normalize :list :pick :prefill])
    (icollect [_ name (ipairs names)] (when (not= :function (type (. palette name))) name)))
  (eq (child.lua_func missing) []))

(deftest live "the command palette reads its prompt from the shared standard"
  (fn prompt []
    "Capture the prompt passed to the native menu and cancel it."
    (var label nil)
    (set vim.ui.select (fn [_ opts choose] (set label opts.prompt) (choose nil)))
    ((. (require :config.commands) :pick))
    label)
  (eq (child.lua_func prompt) (child.lua_func #(. (require :config.pickers) :PROMPTS :command_palette))))

(fn preview [accept?]
  "Preview two unsorted commands in the child, then select the second row or cancel."
  (local palette (require :config.commands))
  (local result {})
  (set palette.list
    (fn [] [{:name :TestZulu :definition "Zulu body"} {:name :TestAlpha :definition "Alpha body"}]))
  (set palette.prefill
    (fn [name]
      (assert accept? "Command prefilled on cancel")
      (set result.chosen name)))
  (set vim.ui.select
    (fn [[first second] opts choose]
      (set result.displayed (opts.format_item first))
      (local buf (. (opts.preview_item first) :buf))
      (set result.text (vim.api.nvim_buf_get_lines buf 0 -1 false))
      (assert (= buf (. (opts.preview_item second) :buf)))
      (assert (= (. vim.bo buf :filetype) :help))
      (assert (= (. (vim.api.nvim_buf_get_lines buf 0 1 false) 1) "Zulu body"))
      (choose (when accept? second))
      (set result.closed (not (vim.api.nvim_buf_is_valid buf)))))
  (palette.pick)
  result)

(deftest live "the command palette previews help and prefills the chosen command"
  (eq (child.lua_func preview true)
      {:displayed :TestAlpha :text ["Alpha body"] :chosen :TestZulu :closed true}))

(deftest live "cancelling the command palette cleans up its preview and preserves the cmdline"
  (local result (child.lua_func preview false))
  (eq result.closed true)
  (eq result.chosen nil)
  (eq (child.fn.getcmdline) ""))

(fn visible-preview? [text]
  "Check whether a help window shows the command description."
  (: (vim.iter (vim.api.nvim_tabpage_list_wins 0)) :any
     (fn [win]
       (local buf (vim.api.nvim_win_get_buf win))
       (and (= (. vim.bo buf :filetype) :help)
            (= (. (vim.api.nvim_buf_get_lines buf 0 1 false) 1) text)))))

(deftest live "Space ? displays a command preview and accepts the choice"
  (set child.o.columns 120)
  (set child.o.lines 35)
  (local item {:name :TestPalettePreview :definition "Preview integration fixture"})
  (child.lua_func (fn [entry] (tset (require :config.commands) :list (fn [] [entry]))) item)
  (child.type_keys "<Space>?")
  (eventually #(child.lua_func visible-preview? item.definition) true)
  (child.type_keys "<CR>")
  (eventually child.fn.getcmdline item.name)
  (eq (child.fn.mode) :c))

(fn docs [name definition]
  "Read the child editor's help entry or fallback text for a command."
  (child.lua_func (fn [cmd fallback] ((. (require :config.commands) :docs) cmd fallback))
                  name definition))

(deftest live "docs resolves a real built-in command via :help"
  (local text (string.lower (table.concat (docs :split) "\n")))
  (assert (text:find "split" 1 true)))

(deftest live "both guides open in help and their links reach the documented sections"
  (fn check-guide [guide]
    "Follow every local link in the guide and check the destination tag."
    (vim.cmd.help guide)
    (assert (and (= vim.bo.filetype :help) (= (vim.fn.expand "%:t") (.. guide ".txt"))))
    (local text (table.concat (vim.api.nvim_buf_get_lines 0 0 -1 false) "\n"))
    (each [link (text:gmatch "|([^|%s]+)|")]
      (vim.cmd.help link)
      (assert (: (vim.api.nvim_get_current_line) :find (.. "*" link "*") 1 true) link)))
  (child.lua_func check-guide :config-guide)
  (child.lua_func check-guide :config-fennel))

(deftest live "the palette previews only the selected review entry"
  (local done (table.concat (docs :ReviewDone) "\n"))
  (assert (done:find "will be lost" 1 true))
  (assert (done:find "Space W" 1 true))
  (eq (done:find "ReviewStack" 1 true) nil)
  (assert (string.find (table.concat (docs :ReviewApprove) "\n") "sends an approval" 1 true)))

(deftest live "docs falls back to the definition, then to empty"
  (eq (docs :NoHelpTagCmdXyz "my definition") ["my definition"])
  (eq (docs :NoHelpTagCmdXyz) []))

(deftest live "prefill puts the command on the cmdline without running it"
  (child.lua_func #((. (require :config.commands) :prefill) :echo))
  (eq (child.fn.mode) :c)
  (eq (child.fn.getcmdline) :echo))

(fn command [name]
  "Find a command in the child editor's live palette."
  (child.lua_func
    (fn [target]
      (local palette (require :config.commands))
      (: (vim.iter (palette.list)) :find #(= $1.cmd_name target)))
    name))

(deftest live "the command palette previews the Fennel command docstring"
  (local item (command :KillPort))
  (eq (docs item.name item.definition) ["Kill the process listening on a TCP port"]))

(deftest live "list picks up registered user commands"
  (child.api.nvim_create_user_command :CommandsProbe "" {})
  (eq (. (command :CommandsProbe) :name) :CommandsProbe))

T
