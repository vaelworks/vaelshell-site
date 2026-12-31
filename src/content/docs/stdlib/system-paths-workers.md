---
title: System, Paths, and Workers
description: Path helpers, date-time operations, Windows registry, processes, network probes, workers, and help.
---

This page covers path-list management, date-time arithmetic, Windows registry access, process
inspection and control, network probes, background work, and generated help. Import modules
explicitly; `std/winreg` is Windows-only.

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

## Processes

`import std/process` inspects and controls processes cross-platform (all functions in call
and command/pipeline forms, honoring `--no-exec` and `--dry-run`):

| Function | Behavior |
| --- | --- |
| `process-list(--filter <glob>?)` | `[{pid, ppid, name, cmd, user}]`. On Linux it reads `/proc/<pid>/stat` + `cmdline` + `status` directly — zero subprocesses, so it works in minimal Alpine/musl containers — with a `ps -eo pid=,ppid=,user=,comm=,args=` fallback when `/proc` is unavailable; `ps` on macOS; `tasklist /FO CSV /NH` (with a PowerShell `Get-CimInstance Win32_Process` fallback) on Windows. `--filter` is a case-insensitive substring-or-glob match against `name`/`cmd` |
| `process-start(cmd, args..., --detached?, --nohup?, --wait?, --cwd <dir>?, --env <record>?, --stdout <file>?, --stderr <file>?)` | `{pid, detached}` (plus `code` with `--wait`). `--detached`/`--nohup` spawns in its own session so the child survives shell exit |
| `process-kill(pid, --signal TERM\|KILL\|INT\|HUP?, --force?)` | `bool`; `--force` implies `KILL`, and the pid must be positive |
| `process-exists(pid)` | `bool` (false for pid ≤ 0; `/proc` check on Linux — zombies count as gone — `kill(pid, 0)` on macOS, `tasklist` on Windows) |

```vsh
import std/process
for p in process-list --filter "vsh" { println "$p.pid $p.name $p.cmd" }
let job = process-start "sleep" "60" --detached
if (process-exists $job.pid) { process-kill $job.pid --force }
```

## Network probes

`import std/net` provides cross-platform network probes (call and command/pipeline forms,
sandbox-aware: `--dry-run`/`--no-exec`). Hosts/IPs are validated first (non-empty, no
whitespace or NUL, no leading `-`) so they can never be interpreted as tool options, and
ports must be 1–65535.

| Function | Behavior |
| --- | --- |
| `net-ping(host, --count 4?, --timeout 2s?)` (alias `ping`) | `{host, transmitted, received, loss_percent, min_ms, avg_ms, max_ms, ok, rtts}` via the OS `ping` (`ping -c <n> -W <sec> -- <host>` on Linux, `ping -c <n> -t <sec> <host>` on macOS, `ping -n <n> -w <ms> <host>` on Windows), parsed from iputils/BSD/Windows output |
| `net-interfaces()` | `[{name, mac, up, loopback, ipv4, ipv6}]` (Linux `ip -j addr show` parsed as JSON, falling back to plain `ip addr show` then `/sys/class/net`; macOS `ifconfig`; Windows `ipconfig /all`) |
| `net-dns-lookup(host, --type A\|AAAA\|MX\|TXT\|CNAME\|NS\|PTR\|ANY?)` | `{host, type, records, ok}` (native `std.sys.Dns` for A/AAAA when available, else `dig +short`/`getent ahosts`/`nslookup -type=`) |
| `net-dns-reverse(ip)` | `{ip, hostnames, ok}` (`dig +short -x`/`getent hosts`/`nslookup`) |
| `net-port-open(host, port, --timeout 2s?)` | `bool`; a native Blood `std.sys.Net` TCP connect with timeout — no subprocess, identical on every OS |

Under `--dry-run` the probes log and return the success shape without probing; `--no-exec`
refuses probing operations.

```vsh
import std/net
let ping = net-ping "example.com" --count 4
if ($ping.ok) { println "avg $($ping.avg_ms) ms, $($ping.loss_percent)% loss" }
let dns = net-dns-lookup "example.com" --type A
if (net-port-open "example.com" 443) { println "443/tcp open" }
```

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
`win/accounts`, `win/creds`, `win/svc`, `win/hyperv`, `linux/systemd`, `linux/mounts`,
`linux/libsecret` (Blood C FFI `dlopen` shim), `darwin/launchd`, `darwin/plists`,
`darwin/keychain` — and the uniform `std/keychain` facade are covered on
[OS Modules](/stdlib/os-modules/), along with `std/env`, `std/schedule`, and `std/desktop`.
Portable filesystem operations (`std/fs`), linear-time `std/regex`, native `std/http`,
`std/checksum`, and `std/archive` are on
[Filesystem, Regex, and HTTP](/stdlib/filesystem-regex-and-http/).
