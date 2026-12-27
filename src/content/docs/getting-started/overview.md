---
title: Overview
description: VaelShell's design, workspace, and current milestones.
---

VaelShell (`vsh`) is a C/TypeScript-flavored shell and scripting language built in [Blood](https://github.com/anomalyco/blood). It combines shell-style command invocation, pipelines, and redirection with typed values, records, functions, and structured error handling.

## Design goals

- **Command-first, data-native:** external commands and shell syntax remain direct, while JSON-like data, functions, and collections are first-class.
- **Gradual strictness:** type hints are optional, but `vsh check` can validate annotations, known calls, constants, and definite assignment before execution. Runtime checks protect dynamic boundaries by default.
- **Portable, not Bash-compatible:** execution is based on direct process launching and VaelShell semantics, not on wrapping a POSIX shell. Optional POSIX fallback utilities help on hosts that lack common commands.

## Workspace

| Package | Responsibility |
| --- | --- |
| `pkg/posix` (`vaelshell.posix`) | Standalone portable POSIX-style utilities, implemented using Blood's standard facilities. |
| `pkg/engine` (`vaelshell.engine`) | Lexer, parser, checker, interpreter, data-format support, and module/package loading. |
| `pkg/repl` (`vaelshell.repl`) | Interactive REPL built on the engine. |
| `pkg/lsp` (`vaelshell.lsp`) | LSP JSON-RPC server with diagnostics, completion, hover, and document symbols. |
| `cmd/vsh` (`vaelshell.cli`) | The `vsh` command-line executable. |
| `editors/vscode` | VS Code-compatible grammar and language-server extension, with setup guidance for other editors. |

## Milestones

- **M1 — Script runner and checker: done.** Includes script execution, checking, builtins, data formats, tests, and package support.
- **M2 — Interactive REPL: in progress.** The REPL, history, and completion are implemented; job control remains planned.
- **M3 — Code signing: planned.** The roadmap describes signing scripts and modules and an optional signed-only execution policy.

Start with [Installation](/getting-started/installation/), then follow the [Quick Start](/getting-started/quick-start/). For exact syntax, see the Language Reference pages.
