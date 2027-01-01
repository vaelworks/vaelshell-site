---
title: Builtins and Host
description: Shell builtins and the host information object.
---

VaelShell commands run in the evaluator or as child processes. Builtins provide shell state and
portable operations; `$host` exposes host facts and selected session paths.

## Navigation

`cd <path>` changes the evaluator's working directory; `~` expands to the user's home. The shell
updates `$PWD`, `$CWD`, `$LAST_EXIT_CODE`, and `$env.LAST_EXIT_CODE`. `pwd` prints the current
directory and `cwd` returns it as a value. `pushd <path>` changes directory while saving the
previous location; `popd` restores the saved location.

`add-cd-hook(fn, pre: bool = false) -> long` registers a function called with `(oldpath, newpath)`
and returns a handle. Hooks may return `void`, `null`, or a string. A pre-hook's string return
replaces the requested destination. `rm-cd-hook(handle: long) -> bool` removes a hook.

```vsh
fn normalize-dir(oldpath: string, newpath: string) string { $newpath }
let handle = add-cd-hook(normalize-dir, pre: true)
cd "somewhere"
rm-cd-hook($handle)
```

## Resolution and shell control

`builtin:<name>` bypasses aliases, user functions, and `PATH` lookup:

```vsh
builtin:pwd
builtin:cd "/"
```

`alias` defines or inspects command aliases. `source <file>` evaluates a file in the current
evaluator. `dotenv` loads dotenv data into the process environment. `true` and `false` return
success and failure statuses; `exit [code]` ends the current script or shell with that status.

## Opening files and launching apps: `start` / `open`

Global `start` / `open` are PowerShell-style launchers available **without any import** (like
`cd`/`ls`), in both call (`start("./file")`) and command (`start .`, `open ./file`,
`start notepad`, `start -e ./file`) forms, returning `{pid, detached, command}` (plus `code`
when waiting). `open` is an exact alias of `start`:

```vsh
start .
start notepad
start -e ./notes.txt
start -w ./script.vsh
open https://example.com
```

`start <target> [args...] [-e|--edit] [-w|--wait] [--cwd <dir>]` resolves its dispatch as
follows:

- A URL (`http://`/`https://`/`mailto:`/`file://`) or an existing file/directory goes to the
  OS opener (`xdg-open` on Linux, `open` — `-W` when `--wait` — on macOS, `cmd /c start ""` —
  `/wait` when `--wait` — on Windows).
- Anything else is spawned as a command/app with its trailing args, detached unless `--wait`.
- `-e`/`--edit` opens the target in an editor resolved as `$VISUAL`, then `$EDITOR`, then the
  OS default (`notepad` on Windows, `open -t` on macOS, `nano` on Linux), and waits for the
  editor to exit.

Both honor `--no-exec` and `--dry-run` (logging `[dry-run] start <resolved-command>`).

## Values, collections, and files

| Builtin | Purpose |
| --- | --- |
| `length value` | Number of elements or characters |
| `first value [count]` | First item(s) |
| `append list value` / `prepend list value` | Add an item; `prepend` accepts `--index` |
| `slice(list, offset [, length])` | Live mutable view into a list |
| `format-table value [--columns mapping]` | Render records as a table |
| `contains value needle` / `index-of value needle` | Search; support `-i` and predicate blocks |
| `where value block` | Keep items accepted by a predicate |
| `split text separator` / `join values separator` | Split or combine strings/collections |
| `clear value` / `clear-all value` | Clear supported mutable values; `clear-all` recursively clears secrets |
| `read-file path` / `write-file path value` | Read or write file content |
| `type-of value` | Return the runtime type name |
| `set-root path` | Set the evaluator's filesystem root |

File reads in text mode produce `list[string]` lines. File operations accept an encoding; UTF-8 is
the default, with UTF-8 BOM, UTF-16 LE/BE, Latin-1, ASCII, and binary also supported.

Predicates include `is-file`, `is-dir`, `is-elevated`, `is-empty`, `is-not-empty`, `is-null`, and
`is-undefined`, plus the filesystem predicates below. They accept call (`is-symlink($p)`),
command (`is-symlink $p`), and piped forms, return `bool`, and honor `--allow-dir` sandbox
restrictions (paths outside the allowed directories fail, as with `read-file`/`stat-file`):

