;; Check how window state and available width affect the rendered statusline.
(import-macros {: deftest} :fnl.tests.macros)
(local test (require :mini.test))
(local sl (require :config.statusline))
(local (live child) (dofile "tests/helpers/editor.lua"))
(local T (test.new_set))
(local {: eq : contains} (dofile "tests/helpers/expect.lua"))

(set T.build (test.new_set))

(deftest T.build "Neovim displays percent signs in names literally without moving the center"
  (local file "rate%l%#Test#.lua")
  (local line
    (sl.build
      {:mode_label :NOR
       :color true
       :branch "topic-%c"
       :worktree "copy%f"
       : file
       :dependency "dep%p"
       :line 2
       :col 4
       :width 120}))
  (local result (vim.api.nvim_eval_statusline line {:maxwidth 120}))
  (local center (.. file " (dep%p)"))
  (contains result.str "topic-%c (copy%f)")
  (eq (result.str:find center 1 true)
    (+ (math.floor (/ (- 120 (length center)) 2)) 1))
  (eq result.width 120))

(deftest T.build "renders the segment layout"
  (eq
    (sl.build
      {:mode_label :NOR
       :file :main.go
       :line 12
       :col 4
       :encoding :utf-8
       :line_ending :LF
       :filetype :go})
    " NOR %=main.go%=12:4  utf-8  LF  go "))

(deftest T.build "shows the git branch next to the mode"
  (eq (sl.build {:mode_label :NOR :branch :main :file "x" :line 1 :col 1})
    " NOR  main %=x%=1:1 "))

(deftest T.build "shows the worktree alongside the branch"
  (eq
    (sl.build
      {:mode_label :NOR :branch :main :worktree :kelowna :file "x" :line 1 :col 1})
    " NOR  main (kelowna) %=x%=1:1 ")
  (eq
    (sl.build {:mode_label :NOR :worktree :kelowna :file "x" :line 1 :col 1})
    " NOR %=x%=1:1 "))

(deftest T.build "paints the mode and position badges when active"
  (eq (sl.build {:mode_label :INS :color true :file "x" :line 1 :col 1})
    " %#StatuslineModeInsert# INS %#StatusLine# %=x%=%#StatuslineModeInsert# 1:1 %#StatusLine# "))

(deftest T.build "leaves the position uncolored without an active mode"
  (eq (sl.build {:color true :file "x" :line 4 :col 9}) "       %=x%=4:9 "))

(deftest T.build "appends the breadcrumb trail to the center segment"
  (eq
    (sl.build {:mode_label :NOR :file :a.go :crumbs "Type › method" :line 1 :col 1})
    " NOR %=a.go › Type › method%=1:1 ")
  (eq (sl.build {:mode_label :NOR :file :a.go :crumbs "" :line 1 :col 1})
    " NOR %=a.go%=1:1 "))

(deftest T.build "joins file and trail with the breadcrumbs separator"
  (local crumbs (require :config.breadcrumbs))
  (local saved crumbs.separator)
  (set crumbs.separator " / ")
  (local (ok out)
    (pcall sl.build {:mode_label :NOR :file :a.go :crumbs "T" :line 1 :col 1}))
  (set crumbs.separator saved)
  (eq ok true)
  (eq out " NOR %=a.go / T%=1:1 "))

(deftest T.build "hints the dependency a class file comes from"
  (eq
    (sl.build
      {:mode_label :NOR
       :file :DotenvBuilder.class
       :dependency :dotenv-java-3.2.0
       :readonly true
       :line 1
       :col 1})
    " NOR %=DotenvBuilder.class (dotenv-java-3.2.0) [RO]%=1:1 "))

(deftest T.build "compresses interior path directories when the window is tight"
  (local out
    (sl.build
      {:mode_label :NOR
       :file "aaa/bbb/ccc/longfilename.txt"
       :line 1
       :col 1
       :width 30}))
  (eq (out:find "aaa/bbb" 1 true) nil)
  (contains out :longfilename.txt))

(deftest T.build "leaves the path whole when the window is wide enough"
  (local out
    (sl.build {:mode_label :NOR :file "aaa/bbb/ccc.txt" :line 1 :col 1 :width 120}))
  (contains out "aaa/bbb/ccc.txt"))

(deftest T.build "caps a long path even when the window has room to spare"
  (local long
    "src/main/java/com/getsaldo/pattaya/tool/reference/ReferenceTools.java")
  (local out (sl.build {:mode_label :NOR :file long :line 1 :col 1 :width 240}))
  (eq (out:find long 1 true) nil)
  (contains out :ReferenceTools.java))

(deftest T.build "marks modified and read-only buffers"
  (eq
    (sl.build
      {:mode_label :NOR :file "a" :modified true :readonly true :line 1 :col 1})
    " NOR %=a [+] [RO]%=1:1 "))

