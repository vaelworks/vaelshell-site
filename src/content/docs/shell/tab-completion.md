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
as well. `unregister-completer <target>` removes it (and any Docopt completer for the target) and
returns whether one was registered. `list-completers` returns the sorted names of all commands
with a registered completer, plain or Docopt.

```vsh
register-completer "git" { |ctx| ["checkout", "cherry-pick", "commit", "status"] }
let candidates = complete-line("git ch")
println (list-completers)        // ["git", …]
unregister-completer "git"
```

Completers added by a directory-scoped `.vshrc` roll back when that layer unloads.

## Docopt completers

Commands that ship Docopt-style help text can register completion from that text directly.
`docopt-parse <text>` (call, command, and piped forms) parses the `Usage:` and `Options:`
sections into a record `{ commands, usages, options, subcommands }`:

- `commands` — the unique command names heading the usage patterns.
- `usages` — one record per usage pattern (`{ text, command, subcommands, path, tokens, placeholders, positionals, flags, choices, literals }`); multi-line patterns, `[...]` optional groups, `(a|b)` choice groups, flags, and `<placeholder>` positionals are extracted, including nested subcommand paths such as `docker container ls`.
- `options` — one record per `Options:` entry (`{ short, long, name, placeholder, description, takes_value, scope, text }`), preserving the `<arg>` value placeholder and the description text.
- `subcommands` — a record mapping each command path (`"git"`, `"git remote"`, `"docker container"`) to its immediate subcommand names.

`register-docopt-completer <cmd> <docopt-text> [--resolvers <record>] -> bool` parses the text
and registers a live completer for `<cmd>` (kept in a dedicated table consulted before plain
completers; directory `.vshrc` layers roll it back like plain completers). Both call forms work:
`register-docopt-completer("git", $doc, resolvers: { ... })` and
`register-docopt-completer "git" $doc --resolvers { ... }`. When completing `<cmd> ...`:

1. At a subcommand position (`git <Tab>`, `docker container <Tab>`) it suggests the matching subcommands.
2. When the current word starts with `-` it suggests short/long flags from the `Options:` section (plus usage-only flags) with their Docopt descriptions.
3. When the previous word is a value-taking option (`bat --theme <Tab>`, `kubectl -n <Tab>`, `--name=<Tab>`) or the current slot is a `<placeholder>` positional (`git checkout <Tab>`), it looks up `--resolvers` by `"<placeholder>"` first and by the bare placeholder/option name second. A found resolver is invoked with the context record `{ line, words, command, prefix, current, arg_index, index, param, cursor }` (`current`/`index` mirror `prefix`/`arg_index`) and its candidates are normalized like `@tab` handlers. With no resolver, `<file>`/`<path>`/`<dir>`-style placeholders fall back to filesystem path completion; other unresolvable placeholders yield no candidates instead of misleading paths.

```vsh
let git_doc = <<DOC
Usage:
  git checkout [-b <branch>] <ref>
  git commit -m <msg> [--amend]

Options:
  -m <msg>, --message=<msg>    commit message
  --amend                      amend the previous commit
DOC
let parsed = docopt-parse $git_doc
register-docopt-completer "git" $git_doc --resolvers {
  "<branch>": { |ctx| ["feat/demo", "main"] },
}
let cands = complete-line("git checkout fe")   // [{ text: "feat/demo", ... }]
```

### Ready-made completion packs

Six ready-to-use packs live under `modules/` in the VaelShell repository — standard
`module.vshm` packages exporting a `register-<name>-completions()` function:

| Pack | Directory | Commands completed |
| --- | --- | --- |
| POSIX | `modules/completions-posix/` | `ls`, `cp`, `mv`, `rm`, `mkdir`, `chmod`, `chown`, `grep`, `find`, `tar`, `curl`, `ssh`, `ln`, `sort`, `head`, `tail`, `du`, `df` |
| Git | `modules/completions-git/` | `git` (nested `remote add`, `worktree add`; dynamic `<branch>`/`<remote>`/`<tag>`/`<ref>`) |
| Docker | `modules/completions-docker/` | `docker` (nested `container ls`, `compose up`, …; dynamic `<container>`/`<image>`/`<network>`/`<volume>`) |
| Kubernetes | `modules/completions-k8s/` | `kubectl` (`<resource>` choices; dynamic `<namespace>`/`<pod>`/`<context>`) |
| bat | `modules/completions-bat/` | `bat` (dynamic `<theme>`/`<language>`) |
| zoxide | `modules/completions-zoxide/` | `zoxide`, `z`, `zi` (dynamic `<dir>` from `zoxide query -l`) |

Point `VSH_MODULES_DIR` at the repository's `modules/` directory and import the packs you want
in `~/.config/vsh/vshrc.vsh` (Linux/macOS) or `%APPDATA%\vsh\vshrc.vsh` (Windows). Importing a
pack calls its `register-<name>-completions()` once, so completions are live immediately;
calling it again later (e.g. after `cd`) simply re-registers. Or install a pack with `vsh pkg add`:

```vsh
export VSH_MODULES_DIR := "/path/to/vaelshell/modules"

import completions-git
import completions-docker
import completions-bat
```

```sh
vsh pkg add gh:vaelworks/vaelshell@v0.1.0 --path modules/completions-git --name completions-git
vsh pkg add gh:vaelworks/vaelshell@v0.1.0 --path modules/completions-k8s --name completions-k8s
vsh pkg list
```

```sh
./vsh complete 'git ch'            # checkout, cherry-pick
./vsh complete 'docker container ' # exec, inspect, logs, ls, rm, start, stop
./vsh complete 'kubectl get '      # resource kinds
./vsh complete 'bat --th'          # --theme (description from the Docopt spec)
./vsh complete 'ls -'              # every ls flag, long and short
```

Dynamic resolvers fail soft: outside a git repository, with no docker daemon, or without
`kubectl`/`bat`/`zoxide` installed, they simply return no candidates. You can also `source` a
pack file directly, e.g. `source "/path/to/vaelshell/modules/completions-git/git.vsh"`.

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