| Predicate | Behavior |
| --- | --- |
| `path-exists path` / `exists path` | True when the path exists as a file, directory, or symlink — including a dangling symlink (like Bash `-e`) |
| `is-symlink path` | True when the path itself is a symbolic link, without following it (like Bash `-L`) |
| `is-readable path` | Existing and readable (like Bash `-r`) |
| `is-writable path` | Existing and writable, checked from mode bits without modifying the file (like Bash `-w`) |
| `is-executable path` | Existing and executable: Unix execute bits from `st_mode`, or on Windows an existing file with an `.exe`/`.bat`/`.cmd`/`.com`/`.ps1`/`.vsh`/`.vash` (or `PATHEXT`) extension (like Bash `-x`) |

```vsh
if (path-exists ".vshrc") { println "project rc present" }
if (is-symlink $link) { println "a symlink (target may dangle)" }
if (is-executable "/usr/bin/vsh") { println "runnable" }
```

Collection pipelines (call and pipeline forms) include `map`, `reduce`, `sort-by`, `unique`,
`keys`, `values`, `reverse`, `flatten`, `take`, and `skip`. Deferred cleanup: `defer { ... }`
runs LIFO on block/function/script exit (including error unwind); `on-exit({ ... })` registers
LIFO script-exit handlers. `protect`/`unprotect` encrypt/decrypt AES-256-GCM `VSHP` envelopes;
a `secret` argument to `unprotect` simply unmasks it (see
[Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/)). Completion:
`register-completer`, `unregister-completer`, and `complete-line` (see [Tab Completion](tab-completion)).
Imported modules add `std/fs`, `std/regex`, native `std/http`, `std/checksum`, `std/archive`,
`std/binary`, uniform `std/keychain`, and the top-level OS modules (`win/*`, `linux/*`,
`darwin/*`) — see the Standard Library pages.

## Scope inspection

`list-functions [glob] [--as-records]` lists functions visible in the current scope, including
builtins and imported standard-library functions. `get-function <name>` returns metadata or `null`
when absent. `list-modules [glob] [--as-records]` and `get-module <name>` inspect currently loaded
modules; they do not enumerate every package installed on disk.

## `$host`

`$host` is a reserved read-only record except for its writable prompt field.

| Field | Meaning |
| --- | --- |
| `OS`, `ARCH`, `OS_FAMILY` | Runtime operating system, architecture, and family (`OS` is normalized to `"windows"`, `"linux"`, or `"darwin"` — unlike `$env.OS`, which is `"Windows_NT"` on Windows; `OS_FAMILY` is `"unix"` or `"windows"`) |
| `EXE_SUFFIX`, `PATH_SEP` | Executable suffix and path-list separator |
| `NAME` | Hostname or computer name |
| `CONFIG_DIR`, `STATE_DIR`, `HISTORY_FILE` | Resolved VaelShell configuration, state, and history paths |
| `IS_LOGIN`, `IS_INTERACTIVE` | Session mode flags (`$IS_INTERACTIVE` mirrors `IS_INTERACTIVE`) |
| `version.SEMVER`, `version.MAJOR`, `version.MINOR`, `version.PATCH` | Engine version data |
| `prompt` | Writable prompt format string |
| `rprompt` | Writable right-aligned prompt, rendered on the prompt line in raw TTY mode (default `""`) |
| `transient_prompt` | Writable prompt the submitted line is rewritten with before execution in raw TTY mode (default `""`) |

```vsh
println "$host.OS $host.ARCH ($host.version.SEMVER)"
$host.prompt = "project> "
$host.rprompt = "…"
$host.transient_prompt = "project> "
```

## Interactive input and history

`readline`, `history`, `prompt-string`, `prompt-choice`, and `prompt-secret` back interactive
functions (see [History and Prompts](history-and-prompts) for the full REPL editing model:
bracketed paste, inline history autosuggestions accepted with Right/Ctrl-E, `NO_COLOR`-aware live
syntax highlighting, the interactive Tab completion menu, and word navigation with
Ctrl-Left/Right, Alt-B/F, and Ctrl-W/U/K). History is stored as structured JSONL
(`{ cmd, cwd, exit_code, duration_ms }`, multi-line safe, with legacy plain-text read
compatibility); `history --cwd`, `history --ok`, and `history --as-records` filter the entries,
Up/Down history search is prefix-filtered, and Ctrl-R performs reverse incremental search.

See [Profiles and .vshrc](profiles-and-vshrc) for path resolution and startup behavior.