(deftest T.build "separates workspace and buffer diagnostics"
  (eq
    (sl.build
      {:mode_label :NOR
       :file "a"
       :line 3
       :col 7
       :ws_errors 3
       :ws_warnings 4
       :errors 1
       :warnings 2})
    " NOR %=a%=[E:3 W:4]  E:1 W:2  3:7 "))

(deftest T.build "colors diagnostic counts on the active window"
  (eq
    (sl.build
      {:mode_label :NOR
       :file "a"
       :line 1
       :col 1
       :ws_errors 3
       :errors 1
       :warnings 2})
    " NOR %=a%=[E:3]  E:1 W:2  1:1 ")
  (local out
    (sl.build
      {:mode_label :NOR
       :color true
       :file "a"
       :line 1
       :col 1
       :ws_errors 3
       :errors 1
       :warnings 2}))
  (contains out "[%#StatuslineError#E:3%#StatusLine#]")
  (eq
    (not=
      (out:find
        "%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#"
        1
        true)
      nil)
    true))

(deftest T.build "colors the modified flag on the active window"
  (local out
    (sl.build {:mode_label :NOR :color true :file "a" :modified true :line 1 :col 1}))
  (contains out "a %#StatuslineModified#[+]%#StatusLine#"))

(deftest T.build "shows the diff summary after the branch"
  (eq
    (sl.build
      {:mode_label :NOR
       :branch :main
       :worktree :kelowna
       :diff {:add 3 :change 1 :delete 0}
       :file "x"
       :line 1
       :col 1})
    " NOR  main (kelowna) +3 ~1 %=x%=1:1 ")
  (eq
    (sl.build
      {:mode_label :NOR
       :branch :main
       :diff {:add 0 :change 0 :delete 0}
       :file "x"
       :line 1
       :col 1})
    " NOR  main %=x%=1:1 ")
  (eq (sl.build {:mode_label :NOR :diff {:add 2} :file "x" :line 1 :col 1})
    " NOR %=x%=1:1 "))

(deftest T.build "leads the right side with LSP progress"
  (eq
    (sl.build
      {:mode_label :NOR
       :file "x"
       :line 1
       :col 1
       :progress "jdtls 45%%"
       :search "[1/3]"})
    " NOR %=x%=jdtls 45%%  [1/3]  1:1 "))

(deftest T.build "blanks the mode for inactive windows"
  (eq (sl.build {:file "x" :line 1 :col 1}) "       %=x%=1:1 "))

(deftest T.build "centers the file on the window midpoint when width is known"
  (eq (sl.build {:mode_label :NOR :file :mid :line 1 :col 1 :width 40})
    (.. " NOR" (string.rep " " 14) :mid (string.rep " " 15) "1:1 ")))

(deftest T.build "keeps the center fixed when the left segment grows"
  (eq
    (sl.build {:mode_label :NOR :branch :main :file "X" :line 1 :col 1 :width 40})
    (.. " NOR  main" (string.rep " " 9) "X" (string.rep " " 16) "1:1 ")))

(deftest T.build "falls back to %= balancing when too narrow to center"
  (local out
    (sl.build
      {:mode_label :NOR
       :branch :averylongbranchname
       :file :filename
       :line 1
       :col 1
       :width 20}))
  (contains out "%="))

(deftest T.build "sheds the metadata tail as the window narrows"
  (local th sl.right_min_width)
  (fn at [width]
    "Render the statusline at a specific width."
    (sl.build
      {:mode_label :NOR
       :file "x"
       :line 12
       :col 3
       :encoding :latin1
       :line_ending :LF
       :filetype :lua
       : width}))
  (fn has [out part]
    "Check whether the expected text is present."
    (not= (out:find part 1 true) nil))
  (local wide (at 200))
  (eq (has wide :latin1) true)
  (eq (has wide :LF) true)
  (eq (has wide :lua) true)
  (local narrow (at (- th.line_ending 1)))
  (eq (has narrow :LF) false)
  (eq (has narrow :latin1) true)
  (eq (has narrow :lua) true)
  (local narrower (at (- th.encoding 1)))
  (eq (has narrower :LF) false)
  (eq (has narrower :latin1) false)
  (eq (has narrower :lua) true)
  (local tiny (at (- th.filetype 1)))
  (eq (has tiny :lua) false)
  (eq (has tiny "12:3") true))

(deftest T.build "renders a compact layout for special windows"
  (eq
    (sl.build
      {:mode_label :NOR
       :special "help › options"
       :branch :main
       :file :ignored
       :errors 1
       :line 9
       :col 9
       :filetype :help})
    " NOR %=help › options%= "))

