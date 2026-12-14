;; Verify palette generation from Elisp input through loadable Lua output.
(local test (require :mini.test))
(local gen (dofile "scripts/modus_palettes.lua"))
(local T (test.new_set))
(local eq test.expect.equality)

(set T.reader (test.new_set))

(tset T.reader "reads lists, symbols, strings, and quotes"
  (fn []
    (eq (gen.read_all "(a \"b \\\"c\\\"\" '(d e)) `f")
        [[{:sym :a} {:str "b \"c\""} [{:sym :quote} [{:sym :d} {:sym :e}]]]
         [{:sym :quote} {:sym :f}]])))

(tset T.reader "skips comments and character literals without derailing"
  (fn []
    (eq (gen.read_all "(a ?\\( ?) ; (not a form\n b) ;; tail")
        [[{:sym :a} {:sym "?char"} {:sym "?char"} {:sym :b}]])))

(tset T.reader "keeps splices as data and preserves punctuation inside strings"
  (fn []
    (eq (gen.read_all "(,@names \"a; (b) \\\\ c\" foo\\ bar) ; tail")
        [[[{:sym :quote} {:sym :names}] {:str "a; (b) \\ c"} {:sym "foo\\ bar"}]])))

(tset T.reader "rejects incomplete or unmatched forms instead of returning partial palettes"
  (fn []
    (each [_ text (ipairs ["(a) (b" "(a))" "(a) \"unfinished" "'"])]
      (local (ok err) (pcall gen.read_all text))
      (eq ok false text)
      (eq (not= (string.find (tostring err) "invalid or incomplete Elisp form" 1 true) nil) true text))))

