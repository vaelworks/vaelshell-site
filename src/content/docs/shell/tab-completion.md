---
title: Tab Completion
description: Parameter, command, and path completion in the REPL and CLI.
---

VaelShell uses one completion engine for parameter handlers, registered command completers,
`complete-line`, the CLI, and REPL Tab. Results are filtered by the current prefix, deduplicated,
and sorted.

## Parameter handlers

Use `@tab(expr)` on a function parameter. The expression may be a context-taking closure, a
zero-argument block, a list literal, or a function reference:

```vsh
fn deploy(
  @tab({ |ctx| ["dev", "prod", "stage"] })
  environment: string,
  @tab(["fast", "safe"])
  mode: string = "fast"
) string { "$environment/$mode" }
```

Context-taking handlers receive `{ line, words, command, prefix, arg_index, param, cursor }`.
`words` contains words up to the cursor; `prefix` is the current fragment; `arg_index` and
`cursor` are `long`; `param` is set for a named parameter. Return `list[string]` or candidate
records shaped `{ text, description?, kind? }`.

## Registered completers

`register-completer <target> <block>` registers a command handler; expression-call syntax works
as well. `unregister-completer <target>` removes it and returns whether one existed.

```vsh
register-completer "git" { |ctx| ["checkout", "cherry-pick", "commit", "status"] }
let candidates = complete-line("git ch")
unregister-completer "git"
```

Completers added by a directory-scoped `.vshrc` roll back when that layer unloads.

## Resolution order

1. `$` prefixes complete visible variables and reserved globals; `$env.` completes environment names.
2. At command position, complete functions, aliases, builtins, imported standard-library functions,
   and executables on `PATH`. `./`, `../`, `/`, and `~/` prefixes select path completion.
3. At argument position, use a registered command handler first. For user functions, a preceding
   `--parameter`/`-alias` or `--parameter=prefix` selects that parameter's handler; otherwise the
   positional parameter handler applies. A `-` prefix completes flag names.
4. Unmatched arguments fall back to paths relative to cwd. Directories end in `/`.

## Entry points and REPL

`complete-line <line> [--cursor <n>]` returns candidate records without executing the line.
`vsh complete <line> [--cursor <n>] [--json]` exposes the same engine: plain mode prints candidate
text per line; JSON mode prints `{ text, description, kind }` records.

```sh
vsh complete 'git ch' --cursor 6 --json
```

At a TTY REPL, Tab opens the interactive completion menu. A single match completes inline; with
multiple matches the longest common prefix is inserted and a menu of up to 8 candidates opens
below the prompt line, with the active item reversed and descriptions (from `@help`/`@desc`) in
dim gray:

| Key | Menu action |
| --- | --- |
| Tab / Down | Move to the next candidate |
| Shift-Tab / Up | Move to the previous candidate |
| Enter | Insert the selected candidate |
| Esc | Close the menu (any printable character also closes it) |

Tab stays dedicated to completions: it never accepts an inline history autosuggestion — use
Right-arrow or Ctrl-E for that (see [History and Prompts](history-and-prompts)).