(deftest T.build "centers the compact label on the window"
  (eq (sl.build {:mode_label :NOR :special :git :width 21})
    (.. " NOR" (string.rep " " 5) :git (string.rep " " 8) " ")))

(deftest T.build "marks a zoomed window beside the mode"
  (eq
    (sl.build {:mode_label :NOR :zoomed true :branch :main :file "x" :line 1 :col 1})
    " NOR ZOOM  main %=x%=1:1 "))

(deftest T.build "paints the zoom badge when active"
  (eq
    (sl.build {:mode_label :NOR :color true :zoomed true :file "x" :line 1 :col 1})
    (..
      " %#StatuslineModeNormal# NOR %#StatusLine# %#StatuslineZoom# ZOOM %#StatusLine# %=x%="
      "%#StatuslineModeNormal# 1:1 %#StatusLine# ")))

(deftest T.build "keeps the zoom mark on inactive windows"
  (eq (sl.build {:zoomed true :file "x" :line 1 :col 1}) "       ZOOM %=x%=1:1 "))

(deftest T.build "marks a zoomed special window"
  (eq (sl.build {:mode_label :TRM :zoomed true :special "terminal › zsh"})
    " TRM ZOOM %=terminal › zsh%= "))

(deftest T.build "leaves the zoom mark off by default"
  (eq
    (string.find (sl.build {:mode_label :NOR :file "x" :line 1 :col 1}) :ZOOM 1 true)
    nil))

(set T.special_label (test.new_set))

(deftest T.special_label "is nil for a plain file buffer"
  (eq (sl.special_label {:buftype "" :filetype :lua :name "/x/a.lua"}) nil))

(deftest T.special_label "names the help topic"
  (eq
    (sl.special_label {:buftype :help :filetype :help :name "/rt/doc/options.txt"})
    "help › options"))

(deftest T.special_label "titles a quickfix list with the cursor entry"
  (eq
    (sl.special_label
      {:buftype :quickfix
       :filetype :qf
       :name ""
       :list {:loc false :title " :grep foo " :idx 3 :size 12}})
    "quickfix › :grep foo [3/12]"))

(deftest T.special_label "distinguishes location lists and empty lists"
  (eq
    (sl.special_label
      {:buftype :quickfix
       :filetype :qf
       :name ""
       :list {:loc true :title "" :idx 0 :size 0}})
    :location))

(deftest T.special_label "names the terminal program"
  (eq
    (sl.special_label
      {:buftype :terminal :filetype "" :name "term://~/x//4242:/bin/zsh"})
    "terminal › zsh")
  (eq
    (sl.special_label
      {:buftype :terminal
       :filetype ""
       :name "term://~//1:/bin/zsh"
       :title :claude})
    "terminal › claude"))

(deftest T.special_label "lets a filetype override beat the buftype rule"
  (eq
    (sl.special_label {:buftype :nowrite :filetype :directory :name "/home/u/proj"})
    "directory › proj")
  (eq (sl.special_label {:buftype :nowrite :filetype :fugitive :name "f"}) :git))

(deftest T.special_label "falls back to the filetype for unlisted non-file buffers"
  (eq (sl.special_label {:buftype :nofile :filetype :someplugin :name "x"})
    :someplugin)
  (eq (sl.special_label {:buftype :nofile :filetype "" :name ""}) "[scratch]"))

(deftest T.special_label "escapes percent signs"
  (eq
    (sl.special_label
      {:buftype :quickfix
       :filetype :qf
       :name ""
       :list {:title ":grep 100%" :idx 1 :size 1}})
    "quickfix › :grep 100%% [1/1]"))

(set T.terminal_title (test.new_set))

(deftest T.terminal_title "reduces a term:// name to the command basename"
  (eq (sl.terminal_title nil "term://~/proj//99:/opt/bin/lazygit --flag") :lazygit)
  (eq (sl.terminal_title "" "term://~//1:zsh") :zsh))

(deftest T.terminal_title "keeps a program-set title"
  (eq (sl.terminal_title "~/proj" "term://~//1:/bin/zsh") "~/proj"))

(local special-kinds (test.new_set))
(tset T "special kinds" special-kinds)

(deftest special-kinds "cover the windows this config opens"
  (each [_ ft (ipairs [:directory :fugitive :fugitiveblame :checkhealth])]
    (eq [ft (type (. sl.filetype_kinds ft))] [ft :function]))
  (each [_ bt (ipairs [:help :quickfix :terminal])]
    (eq [bt (type (. sl.buftype_kinds bt))] [bt :function])))

(set T.file_label (test.new_set))

(deftest T.file_label "labels a nameless buffer as scratch"
  (eq (sl.file_label "") "[scratch]"))

(deftest T.file_label "passes plain paths through fnamemodify"
  (eq (sl.file_label "/nonexistent/dir/main.go") "/nonexistent/dir/main.go"))

