;; Turn numbered source and symbol context into a prompt for either backend.
(local version 3)

(fn location [ref]
  "Label a symbol with its file and one-based source line."
  (string.format "%s (%s:%d)" ref.name ref.file ref.line))

(fn snippet [out ref]
  "Append the numbered source excerpt, which may start before the symbol."
  (each [i text (ipairs (or ref.text []))]
    (local line (+ (or ref.text_line ref.line) i -1))
    (table.insert out (string.format "  %s:%d | %s" ref.file line text))))

(fn references [out label refs]
  "List reference locations together, then show their source excerpts."
  (local places (icollect [_ ref (ipairs refs)]
                  (string.format "%s:%d" ref.file ref.line)))
  (table.insert out (.. label "referenced at: " (table.concat places ", ")))
  (each [_ ref (ipairs refs)] (snippet out ref)))

(fn render-entry [entry]
  "Describe one symbol's callers, root references and outgoing calls."
  (local heading (string.format "## %s (line %d)" entry.symbol entry.line))
  (local out [(if entry.incomplete (.. heading " (context incomplete)") heading)])
  (each [_ path (ipairs entry.incoming)]
    (table.insert out (.. "called by: " (table.concat (vim.tbl_map location path) " ← ")))
    (local root (. path (length path)))
    (when root
      (snippet out root)
      (when (and root.references (> (length root.references) 0))
        (references out (.. root.name " ") root.references))))
  (when (> (length entry.outgoing) 0)
    (table.insert out (.. "calls: " (table.concat (vim.tbl_map location entry.outgoing) ", "))))
  (when (> (length entry.references) 0)
    (references out "" entry.references))
  (table.concat out "\n"))

(fn render [ctx]
  "Format the collected entries or explain why no context is available."
  (if (> (length ctx.entries) 0) (table.concat (vim.tbl_map render-entry ctx.entries) "\n\n")
      ctx.incomplete "(context incomplete)"
      "(no LSP context available)"))

(fn numbered [lines first last]
  "Number the requested inclusive range using the original one-based source lines."
  (local out [])
  (for [i (or first 1) (or last (length lines))]
    (table.insert out (string.format "%5d| %s" i (. lines i))))
  (table.concat out "\n"))

(fn input [ctx lines selection]
  "Send just the selected lines for a region, otherwise include context and the full source."
  (if selection
      (.. "# Selected source: " ctx.file "\n"
          (numbered lines (+ selection.start_row 1) (+ selection.end_row 1)))
      (.. "# Context\n" (render ctx) "\n\n# Source: " ctx.file "\n" (numbered lines))))

(local output
  "Output format: output only JSON Lines, one JSON object per line, with no prose, no markdown and no code fences. Each object has exactly these keys:
{\"line\": <integer>, \"symbol\": \"<name>\", \"summary\": \"<at most 80 characters>\", \"detail\": \"<2-5 sentences>\"}")

(local common
  (.. "You annotate source code for an experienced engineer reading an unfamiliar codebase. Do not explain basics or restate what the code says.

You receive \"# Context\" (LSP call-hierarchy and reference data for the file's symbols) followed by \"# Source\" (the file, with line numbers shown as \"  N| code\").

What to write, in priority order:
1. Connections first: who calls this symbol, what it calls, and the end-user route that reaches it when the context allows it, written like `POST /orders → OrdersController.create → here`.
2. Idioms only when non-obvious: explain JS/TS and Python idioms (decorators, closures, generators, metaclasses, promise chains, type tricks) only when a competent reader could be tripped up.
3. Logic only for genuinely complex functions: a short walkthrough of the steps, never a line-by-line narration.

Honesty: state a connection as fact only when the supplied context backs it. Prefix any connection the context does not back with \"likely\" (for example \"likely called from the HTTP layer\"). Never invent callers, routes or callees.

Skip trivial symbols (plain getters, constants, imports, boilerplate). Keep every note short: no walls of text.\n\n"
      output
      "\n\"line\" is the 1-based line number of the symbol's first line, taken from the numbers shown in the numbered source, not from the context text."))

(local region-rules
  (.. "Explain the selected lines %d-%d for an experienced engineer. Focus on the behavior, purpose, and important constraints of this excerpt. Base the explanation on the supplied lines and leave out surrounding code and unsupported caller or route claims.
Emit exactly one note with \"line\": %d and \"symbol\": \"region\".\n\n"
      output))

(local file-rules
  "\n\nFirst emit an overview note for the whole file with line 0 and \"symbol\" set to the file name: what the file is for and where it sits in the application. Then emit selected symbol notes in file order. Aim for roughly one symbol note per 20–30 lines across the file. Write fewer when the source has little that needs explanation.
Skip a symbol when its note would restate its name, body or signature. Omit filler such as \"pure function, exposed for tests\" and only mention test exposure if it explains a non-obvious design decision.")

(local deep-rules
  "\n\nDeep mode: emit exactly one note, for `%s` (lines %d-%d), with \"line\": %d. Do not emit an overview or any other note. Its \"detail\" holds the full route trace, from the end-user entry point down to this symbol, followed by a walkthrough of its logic, in up to 8 sentences. Ignore the 2-5 sentence limit above.")

(fn prompt [mode target]
  "Build the versioned instructions for a file, function or selected region."
  (local head (string.format "Prompt version %d.\n\n" version))
  (if (and (= mode :region) target)
      (.. head (region-rules:format target.line target.end_line target.line))
      (and (= mode :deep) target)
      (.. head common (deep-rules:format target.symbol target.line target.end_line target.line))
      (.. head common file-rules)))

{: version : prompt : input : numbered : render}
