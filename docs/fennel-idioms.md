# Fennel idioms worth trying

These are candidates for the [roadmap](../TODO.md). The
[configuration guide](../doc/config-fennel.txt) describes what's in use.
The examples below work with the existing Fennel 1.6.1 build.

## Match Lua return values together

The [Fennel reference](https://github.com/bakpakin/Fennel/blob/main/reference.md#case-pattern-matching)
shows how `case` can match multiple Lua results with parentheses. This
fits [Worktrunk](../fnl/config/worktrunk.fnl), where a failed setup hook
can leave a valid new worktree behind.

```fennel
(local wt (require :config.worktrunk))

(fn classify [out]
  "Distinguish a failed checkout from a failed hook after creation."
  (case (wt.switch_result out)
    ({: path} nil) {:status :ready : path}
    ({: path} err) {:status :partial : path : err}
    (nil err)      {:status :failed : err}))
```

The important part is the middle branch. Show the user the path and the
error, and keep the original workspace open. In the
[command module](../fnl/config/worktrunk_command.fnl), `switch-path`
returns the path and error directly. That lets `finish-switch` match
`(path nil)`, `(path err)` and `(nil err)` without allocating a status table.
It handles an empty successful picker exit separately as cancellation.

The adapter passes both results of `await` to `switch-result` in
`(switch-result (await root (switch-args args)))`. The inner call is the
last argument, so Lua passes through a launch error alongside a nil result.
For operations that require a successful exit, `checked` handles both
launch and process failures before the caller reads stdout.

## Use small functions for completion

[Jonas Hietala's Neovim setup](https://www.jonashietala.se/blog/2025/10/29/packing_neovim_with_fennel/)
uses threading to transform paths and short anonymous functions for callbacks.
[Exupero's quickfix example](https://blog.exupero.org/neovim-with-fennel/)
passes predicates to one filtering function. Both ideas fit the existing
[Worktrunk completion code](../fnl/config/worktrunk_command.fnl).

```fennel
(fn fuzzy? []
  "Check whether Neovim uses fuzzy command-line completion."
  (-> vim.o.wildoptions
      (vim.split "," {:plain true})
      (vim.tbl_contains :fuzzy)))

(fn matching [names prefix]
  "Keep candidates that start with prefix."
  (vim.tbl_filter #(vim.startswith $1 prefix) names))
```

The arrow passes each result as the first argument of the next call.
`$1` is the candidate passed to the predicate. Use named arguments once a
callback has several inputs or branches. Keep Neovim's command parser for
escaped spaces and keep the existing fuzzy matching path.

## Register native command callbacks

[nvim-laurel's command!](https://github.com/aileot/nvim-laurel/blob/main/docs/reference.md#command)
inspired the [local macro](../fnl/config/macros.fnlm). It chooses the
global or buffer-local Neovim API at compile time. The callback receives
Neovim's command table unchanged. In `:WtRemove`, destructuring
`[{: fargs : bang}]` gives the handler both the list of arguments and the
flag that controls `--force`. The [Go toggle](../fnl/config/go.fnl) uses
`:buffer` for local scope. Neither needs a runtime dependency.

## Point macro errors at the offending declaration

Hietala uses `assert-compile` to validate macro arguments. The
[Fennel compiler reference](https://github.com/bakpakin/Fennel/blob/main/reference.md)
explains its third argument, the source form to highlight. For example,
[augroup](../fnl/config/macros.fnlm) keeps the original event declaration
while checking its options.

```fennel
(assert-compile (not (and opts.buf opts.pattern)) "Choose :buf or :pattern" form)
```

Fennel reports the enclosing macro first, then the offending declaration
and its source line. Strings and keywords lose their location, so pass the
original list, vector or options table. In `defkeys`, `&as form` keeps the
row that generated a pair of mappings. The [highlight builder](../fnl/config/highlights.fnlm)
keeps each declaration until it resolves forward links. Run
`fennel fnl/test_macro_errors.fnl` to check the file, line and column.

## Keep the Lua boundary easy to inspect

- [Mental Quill's configuration](https://mentalquill.com/posts/fennel-as-neovim-config/)
  combines positional entries and named fields at compile time. Our
  `defkeys` already does this for the four mapping fields and optional
  flags. Keep the validation specific to mappings.
- [Hotpot](https://github.com/rktjmp/hotpot.nvim) offers a way to inspect
  compiled code from the editor. A similar experiment here could preview
  the current Fennel file's Lua in a scratch split without evaluating the
  generated Lua or replacing the working configuration. The existing
  compiler is enough to try this.