(deftest T.file_label "reduces a jdtls class-file uri to the class name"
  (eq
    (sl.file_label "jdt://contents/java.base/java.lang/String.class?=demo/\\/modules")
    :String.class)
  (eq
    (sl.file_label
      "jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class?=x=/maven.scope=/compile")
    :DotenvBuilder.class))

(deftest T.file_label "shortens nameless and uri buffers to their last segment"
  (each [name label
   (pairs
     {"" "[scratch]"
      "jdt://contents/a.jar/p/Q.class?=x" :Q.class
      "fugitive://repo/.git//0/f.lua" :f.lua})]
    (eq (sl.file_label name) label name)))

(set T.short_name (test.new_set))

(deftest T.short_name "takes the basename of a plain path"
  (eq (sl.short_name "/home/u/proj/two.txt") :two.txt)
  (eq (sl.short_name "C:\\proj\\two.txt") :two.txt))

(deftest T.short_name "labels a nameless buffer as scratch"
  (eq (sl.short_name "") "[scratch]"))

(deftest T.short_name "drops a uri query before taking the last segment"
  (eq
    (sl.short_name "jdt://contents/java.base/java.lang/String.class?=demo/\\/modules")
    :String.class)
  (eq
    (sl.short_name
      "jdt://contents/jackson-databind.jar/com.fasterxml.jackson.databind/ObjectMapper.class?=x")
    :ObjectMapper.class))

(set T.initial (test.new_set))

(deftest T.initial "takes the first letter of a component"
  (eq (sl.initial :src) "s")
  (eq (sl.initial :reference) "r"))

(deftest T.initial "keeps a leading dot for dotfiles"
  (eq (sl.initial ".config") ".c")
  (eq (sl.initial ".git") ".g"))

(set T.fit_path (test.new_set))

(deftest T.fit_path "abbreviates wide directory names by display cells"
  (eq (sl.fit_path "日本/alpha/界.go" 14) "日/alpha/界.go")
  (eq (sl.fit_path "日本/alpha/界.go" 13) "日/a/界.go"))

(deftest T.fit_path "leaves a path that fits whole"
  (eq (sl.fit_path "src/main/Foo.java" 100) "src/main/Foo.java"))

(deftest T.fit_path "shortens interior dirs leftmost first until it fits"
  (eq (sl.fit_path "src/main/java/Foo.java" 20) "s/main/java/Foo.java")
  (eq (sl.fit_path "src/main/java/Foo.java" 14) "s/m/j/Foo.java"))

(deftest T.fit_path "never abbreviates the file name"
  (eq (sl.fit_path "a/b/VeryLongName.java" 1) "a/b/VeryLongName.java"))

(deftest T.fit_path "returns the path unchanged for an unusable budget"
  (eq (sl.fit_path "a/b/c" 0) "a/b/c"))

(set T.dependency_hint (test.new_set))

(deftest T.dependency_hint "is nil for ordinary files"
  (eq (sl.dependency_hint "/home/u/proj/Main.java") nil)
  (eq (sl.dependency_hint "") nil))

(deftest T.dependency_hint "reads the maven coordinates as a jar-style name"
  (eq
    (sl.dependency_hint
      (..
        "jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class"
        "?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile"))
    :dotenv-java-3.2.0)
  (eq
    (sl.dependency_hint
      "jdt://contents/x/p/C.class?=demo/=maven.artifactId=/dotenv-java=/maven.scope=/compile")
    :dotenv-java))

(deftest T.dependency_hint "falls back to the container segment"
  (eq
    (sl.dependency_hint
      "jdt://contents/java.base/java.lang/String.class?=demo/\\/modules")
    :java.base))

(set T.display_width (test.new_set))

(deftest T.display_width "ignores highlight-group escapes"
  (eq (sl.display_width "%#StatuslineModeInsert# INS %#StatusLine#") 5)
  (eq (sl.display_width " NOR  main") 10))

(deftest T.display_width "counts an escaped percent as one cell"
  (eq (sl.display_width "jdtls 45%%") 9))

(deftest T.display_width "counts multibyte glyphs by display cells"
  (eq (sl.display_width "a › b") 5))

(set T.diag_segment (test.new_set))

(deftest T.diag_segment "omits zero counts"
  (eq (sl.diag_segment 0 0) "")
  (eq (sl.diag_segment nil nil) "")
  (eq (sl.diag_segment 2 0) "E:2")
  (eq (sl.diag_segment nil 3) "W:3")
  (eq (sl.diag_segment 1 2) "E:1 W:2"))

(deftest T.diag_segment "wraps each count in its severity group when colored"
  (eq (sl.diag_segment 1 2 true)
    "%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#")
  (eq (sl.diag_segment 0 0 true) ""))

