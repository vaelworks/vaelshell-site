---
title: OS Modules
description: Top-level win/, linux/, and darwin/ platform modules, plus the uniform std/keychain facade.
---

Platform modules are imported with top-level prefixes in addition to `std/*`:
`import win/registry`, `import linux/systemd`, `import darwin/plists`, … Imports are
recorded under their full key (`win/registry`, `linux/systemd`, `darwin/plists`,
`std/keychain`), so `list-modules`, `get-module`, `list-functions`, `get-function`,
`complete-line`, and LSP completions all see them. Commands fail cleanly without their
import (`'<cmd>' requires 'import <module>'`) and fail with a platform error on the wrong OS.
Pure output parsers are unit-testable on any OS.

## Windows (`win/*`)

| Module | Functions |
| --- | --- |
| `win/registry` | `reg-get`, `reg-set` (`--name`/`-n`, `--value`/`-v`, `--type`/`-t`), `reg-delete`, `reg-exists`, `reg-list`, `reg-keys`, `reg-values`. Alias of `std/winreg` — either import satisfies `reg-*` gating and both spellings appear in `list-modules`. |
| `win/acl` (`icacls.exe`) | `acl-get(path)` → `{ principal, permissions }` list, `acl-grant(path, principal, perm)`, `acl-revoke(path, principal)` |
| `win/scheduler` (`schtasks.exe`) | `schtask-list()`, `schtask-get(name)`, `schtask-create(name, cmd, --schedule "DAILY", --start-time "09:00")`, `schtask-delete(name)`, `schtask-run(name)`, `schtask-enable(name)`, `schtask-disable(name)` |
| `win/accounts` (`net.exe`/`whoami.exe`) | `win-users()`, `win-groups()`, `win-whoami()` |
| `win/creds` (Credential Manager via `cmdkey`/PowerShell) | `cred-get(service, account)` → `secret\|null`, `cred-set(service, account, secret)`, `cred-delete(service, account)` → `bool`, `cred-list()` |

## Linux (`linux/*`)

| Module | Functions |
| --- | --- |
| `linux/systemd` (`systemctl`/`journalctl`, `--user` supported) | `systemd-status(unit, --user?)` → `{ unit, active_state, sub_state, load_state, description }`, `systemd-is-active(unit, --user?)`, `systemd-start`/`systemd-stop`/`systemd-restart`/`systemd-enable`/`systemd-disable(unit, --user?)`, `systemd-list(--type "service", --user?)`, `systemd-logs(unit, --lines 50, --user?)` |
| `linux/mounts` (reads `/proc/mounts` directly — zero subprocess) | `mount-list()` → `{ device, mountpoint, fstype, options }` list, `mount-find(path)` → record or `null` (longest matching mountpoint), `is-mounted(path)` → `bool` |
| `linux/libsecret` (Blood C FFI; `libsecret-1.so.0` `dlopen`ed at runtime via `pkg/engine/c/libsecret_shim.c`, linked only with `-ldl` — zero CLI subprocess, zero hard link dependency) | `libsecret-get(service, account)` → `secret\|null`, `libsecret-set(service, account, secret, --label <label>)`, `libsecret-delete(service, account)` → `bool`, `libsecret-exists(service, account)` → `bool`. Schema `org.vaelworks.vaelshell.Generic`; temporary copies are zeroized before freeing. |

## macOS (`darwin/*`)

| Module | Functions |
| --- | --- |
| `darwin/launchd` (`launchctl`) | `launchd-list()` → `{ pid, status, label }` list, `launchd-start(label)`, `launchd-stop(label)`, `launchd-load(path)`, `launchd-unload(path)` |
| `darwin/plists` (`plutil`) | `plist-read(path)` (via `plutil -convert json` + JSON parsing), `plist-write(path, value)`, `plist-to-json(path)` → string |
| `darwin/keychain` (`/usr/bin/security`) | `mac-keychain-get(service, account)` → `secret\|null`, `mac-keychain-set(service, account, secret)`, `mac-keychain-delete(service, account)` → `bool` |

## Uniform `std/keychain`

`import std/keychain` is the cross-platform facade — `keychain-get`, `keychain-set`
(with `--label`), `keychain-delete`, `keychain-exists` — dispatching to `linux/libsecret`
on Linux, `darwin/keychain` on macOS, and `win/creds` on Windows.

```vsh
import linux/mounts
import std/keychain

let root = mount-find "/"
println "$root.fstype $($root.mountpoint)"
keychain-set "git.example.com" "ted" "$(prompt-secret "token: ")" --label "work token"
let tok = keychain-get "git.example.com" "ted"   // secret: prints *******

import win/registry                              // alias of std/winreg
let v = reg-get "HKCU\Software\VaelTest" --name "Count"
```
