---
title: Overview
description: VaelShell's design, workspace, and current milestones.
---

VaelShell (`vsh`) is a C/TypeScript-flavored shell and scripting language built in [Blood](https://github.com/anomalyco/blood). It combines shell-style command invocation, pipelines, and redirection with typed values, records, functions, and structured error handling. Scripts use the `.vsh` or `.vash` extension (`.vash` avoids collisions with shader files and V scripts), and modules use `.vshm`.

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
- **M3 — Code signing: planned.** The roadmap describes signing scripts and modules and an optional signed-only execution policy. (The SHA-256 directory `.vshrc` trust store is shipped as a stop-gap, not code signing — see [Profiles and .vshrc](/shell/profiles-and-vshrc/).)

## Also shipped

- **Trust & sandboxing:** SHA-256 directory `.vshrc` trust store, `--readonly-fs`/`--allow-dir`/`--no-exec`/`--dry-run`/`--timeout`, JSON diagnostics (`--error-format=json`, `vsh check --json`, `vsh inspect --json`, `vsh test --json`), and `$IS_INTERACTIVE`. See [CLI Options](/getting-started/cli-options/).
- **Secrets:** honest `secret` framing (leak-avoidance guardrail, not a cryptographic enclave), AES-256-GCM `protect`/`unprotect` VSHP envelopes (60-byte header, chunked AEAD), `std/binary`, and uniform `std/keychain`. See [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/).
- **OS modules:** top-level `win/registry`, `win/acl`, `win/scheduler`, `win/accounts`, `win/creds`, `linux/systemd`, `linux/mounts`, `linux/libsecret` (FFI), `darwin/launchd`, `darwin/plists`, `darwin/keychain`. See [OS Modules](/stdlib/os-modules/).
- **P2 scripting & UX:** `std/fs`, heredocs, collection pipelines, `defer`/`on-exit`, `std/regex`, thin `std/http`, error carets + Did-you-mean, REPL Ctrl-R. See [Filesystem, Regex, and HTTP](/stdlib/filesystem-regex-and-http/) and [Control Flow](/reference/control-flow/).
- **Releases:** 8-target cross-build matrix and Alpine Docker. See [Release Targets and Alpine Docker](/getting-started/release-targets-and-alpine/).

Start with [Installation](/getting-started/installation/), then follow the [Quick Start](/getting-started/quick-start/). For exact syntax, see the Language Reference pages.