(set T.tint (test.new_set))

(deftest T.tint "wraps text and returns to the bar base"
  (eq (sl.tint "x" "G" true) "%#G#x%#StatusLine#")
  (eq (sl.tint "x" "G" false) "x"))

(set T.diff_segment (test.new_set))

(deftest T.diff_segment "formats non-zero counts in add/change/delete order"
  (eq (sl.diff_segment {:add 3 :change 1 :delete 2}) "+3 ~1 -2")
  (eq (sl.diff_segment {:add 0 :change 0 :delete 4}) "-4"))

(deftest T.diff_segment "is empty without a summary or changes"
  (eq (sl.diff_segment nil) "")
  (eq (sl.diff_segment {:source_name :git}) ""))

(deftest T.diff_segment "colors each count like the gutter signs"
  (eq (sl.diff_segment {:add 1 :change 2 :delete 3} true)
    (..
      "%#StatuslineDiffAdd#+1%#StatusLine# %#StatuslineDiffChange#~2%#StatusLine#"
      " %#StatuslineDiffDelete#-3%#StatusLine#")))

(set T.progress_segment (test.new_set))

(deftest T.progress_segment "is empty when idle"
  (eq (sl.progress_segment []) "")
  (eq (sl.progress_segment nil) ""))

(deftest T.progress_segment "shows the client and an escaped percentage"
  (eq (sl.progress_segment [{:name :jdtls :percentage 45}]) "jdtls 45%%"))

(deftest T.progress_segment "shows an ellipsis before a percentage arrives"
  (eq (sl.progress_segment [{:name :gopls}]) "gopls …"))

(deftest T.progress_segment "counts the other running tokens"
  (eq
    (sl.progress_segment
      [{:name :jdtls :percentage 10} {:name :jdtls} {:name :gopls}])
    "jdtls 10%% +2"))

(local accent-sources (test.new_set))
(tset T "accent sources" accent-sources)

(deftest accent-sources "every tinted group has a fill source"
  (each [_ group
   (ipairs
     [:StatuslineError :StatuslineWarn :StatuslineModified :StatuslineDiffAdd
      :StatuslineDiffChange :StatuslineDiffDelete])]
    (eq (type (. sl.accent_sources group)) :string)))

(deftest accent-sources "diff counts use the diff text colors, not the gutter signs"
  (eq
    [sl.accent_sources.StatuslineDiffAdd sl.accent_sources.StatuslineDiffChange
     sl.accent_sources.StatuslineDiffDelete]
    [:Added :Changed :Removed]))

(set T.encoding_label (test.new_set))

(deftest T.encoding_label "hides the unremarkable utf-8"
  (eq (sl.encoding_label :utf-8 :utf-8) nil)
  (eq (sl.encoding_label "" :utf-8) nil))

(deftest T.encoding_label "shows other encodings"
  (eq (sl.encoding_label :latin1 :utf-8) :latin1)
  (eq (sl.encoding_label "" :latin1) :latin1))

(set T.search_segment (test.new_set))

(deftest T.search_segment "formats the active match position"
  (eq (sl.search_segment 3 12) "[3/12]")
  (eq (sl.search_segment 0 5) "[0/5]"))

(deftest T.search_segment "is empty without matches"
  (eq (sl.search_segment 0 0) "")
  (eq (sl.search_segment nil nil) "")
  (eq (sl.search_segment 1 0) ""))

(set T.parse_head (test.new_set))

(deftest T.parse_head "extracts branch names"
  (eq (sl.parse_head "ref: refs/heads/main") :main)
  (eq (sl.parse_head "ref: refs/heads/feature/picker-polish")
    "feature/picker-polish"))

(deftest T.parse_head "short-hashes detached heads"
  (eq (sl.parse_head :abc123def4567890abc123def4567890abc123de) :abc123d))

(deftest T.parse_head "handles missing content"
  (eq (sl.parse_head nil) nil)
  (eq (sl.parse_head "") nil))

(local mode-labels (test.new_set))
(tset T "mode labels" mode-labels)

(deftest mode-labels "map vim modes to three-letter abbreviations"
  (eq sl.mode_labels.n :NOR)
  (eq sl.mode_labels.i :INS)
  (eq sl.mode_labels.v :VIS)
  (eq sl.mode_labels.V :VIS)
  (eq (. sl.mode_labels "\022") :VIS)
  (eq sl.mode_labels.R :REP)
  (eq sl.mode_labels.c :CMD)
  (eq sl.mode_labels.r :PMT)
  (eq (. sl.mode_labels "!") :SHL)
  (eq sl.mode_labels.t :TRM))