(tset T.reader "finds defconst values among code it cannot evaluate"
  (fn []
    (local consts
      (gen.defconsts "
        (defun f () (mapc #'disable-theme [a b]) ,@x)
        (defconst p '((bg-main \"#ffffff\") (fg-main bg-main)) \"Doc.\")
        (defvar q 1)"))
    (eq (vim.tbl_keys consts) [:p])
    (eq (gen.evaluate consts.p {})
        [[:bg-main {:hex "#ffffff"}] [:fg-main {:ref :bg-main}]])))

(local color (test.new_set))
(tset T "color math" color)

(tset color "adjust matches Emacs color.el"
  (fn []
    ;; Expected values use Emacs 31 color.el's HSL conversion and upstream truncation.
    (local examples
      [["#ff6f60" -5 "#ff5f4e"]
       ["#44cc44" 10 "#57d157"]
       ["#000000" 5 "#0c0c0c"]
       ["#242424" 20 "#505050"]
       ["#242424" 5 "#2f2f2f"]
       ["#ededed" -8 "#dadada"]
       ["#eedd82" -60 "#827011"]
       ["#8ac6f2" 40 "#b9ddf8"]])
    (each [_ [hex amount expected] (ipairs examples)]
      (eq (gen.adjust hex amount) expected (.. hex " " amount)))))

(tset color "blend mixes linearly and truncates like upstream"
  (fn []
    (eq (gen.blend (gen.adjust "#f6f3e8" -10) "#ff0000" 0.8) "#eeb49f")
    (eq (gen.blend "#ffffff" "#000000" 0.5) "#7f7f7f")
    (eq (gen.blend "#123456" "#abcdef" 1) "#123456")))

(tset color "dark and warm follow upstream predicates"
  (fn []
    (eq [(gen.dark "#000000") (gen.dark "#182440") (gen.dark "#ffffff") (gen.dark "#eeecd9")]
        [true true false false])
    (eq [(gen.warm "#eeecd9") (gen.warm "#182440") (gen.warm "#808080")] [true false false])))

(set T.generate (test.new_set))

(fn by-name [entries]
  "Index a palette by name, keeping the first entry when a name repeats."
  (local palette {})
  (each [_ [name value] (ipairs entries)]
    (when (= nil (. palette name)) (tset palette name value)))
  palette)

(local core
  {:modus-themes-vivendi-palette [[:bg-main {:hex "#000000"}]
                                  [:only-in-core {:hex "#010203"}]
                                  [:keyword {:ref :only-in-core}]]
   :modus-themes-vivendi-tinted-palette [[:tinted-core {:hex "#0d0e1c"}]]})

(tset T.generate "keeps given values and derives the rest"
  (fn []
    (local base [[:bg-main {:hex "#242424"}]
                 [:fg-main {:hex "#f6f3e8"}]
                 [:bg-dim {:hex "#111111"}]
                 [:green {:hex "#95e454"}]])
    (local palette (by-name (gen.generate base :warm :modus-themes-vivendi-palette {} core)))
    (eq palette.bg-dim {:hex "#111111"})
    (eq palette.fg-alt {:hex "#eeb49f"})
    (eq palette.bg-active {:hex (gen.adjust "#242424" 10)})
    (eq palette.bg-green-subtle {:hex (gen.adjust "#95e454" -60)})
    (eq palette.bg-red-subtle nil)
    (eq palette.bg-hl-line {:ref :bg-yellow-nuanced})
    (eq palette.only-in-core {:hex "#010203"})
    (eq palette.keyword {:ref :only-in-core})))

(tset T.generate "explicit mappings win and colors precede mappings"
  (fn []
    (local base [[:bg-main {:hex "#000000"}] [:fg-main {:hex "#ffffff"}]])
    (local mappings [[:bg-hl-line {:ref :fg-main}]])
    (local entries (gen.generate base :cool :modus-themes-vivendi-palette mappings core))
    (eq (. (by-name entries) :bg-hl-line) {:ref :fg-main})
    (var seen-ref false)
    (each [_ [name value] (ipairs entries)]
      (if value.ref
          (set seen-ref true)
          (eq seen-ref false (.. name " after a mapping"))))))

(tset T.generate "infers the core from darkness and warmth"
  (fn []
    (fn tinted-core [background]
      "Return the entry unique to the tinted core for a given background."
      (local base [[:bg-main {:hex background}] [:fg-main {:hex "#ffffff"}]])
      (. (by-name (gen.generate base nil nil {} core)) :tinted-core))
    (eq (tinted-core "#182440") nil)
    (eq (tinted-core "#402418") {:hex "#0d0e1c"})))

(set T.evaluate (test.new_set))

(tset T.evaluate "handles quote, append, palette references, and generate calls"
  (fn []
    (local env {:common [[:common {:hex "#AABBCC"}]] :modus-themes-vivendi-palette {}})
    (local [form]
      (gen.read_all "
        (modus-themes-generate-palette
         '((bg-main \"#000000\") (fg-main \"#ffffff\"))
         'cool
         nil
         (append '((keyword common)) common))"))
    (local palette (by-name (gen.evaluate form env)))
    (eq palette.keyword {:ref :common})
    (eq palette.common {:hex "#AABBCC"})
    (eq palette.bg-hl-line {:ref :bg-cyan-nuanced})))

(set T.resolve (test.new_set))

(tset T.resolve "follows references to lowercase hex; dead ends are false"
  (fn []
    (eq (gen.resolve [[:a {:hex "#ABCDEF"}]
                      [:b {:ref :a}]
                      [:c {:ref :b}]
                      [:a {:hex "#000000"}]
                      [:none {:ref :unspecified}]
                      [:missing {:ref :nowhere}]
                      [:loop {:ref :loop}]])
        {:a "#abcdef" :b "#abcdef" :c "#abcdef" :none false :missing false :loop false})))

(set T.render (test.new_set))

(fn full-palette [background]
  "Supply every key the renderer expects, varying only the background."
  (collect [_ key (ipairs gen.keys)]
    (values key (if (= key :bg-main) background "#123456"))))

(tset T.render "emits a loadable table keyed in snake_case"
  (fn []
    (local light (full-palette "#ffffff"))
    (set light.fg-region false)
    (local source (gen.render [[:x-light light] [:x-dark (full-palette "#000000")]] :aaa :bbb))
    (eq (not= (source:match "^%-%- Generated by scripts/modus_palettes%.lua from modus%-themes aaa") nil) true)
    (local loaded ((assert (_G.loadstring source))))
    (eq loaded.x-light.background :light)
    (eq loaded.x-dark.background :dark)
    (eq loaded.x-light.bg_main "#ffffff")
    (eq loaded.x-light.fg_region "NONE")
    (eq loaded.x-light.fg_term_white_bright "#123456")
    (eq (vim.tbl_count loaded.x-light) (+ (length gen.keys) 1))))

(tset T.render "refuses a palette missing a key"
  (fn []
    (local palette (full-palette "#000000"))
    (set palette.keyword nil)
    (local (ok err) (pcall gen.render [[:x palette]] :a :b))
    (eq ok false)
    (eq (not= (string.match (tostring err) "x: no palette entry keyword") nil) true)))

(tset T.render "emits exactly the entries the highlight builder reads"
  (fn []
    (local modus (require :config.modus))
    (local read {})
    (local proxy (setmetatable {} {:__index (fn [_ key] (tset read key true) "#000000")}))
    (modus.highlights proxy)
    (modus.terminal proxy)
    (local expected (icollect [_ key (ipairs gen.keys)] (key:gsub "-" "_")))
    (local got (vim.tbl_keys read))
    (table.sort expected)
    (table.sort got)
    (eq got expected)))

(set T.main (test.new_set))

(tset T.main "leaves the output untouched when generation fails"
  (fn []
    (local output (vim.fn.tempname))
    (vim.fn.writefile ["previous"] output)
    (local ok (pcall gen.main ["/nonexistent/modus" "/nonexistent/standard" output]))
    (eq ok false)
    (eq (vim.fn.readfile output) ["previous"])))

(tset T.main "requires an output path"
  (fn []
    (local (ok err) (pcall gen.main [:a :b]))
    (eq ok false)
    (eq (not= (string.match (tostring err) "usage:") nil) true)))

T
