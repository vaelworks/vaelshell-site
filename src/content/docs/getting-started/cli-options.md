---
title: CLI Options
description: Commands, startup switches, arguments, and exit statuses for vsh.
---

## Commands

| Invocation | Behavior |
| --- | --- |
| `vsh` | Start the interactive REPL. |
| `vsh -c <source>` | Evaluate the supplied source string. |
| `vsh run <file.vsh> [args...]` | Run a script file with subsequent arguments available as script arguments. |
| `vsh <file.vsh> [args...]` | Run a script file (short form of `run`). |
| `vsh check <file.vsh>` | Read and statically check a script without executing it. |
| `vsh test [paths...] [--filter <glob>]` | Run tests in explicit paths; with no paths, discover test files recursively from `.`. |
| `vsh complete <line> [--cursor <n>] [--json]` | Print completion candidates, one per line or as JSON records. |
| `vsh lsp` | Start the Language Server Protocol server on stdio. |
| `vsh pkg add <spec> [options]` | Add a package; package operations are listed below. |

`vsh pkg` supports `add`, `install`, `list`, `update`, `remove`, and `sync`. Package arguments vary by subcommand; for example, `vsh pkg update [name]` and `vsh pkg sync [dir]`.

For `vsh complete`, multiple unquoted line words are joined with spaces. `--cursor <n>` selects the cursor position (default: end of line); `--json` emits candidate records. Completion also accepts startup flags such as `--clean`.

## Options and flags

| Option | Effect |
| --- | --- |
| `-h`, `--help` | Print usage and return success. |
| `-V`, `--version` | Print the `vsh` version and return success. |
| `-l`, `--login` | Enable login startup behavior, including profile loading and logout on clean exit. |
| `--rc <file>`, `--rc=<file>` | Use the specified rc file instead of normal rc lookup. |
| `--no-rc`, `--norc` | Suppress rc loading, including directory-scoped `.vshrc` layers. |
| `--no-profile`, `--noprofile` | Suppress profile/logout loading and directory-scoped `.vshrc` layers. |
| `--clean` | Shorthand for `--no-rc --no-profile`. |
| `--no-runtime-types`, `--fast` | Disable optional runtime type validation. Static checking remains a separate behavior. |
| `--posix-fallbacks` | Enable optional POSIX fallback commands. |
| `--` | Treat all following arguments as script arguments. |

Global startup/runtime options are parsed before dispatch. Put `--` before script arguments when an argument might otherwise be interpreted as a `vsh` option. `--filter` also accepts `-f` and `--filter=<glob>` for `vsh test`; `--cursor` accepts `--cursor=<n>` for `vsh complete`.

Scripts and `-c` do not load the global profile or interactive rc by default. Directory `.vshrc` files still load unless disabled by `--no-rc`, `--no-profile`, or `--clean`. `--login` or `--rc` explicitly opts into startup behavior for scripts.

## Exit statuses

| Status | Meaning |
| --- | --- |
| `0` | Success; also returned for help/version and a successful check. |
| `1` | Runtime/evaluation failure, unreadable or invalid-UTF-8 script, or failing test run. |
| `2` | CLI usage error (for example a required argument is missing) or a failed static check. |
| Script status | A script's `exit` status or returned process status is propagated; command-not-found errors use code `127` in the language runtime. |

The `vsh test` command returns `1` when any test fails and `0` otherwise. `vsh check` returns `2` for lexer, parser, or checker diagnostics; an unreadable file returns `1`.