(deftest mode-labels "every label has a highlight group"
  (local seen [])
  (each [_ label (pairs sl.mode_labels)]
    (tset seen label true))
  (each [label (pairs seen)]
    (eq (not= (. sl.mode_groups label) nil) true (.. "missing group for " label))))

(deftest mode-labels "every group has a fill source"
  (each [_ group (pairs sl.mode_groups)]
    (eq (not= (. sl.mode_sources group) nil) true (.. "missing source for " group))))

(deftest mode-labels "badge groups never collide with mode groups"
  (each [group (pairs sl.badge_sources)]
    (eq (. sl.mode_sources group) nil)))

(set T.ink (test.new_set))

(deftest T.ink "picks black on light fills, white on dark"
  (eq (sl.ink 0xffffff) 0x000000)
  (eq (sl.ink 0x000000) 0xffffff)
  (eq (sl.ink 0x00ff00) 0x000000)
  (eq (sl.ink 0x0000ff) 0xffffff))

(fn standalone []
  "Exercise repeated setup with just the statusline on the runtime path."
  (child.restart ["-u" "NONE" "-n"])
  (child.lua_func
    (fn []
      (vim.opt.runtimepath:prepend ".")
      (set _G.sl (require :config.statusline))
      (_G.sl.setup)
      (_G.sl.setup))))

(set T.standalone (test.new_set {:hooks {:pre_case standalone :post_once child.stop}}))

(deftest T.standalone "a renamed buffer follows its new repository without workspace plugins"
  (child.lua_func
    (fn []
      (each [_ name (ipairs [:first :second])]
        (local root (.. (vim.fn.tempname) "/" name))
        (vim.fn.mkdir (.. root "/.git") "p")
        (vim.fn.writefile [(.. "ref: refs/heads/" name "-topic")] (.. root "/.git/HEAD"))
        (vim.api.nvim_buf_set_name 0 (.. root "/example.txt"))
        (assert (= vim.b.config_branch (.. name "-topic")))
        (assert (= vim.b.config_worktree name)))
      (assert (string.find (_G.sl.render) "second-topic (second)" 1 true))
      (assert
        (and (not (. package.loaded :config.worktrees))
          (not (. package.loaded :config.zoom))))
      nil)))

(deftest T.standalone "redraws use cached repository data and progress"
  (child.lua_func
    (fn []
      (set vim.o.columns 180)
      (set vim.b.config_branch :cached)
      (set vim.b.config_worktree :checkout)
      (_G.sl.track_progress
        {:client_id 88 :params {:token :build :value {:kind :begin :percentage 0}}})
      (fn unexpected []
        "Fail if a redraw performs work that should have been cached."
        (error "unexpected work during redraw"))
      (local git (require :config.git))
      (local layout (require :config.statusline.layout))
      (local format layout.progress_segment)
      (set vim.fs.root unexpected)
      (set git.branch unexpected)
      (rawset vim :system unexpected)
      (rawset vim.fn :readfile unexpected)
      (set layout.progress_segment unexpected)
      (for [_ 1 3]
        (local line (_G.sl.render))
        (assert (line:find "cached (checkout)" 1 true))
        (assert (line:find "lsp 0%%" 1 true)))
      (set layout.progress_segment format)
      (_G.sl.forget_client 88)
      (assert (not (string.find (_G.sl.render) "lsp " 1 true)))
      nil)))

(deftest T.standalone "setup keeps one set of hooks and accepts a closed zoom tab"
  (child.lua_func
    (fn []
      (local api vim.api)
      (assert (= (length (api.nvim_get_autocmds {:group :config.statusline.modes})) 1))
      (assert (= (length (api.nvim_get_autocmds {:group :config.statusline})) 4))
      (assert (= (length (api.nvim_get_autocmds {:group :config.statusline.redraw})) 4))
      (vim.cmd.tabnew)
      (local tab (api.nvim_get_current_tabpage))
      (fn announce [zoomed]
        "Publish the zoom state for the current tab."
        (api.nvim_exec_autocmds :User {:pattern :WindowZoom :data {: tab : zoomed}})
        nil)
      (announce true)
      (_G.sl.setup)
      (assert (string.find (_G.sl.render) :ZOOM 1 true))
      (vim.cmd.tabclose)
      (announce false)
      (assert (not (string.find (_G.sl.render) :ZOOM 1 true)))
      nil)))

(tset T "in a live instance" live)

