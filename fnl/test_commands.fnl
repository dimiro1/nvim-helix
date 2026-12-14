;; Verify command arguments, prompts and async callbacks in a mock editor.
(import-macros {: command! : defcommand} :fnl.config.macros)
(local fennel (require :fennel))

;; Test the expansion with a recording editor. The live suite exercises
;; KillPort with a real Neovim command, async task and TCP listener.
(local commands {})
(local errors [])
(local vim
  {:api {:nvim_create_user_command
         (fn [name callback opts] (tset commands name {: callback : opts}))
         :nvim_buf_create_user_command
         (fn [buf name callback opts] (tset commands name {: buf : callback : opts}))}
   :log {:levels {:ERROR 4}}
   :notify (fn [message level] (assert (= level 4)) (table.insert errors message))})

(var calls 0)
(defcommand Example "Count calls" []
  (set calls (+ calls 1))
  calls)
(defcommand ExampleFile "Read a path" [path {:complete :file}] path)
(defcommand ExampleNumber "Read a number" [n {:parse tonumber}] (* n 2))
(var received nil)
(defcommand ExampleWords "Read optional words" [words {:nargs "*"}]
  (set received words))
(defcommand ExampleRequired "Require words" [words {:nargs "+" :parse table.concat}] words)

(assert (= nil commands.Example))
(Example.setup)
(ExampleFile.setup)
(ExampleNumber.setup)
(ExampleWords.setup)
(ExampleRequired.setup)
(assert (= 0 commands.Example.opts.nargs))
(assert (= "Count calls" commands.Example.opts.desc))
(commands.Example.callback {})
(assert (= 2 (Example.run)))
(assert (= 1 commands.ExampleFile.opts.nargs))
(assert (= :file commands.ExampleFile.opts.complete))
(assert (= "a b" (ExampleFile.run "a b")))
(assert (= 6 (ExampleNumber.run "3")))
(commands.ExampleNumber.callback {:args "bad"})
(assert (= "Invalid n" (. errors 1)))
(assert (= "*" commands.ExampleWords.opts.nargs))
(commands.ExampleWords.callback {:args "" :fargs []})
(assert (= 0 (length received)))
(local words ["two words" "three"])
(commands.ExampleWords.callback {:args "two\\ words three" :fargs words})
(assert (= words received))
(assert (= "+" commands.ExampleRequired.opts.nargs))
(assert (= "two wordsthree" (ExampleRequired.run words)))

(fn complete []
  "Offer one candidate with a space."
  ["two words"])
(fn native [cmd]
  "Expose the native argument list and bang to the test."
  (values cmd.fargs cmd.bang))
(command! :Native "Use split arguments" native {:nargs "*" :bang true : complete})
(command! :Local "Run in one buffer" native {:buffer 17})
(command! :Current "Run here" native {:buffer 0})
(assert (= native commands.Native.callback))
(assert (= true commands.Native.opts.bang))
(assert (= complete commands.Native.opts.complete))
(assert (= "*" commands.Native.opts.nargs))
(assert (= 17 commands.Local.buf))
(assert (= 0 commands.Current.buf))
(assert (= nil commands.Local.opts.buffer))
(assert (= "Run in one buffer" commands.Local.opts.desc))

;; The wrapper owns the docstring. A task may also simply return a string.
(local (task run literal) (fennel.eval
  "(import-macros {: async-fn : defcommand} :fnl.config.macros)
   (local vim {:async {:run (fn [name f] (values (f) name))}})
   (async-fn example [x] \"Describe the task.\" x)
   (async-fn literal [] \"result\")
   (defcommand Example \"Describe the command.\" [] \"done\")
   (values example Example.run literal)"
  {:useMetadata true :allowedGlobals ["require" "pcall"]}))
(assert (= "Describe the task." (fennel.metadata:get task :fnl/docstring)))
(assert (= "Describe the command." (fennel.metadata:get run :fnl/docstring)))
(local (result task-name) (task "result"))
(assert (= "example" task-name))
(assert (= "result" result (literal)))
(assert (= "done" (run)))

(fn reject [form expected macro-name]
  "Check the compiler diagnostic for an invalid command or task declaration."
  (local src (.. "(import-macros {: command! : defcommand : async-fn} :fnl.config.macros) ("
                 (or macro-name :defcommand) " " form ")"))
  (local (ok result) (pcall fennel.compileString src))
  (assert (and (not ok) (string.find (tostring result) expected 1 true))
          (.. form " should fail with " expected ", got " (tostring result))))

(reject "lowercase :Doc [] nil" "capitalized Neovim command name")
(reject "Test \" \" [] nil" "Missing command description")
(reject "Test :Doc [:bad] nil" "Expected an argument binding")
(reject "Test :Doc [x y] nil" "Expected command options")
(reject "Test :Doc [x {:parse :invalid}] nil" "Expected a parser function")
(reject "Test :Doc [x {:prompt \"\"}] nil" "Expected a nonempty prompt")
(reject "Test :Doc [x {:nargs 2}] nil" "Expected :nargs")
(reject "Test :Doc [x {:nargs \"*\" :prompt :Input}] nil" "A prompt supplies only one argument")
(reject "Test :Doc [x {:unknown true}] nil" "Unknown command option")
(reject "Test :Doc []" "Missing command body")
(reject ":Test :Doc" "Missing command callback" :command!)
(reject ":Test :Doc print []" "Expected command options" :command!)
(reject ":Test :Doc print {:desc :Other}" "Command description already supplied" :command!)
(reject "lookup x x" "Expected (async-fn name [args] ...)" :async-fn)
(print "Command declarations verified")
