---
title: System, Paths, and Workers
description: Path helpers, date-time operations, Windows registry, workers, and help.
---

This page covers path-list management, date-time arithmetic, Windows registry access, background
work, and generated help. Import modules explicitly; `std/winreg` is Windows-only.

## Paths

`std/paths` provides:

| Function | Behavior |
| --- | --- |
| `add-path path [--prepend]` | Add an entry; prepend instead of append when requested |
| `remove-path path` | Remove an entry |
| `has-path path` | Test whether an entry exists |
| `resolve-path path` | Resolve against the current directory |
| `is-absolute-path path` | Test absolute-path form |
| `join-path ...parts` | Join components using host conventions |
| `pop-path` | Remove and return the last entry |

Use these helpers instead of hard-coding path separators.

## Date and time

`std/datetime` provides `new-datetime(year, month, day, hour, minute, second)`, `add-year`,
`add-month`, `add-day`, `add-hour`, `add-minute`, `add-second`, `to-utc`, and `from-utc`.

```vsh
import std/datetime
let when = new-datetime(2026, 1, 31, 12, 0, 0) | add-month 1 | to-utc
```

Calendar month/year adjustment is not equivalent to adding a fixed number of seconds. Use the
operation matching the intended unit.

## Windows registry

`std/winreg` is Windows-only. It provides `reg-get`, `reg-set`, `reg-delete`, `reg-exists`,
`reg-list`, `reg-keys`, and `reg-values` to read, write, remove, check, and enumerate registry
values and keys. Do not make these operations a cross-platform dependency.

## Workers

`std/workers` exposes `add-work`, `start-work`, `wait-work`, `cancel-work`, `remove-work`, and
`get-work-info`. `queue-work` runs work with bounded `--concurrency`. Completion and cancellation
are explicit lifecycle states; concurrency bounds simultaneous work, not total queued items.

## Help

`std/help` provides `help`, `help <fn> --param <name>`, and `help-info`. Help is generated from
attributes such as `@help`, `@desc`, `@example`, aliases, and parameter descriptions. `help-info`
returns structured metadata; `--param` focuses help on one parameter.

## Platform OS modules & keychain

Top-level import prefixes beyond `std/*` — `win/registry`, `win/acl`, `win/scheduler`,
`win/accounts`, `win/creds`, `linux/systemd`, `linux/mounts`, `linux/libsecret` (Blood C FFI
`dlopen` shim), `darwin/launchd`, `darwin/plists`, `darwin/keychain` — and the uniform
`std/keychain` facade are covered on [OS Modules](/stdlib/os-modules/). Portable filesystem
operations (`std/fs`), linear-time `std/regex`, and thin `std/http` are on
[Filesystem, Regex, and HTTP](/stdlib/filesystem-regex-and-http/).