(fn render []
  "Render the statusline for the active window in the child."
  (child.lua_func #((. (require :config.statusline) :render))))

(deftest live "the statusline option points at render"
  (eq child.o.statusline "%{%v:lua.require'config.statusline'.render()%}"))

(deftest live "render produces the expected look"
  (set child.o.columns 200)
  (child.lua_func
    (fn []
      (vim.cmd.edit :demo.txt)
      nil))
  (local rendered (render))
  (contains rendered :NOR)
  (contains rendered :demo.txt)
  (contains rendered "1:1")
  (contains rendered :LF))

(deftest live "renders a jdt:// class file as its class name"
  (set child.o.columns 200)
  (child.lua_func
    (fn []
      (local buf (vim.api.nvim_create_buf true false))
      (vim.api.nvim_buf_set_name buf
        (..
          "jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class"
          "?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile"))
      (vim.api.nvim_set_current_buf buf)
      nil))
  (local rendered (render))
  (contains rendered :DotenvBuilder.class)
  (contains rendered "(dotenv-java-3.2.0)")
  (eq (rendered:find :maven 1 true) nil))

(deftest live "compresses a long path when the window is narrow"
  (child.lua_func
    (fn []
      (set vim.o.columns 60)
      (vim.cmd.edit "alpha/bravo/charlie/delta/echo/ReallyLongFileName.java")
      nil))
  (local rendered (render))
  (contains rendered :ReallyLongFileName.java)
  (eq (rendered:find "alpha/bravo" 1 true) nil))

(deftest live "the branch is cached for repo buffers"
  (child.lua_func
    (fn []
      (vim.cmd.edit :demo.txt)
      nil))
  (local branch (child.lua_func (fn [] vim.b.config_branch)))
  (eq (type branch) :string)
  (eq (> (length branch) 0) true))

(deftest live "the worktree name is cached alongside the branch"
  (child.lua_func
    (fn []
      (vim.cmd.edit :demo.txt)
      nil))
  (local result
    (child.lua_func
      (fn []
        (local root (vim.fs.root (assert (vim.uv.cwd)) ".git"))
        {:got vim.b.config_worktree :want (vim.fs.basename root)})))
  (eq result.got result.want)
  (eq (> (length result.got) 0) true))

(deftest live "mode highlight groups are defined"
  (each [_ group (pairs sl.mode_groups)]
    (eq (child.lua_func (fn [group] (vim.fn.hlexists group)) group) 1)))

(deftest live "centers the file name on the window"
  (set child.o.columns 200)
  (child.lua_func
    (fn []
      (vim.cmd.edit :centerme.txt)
      nil))
  (local m
    (child.lua_func
      (fn []
        (local line ((. (require :config.statusline) :render)))
        (local ev (vim.api.nvim_eval_statusline line {:winid 0 :maxwidth vim.o.columns}))
        (local (s e) (ev.str:find :centerme.txt 1 true))
        {:mid (/ (+ s e) 2)
         :half (/ ev.width 2)
         :balanced (not= (line:find "%=" 1 true) nil)})))
  (eq m.balanced false)
  (eq (<= (math.abs (- m.mid m.half)) 2) true))

(deftest live "mode badges carry a resolved fill"
  (local hl
    (child.lua_func
      #(vim.api.nvim_get_hl 0 {:name :StatuslineModeNormal :link false})))
  (eq (type hl.bg) :number)
  (eq (type hl.fg) :number))

(deftest live "the zoom badge carries a resolved fill"
  (local hl
    (child.lua_func #(vim.api.nvim_get_hl 0 {:name :StatuslineZoom :link false})))
  (eq (type hl.bg) :number)
  (eq (type hl.fg) :number))

(deftest live "shows ZOOM only while the window is zoomed"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd "edit zoom.txt | vsplit")
      nil))
  (eq (string.find (render) :ZOOM 1 true) nil)
  (child.type_keys "<C-w>" "m")
  (contains (render) "%#StatuslineZoom# ZOOM ")
  (child.type_keys "<C-w>" "m")
  (eq (string.find (render) :ZOOM 1 true) nil))

(deftest live "follows the WindowZoom autocmd, not the zoom module"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd.edit :zoom.txt)
      nil))
  (fn announce [zoomed]
    "Publish the zoom state for the current tab."
    (child.lua_func
      (fn [enabled]
        (vim.api.nvim_exec_autocmds :User
          {:pattern :WindowZoom
           :data {:tab (vim.api.nvim_get_current_tabpage) :zoomed enabled}})
        nil)
      zoomed)
    nil)
  (announce true)
  (contains (render) "ZOOM")
  (announce false)
  (eq (string.find (render) :ZOOM 1 true) nil))

(deftest live "marks only the zoomed tab page"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd "edit zoom.txt | vsplit")
      nil))
  (child.type_keys "<C-w>" "m")
  (child.cmd :tabnew)
  (eq (string.find (render) :ZOOM 1 true) nil))

(deftest live "hides utf-8 but shows other encodings"
  (set child.o.columns 200)
  (child.lua_func
    (fn []
      (vim.cmd.edit :utf8.txt)
      nil))
  (local utf (render))
  (eq (utf:find :utf-8 1 true) nil)
  (set child.bo.fileencoding :latin1)
  (local latin (render))
  (contains latin :latin1))

(deftest live "reports the virtual column, not the byte column"
  (child.lua_func
    (fn []
      (vim.cmd.edit :tabs.txt)
      (set vim.bo.expandtab false)
      (set vim.bo.tabstop 8)
      (vim.api.nvim_buf_set_lines 0 0 -1 false ["\tX"])
      (vim.api.nvim_win_set_cursor 0 [1 1])
      nil))
  (local rendered (render))
  (contains rendered "1:9")
  (eq (rendered:find "1:2" 1 true) nil))

(deftest live "shows the search match count while searching"
  (child.lua_func
    (fn []
      (vim.cmd.edit :search.txt)
      (vim.api.nvim_buf_set_lines 0 0 -1 false [:foo :foo :foo])
      (vim.api.nvim_win_set_cursor 0 [1 0])
      (set vim.o.hlsearch true)
      (vim.fn.setreg "/" :foo)
      (set vim.v.hlsearch 1)))
  (local rendered (render))
  (contains rendered "[1/3]"))

(deftest live "accent groups take the source fg over the bar bg"
  (local r
    (child.lua_func
      (fn []
        (fn get [name]
          "Read the effective attributes of a highlight group."
          (vim.api.nvim_get_hl 0 {: name :link false}))
        (local out [])
        (each [group source (pairs (. (require :config.statusline) :accent_sources))]
          (tset out group
            {:got (get group) :fg (. (get source) :fg) :bar (. (get :StatusLine) :bg)}))
        out)))
  (each [group c (pairs r)]
    (eq [group c.got.fg c.got.bg] [group c.fg c.bar])))

(deftest live "tracks LSP progress from begin to end"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd.edit :p.txt)
      nil))
  (fn fire [value]
    "Send an LSP progress event and render the updated statusline."
    (child.lua_func
      (fn [progress]
        (vim.api.nvim_exec_autocmds :LspProgress
          {:data {:client_id 999 :params {:token "t" :value progress}}})
        nil)
      value)
    (render))
  (local began (fire {:kind :begin :title :Indexing}))
  (contains began "lsp …")
  (local reported (fire {:kind :report :percentage 40}))
  (contains reported "lsp 40%%")
  (local kept (fire {:kind :report :message "still going"}))
  (contains kept "lsp 40%%")
  (local ended (fire {:kind :end}))
  (eq (ended:find "lsp " 1 true) nil))

(deftest live "forgets the progress of a detached client"
  (child.lua_func
    (fn []
      (local sl (require :config.statusline))
      (tset sl.progress "7:a" {:name "x"})
      (tset sl.progress "7:b" {:name "x"})
      (tset sl.progress "8:a" {:name "y"})
      (sl.forget_client 7)
      nil))
  (eq
    (child.lua_func #(vim.tbl_keys (. (require :config.statusline) :progress)))
    ["8:a"]))

(deftest live "shows the mini.diff summary next to the branch"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd.edit :demo.txt)
      nil))
  (child.lua_func (fn [] (set vim.b.minidiff_summary {:add 2 :change 0 :delete 1})))
  (local rendered (render))
  (contains rendered "%#StatuslineDiffAdd#+2%#StatusLine#")
  (eq
    (not= (rendered:find "%#StatuslineDiffDelete#-1%#StatusLine#" 1 true) nil)
    true))

(deftest live "help windows render compact, without a branch"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.cmd.help :statusline)
      nil))
  (local rendered (render))
  (contains rendered "help › options")
  (eq (child.lua_func (fn [] vim.b.config_branch)) vim.NIL)
  (eq (rendered:find "[RO]" 1 true) nil))

(deftest live "quickfix uses this statusline, not the ftplugin one"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (vim.fn.setqflist [] " "
        {:title "demo list"
         :items [{:filename :a.txt :lnum 1 :text "x"} {:filename :b.txt :lnum 1 :text "y"}]})
      (vim.cmd.copen)
      nil))
  (eq child.g.qf_disable_statusline 1)
  (eq
    (child.lua_func #(vim.api.nvim_get_option_value :statusline {:scope :local}))
    "")
  (local rendered (render))
  (contains rendered "quickfix › demo list [1/2]"))

(deftest live "the directory browser shows its folder"
  (child.lua_func
    (fn []
      (set vim.o.columns 200)
      (local dir (.. (vim.fn.tempname) "/project folder"))
      (vim.fn.mkdir dir "p")
      (vim.cmd.edit (vim.fn.fnameescape dir))
      nil))
  (local r
    (child.lua_func
      (fn [] {:ft vim.bo.filetype :line ((. (require :config.statusline) :render))})))
  (eq r.ft :directory)
  (contains r.line "directory › project folder"))

T
