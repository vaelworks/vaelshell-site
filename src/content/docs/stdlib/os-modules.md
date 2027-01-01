---
title: OS Modules
description: Top-level win/, linux/, and darwin/ platform modules, plus std/env, std/schedule, std/desktop, and the uniform std/keychain facade.
---

Platform modules are imported with top-level prefixes in addition to `std/*`:
`import win/registry`, `import linux/systemd`, `import darwin/plists`, … Imports are
recorded under their full key (`win/registry`, `linux/systemd`, `darwin/plists`,
`std/keychain`), so `list-modules`, `get-module`, `list-functions`, `get-function`,
`complete-line`, and LSP completions all see them. Commands fail cleanly without their
import (`'<cmd>' requires 'import <module>'`) and fail with a platform error on the wrong OS.
Pure output parsers are unit-testable on any OS.

**Importing is platform-agnostic; calling is not.** Importing any `win/*`, `linux/*`, or
`darwin/*` module always succeeds on every OS. Platform checks only throw when a function
from that module is actually **called** on a non-matching OS — for example, calling
`win-svc-list` on Linux or macOS fails with
`win/svc: win-svc-list is only supported on Windows`. So keep the top-level imports
unconditional and branch on `$host.OS` around the calls:

```vsh
import win/registry
import linux/systemd
import darwin/launchd

if ($host.OS == "windows") {
  winreg-get "HKCU/Environment" --name "PATH"
} else if ($host.OS == "linux") {
  systemd-status "sshd"
} else if ($host.OS == "darwin") {
  launchd-list
}
```

The only things that fail at `import` time are policy and syntax problems, regardless of
OS: a `--deny-module` / `RunOptions.allowed_modules` policy block, an engine SemVer
mismatch (for example `win/registry@^2.0`), or an invalid symbol name in
`import { ... }`.

## Windows (`win/*`)

| Module | Functions |
| --- | --- |
| `win/registry` | `winreg-get`, `winreg-set` (`--name`/`-n`, `--value`/`-v`, `--type`/`-t`), `winreg-delete`, `winreg-exists`, `winreg-list`, `winreg-keys`, `winreg-values`. Alias of `std/winreg` — either import satisfies `winreg-*` gating and both spellings appear in `list-modules`. Registry key paths (`winreg-*`) accept forward slashes, backslashes, and URI-style hive prefixes — for example `HKCU/Environment`, `HKCU://Environment`, `HKCU:///Environment`, `HKCU:\Environment`, `HKCU\\Environment` (e.g. `winreg-get "HKCU/Environment" --name "PATH"`); the `reg-*` spellings (`reg-get`, `reg-set`, `reg-delete`, `reg-exists`, `reg-list`, `reg-keys`, `reg-values`) remain legacy aliases. |
| `win/acl` (`icacls.exe`) | `acl-get(path)` → `{ principal, permissions }` list, `acl-grant(path, principal, perm)`, `acl-revoke(path, principal)` |
| `win/scheduler` (`schtasks.exe`) | `schtask-list()`, `schtask-get(name)`, `schtask-create(name, cmd, --schedule "DAILY", --start-time "09:00")`, `schtask-delete(name)`, `schtask-run(name)`, `schtask-enable(name)`, `schtask-disable(name)` |
| `win/accounts` (`net.exe`/`whoami.exe`) | `win-users()`, `win-groups()`, `win-whoami()` |
| `win/creds` (Credential Manager via `cmdkey`/PowerShell) | `cred-get(service, account)` → `secret\|null`, `cred-set(service, account, secret)`, `cred-delete(service, account)` → `bool`, `cred-list()` |
| `win/svc` (via `neotales.win.service` / the Service Control Manager) | `win-svc-list()` → `{name, display_name, state, start_type, bin_path, pid}` list, `win-svc-status(name)` → record or `null`, `win-svc-install(name, bin, --display <d>?, --description <d>?, --start auto\|manual\|disabled?)` → `bool`, `win-svc-remove(name)`, `win-svc-start(name)`, `win-svc-stop(name)`, `win-svc-restart(name)` (each → `bool`). `start_type`/`bin_path` are enriched from `HKLM\SYSTEM\CurrentControlSet\Services\<name>`; mutations honor `--dry-run`/`--no-exec` and fail cleanly off Windows. |
| `win/hyperv` (WMI `root\virtualization\v2`) | `hyperv-list()` → `{name, id, state, uptime_ms, notes}` list, `hyperv-get(name)` → record or `null`, `hyperv-new(name, --memory-mb 2048?, --cpus 2?, --generation 2?, --switch <name>?, --vhd <path>?)` → `{name, created: true}`, `hyperv-start(name)`, `hyperv-stop(name, --force?)`, `hyperv-restart(name)`, `hyperv-remove(name)` → `bool`, `hyperv-snapshot-list(vm)` → `{name, id, vm, created}` list, `hyperv-snapshot-create(vm, name)` → `{vm, name, created: true}`, `hyperv-snapshot-remove(vm, name)` → `bool`. Runs a safely-quoted PowerShell `Get-CimInstance`/`Invoke-CimMethod` script over `Msvm_ComputerSystem`, `Msvm_VirtualSystemManagementService`, and `Msvm_VirtualSystemSnapshotService`; VM/snapshot names are strictly validated. Mutations honor `--dry-run`/`--no-exec`; off Windows they fail with a clean platform error. |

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

## `std/env` — environment variables with explicit scopes

`import std/env` provides `env-get(name)`, `env-set(name, value)`, `env-delete(name)`
(alias `env-unset`), `env-list()`, and `env-backend()`, in both call and command/pipeline
forms — for example `env-set("FOO", "bar", --scope "user")` or `env-set FOO bar --scope user`.
It also provides **`env-set-secret(name, value, --scope …, --file …, --key …)`**, which
encrypts the value (VSHP AES-256-GCM) and stores it as `vsh:enc:v1:<base64-VSHP>`: reads
(`$env.NAME`, `env-get`) show it masked as `*******`, `env-list` masks it likewise, and
child processes never receive it unless it is activated with `with-secrets` or allowlisted
with `secret-env-allow` — see
[Encrypted environment variables and `with-secrets`](/stdlib/secrets-protect-and-binary/#encrypted-environment-variables-and-with-secrets).

**The scope is explicit and defaults to `process` (in-memory only).** There is no implicit
persistence: a bare `env-set NAME VALUE` never touches disk, the registry, or `launchctl`.
Run `env-backend [--scope <s>] [--file <path>]` first to inspect the exact store
(`{ scope, os, backend, target, persistence, takes_effect }`) before any persisted write.

| Scope | Linux | Windows | macOS | When changes take effect |
| --- | --- | --- | --- | --- |
| `process` (default) | In-memory evaluator environment | In-memory evaluator environment | In-memory evaluator environment | Immediately for this shell (`$env.NAME`) and child processes spawned after the call; lost on exit; zero disk/registry/`launchctl` side effects |
| `user` | `$XDG_CONFIG_HOME/environment.d/90-vaelshell.conf` (fallback `~/.config/environment.d/90-vaelshell.conf`), systemd `environment.d(5)` `KEY=VALUE` | Registry `HKCU\Environment` (`REG_SZ`, or `REG_EXPAND_SZ` with `--expand` for `PATH`/`%...%` values) + `WM_SETTINGCHANGE` (`"Environment"`) broadcast | `~/Library/LaunchAgents/com.vaelworks.vaelshell.env.plist` (LaunchAgent recording `launchctl setenv` per variable) + immediate `/bin/launchctl setenv` | Linux: next systemd user login session (or after `systemctl --user import-environment`); bare non-systemd shells do not source it. Windows: newly launched applications/terminals after the broadcast; existing processes keep their environment. macOS: GUI apps/LaunchAgents launched after `launchctl setenv`, persisted across logins; existing terminal sessions and `.zshrc`/`.bash_profile` are not modified |
| `machine` (root / Administrator) | `/etc/environment` (PAM `pam_env(8)` `KEY=VALUE`) | Registry `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment` + `WM_SETTINGCHANGE` broadcast | `/Library/LaunchDaemons/com.vaelworks.vaelshell.env.plist` + `/bin/launchctl setenv` | Linux: next login session via PAM. Windows: newly launched processes/services after the broadcast. macOS: system-wide apps/daemons launched after `launchctl setenv`, persisted across reboots |

`--file <path>` overrides the target on the file-backed stores (Linux `environment.d` /
`/etc/environment`, and both macOS plists). The Linux writer preserves existing comments,
blank lines, and unrelated keys, replacing only the target key's line (values containing
whitespace, `#`, `"`, `'`, or `\` are double-quoted with `\`/`"` escaped). Variable names
must match `[A-Za-z_][A-Za-z0-9_]*`; values must not contain NUL (nor CR/LF on the line-based
Linux stores). `--readonly-fs` blocks `--scope user`/`machine` writes while leaving the
in-memory `process` scope usable, `--allow-dir` confines file-backed reads/writes, and
`--dry-run` logs `[dry-run] env-set <name> (scope=<scope>, target=<target>)` (or `env-delete`)
without mutating anything. `std/env` never modifies `.bashrc`, `.zshrc`, `.profile`, or `.vshrc`.

```vsh
import std/env

println (env-backend(--scope "user"))        // inspect before writing
env-set("EDITOR", "hx")                        // process scope: this shell only, lost on exit
env-set EDITOR nano --scope user               // persist per-user (OS store above)
let editor = env-get "EDITOR" --scope user
env-delete "EDITOR" --scope user
env-set-secret "GH_TOKEN" "ghp_…"              // stored encrypted (vsh:enc:v1:…); prints *******
```

## `std/schedule` — one cron grammar, every native scheduler

`import std/schedule` provides `schedule-backend`, `schedule-list`, `schedule-create`,
`schedule-remove`, `schedule-enable`, `schedule-disable`, and `schedule-run`, in both call
and command/pipeline forms. Cron expressions are standard 5-field (`min hour dom mon dow`
with `*`, `*/n` steps, lists, and ranges) plus `@hourly`, `@daily`, `@weekly`, `@monthly`,
and `@reboot`; malformed expressions fail with a per-field error before anything is written.
Task names must match `[A-Za-z0-9_.-]+` with no traversal, separators, or whitespace.

`--scope` is `user` (default) or `machine`; `--backend` is `auto` (default) or a concrete
`systemd`/`cron`/`launchd`/`schtasks`. `schedule-backend` reports the resolved
`{scope, os, backend, target, notes}` before anything is written — run it first, just like
`env-backend`.

| Backend | Where tasks live |
| --- | --- |
| Linux `systemd` (`auto` when a `systemctl` binary is present) | `vaelshell-task-<name>.service` + `.timer` in `$XDG_CONFIG_HOME/systemd/user/` (user) or `/etc/systemd/system/` (machine, root); `OnCalendar=` generated from the cron fields, `@reboot` → `OnBootSec=0`, units enabled with `systemctl [--user] enable --now` |
| Linux `cron` (`--backend cron`, or `auto` fallback without `systemctl`) | Per-user crontab via `crontab -l`/`crontab -` (machine scope: `/etc/crontab` with a user field); entries marked `# vaelshell-task:<name>`, enable/disable comments the entry out |
| macOS `launchd` (`auto`) | `com.vaelworks.vaelshell.task.<name>.plist` in `~/Library/LaunchAgents/` (user) or `/Library/LaunchDaemons/` (machine, root); `StartCalendarInterval` dictionaries, `@reboot` → `RunAtLoad`, loaded with `launchctl bootstrap` |
| Windows Task Scheduler (`schtasks`, `auto`) | `VaelShell\<name>` tasks via `neotales.win.scheduler` (`schtasks.exe` fallback for monthly triggers); triggers Task Scheduler cannot express are refused with a clear error |

All operations are sandbox-aware: `--readonly-fs` refuses mutations, `--allow-dir` confines
the file-backed targets, `--dry-run` logs `[dry-run] schedule-create <name> (backend=<b>, target=<t>, cron=<expr>)`
(or the remove/enable/disable/run equivalent) without mutating, and `--no-exec` refuses
operations that need to run `systemctl`/`crontab`/`launchctl`/`schtasks`.

```vsh
import std/schedule

println (schedule-backend)                          // inspect the resolved backend first
schedule-create("nightly", "echo hi", --cron "0 2 * * 1-5")
schedule-create nightly "make report" --cron "@daily" --args ["--full"] --cwd "/srv/app"
let jobs = schedule-list
schedule-run "nightly"
schedule-disable "nightly"
schedule-remove "nightly"
```

## `std/desktop` — fonts, icons, menu items, shortcuts, and file types

`import std/desktop` provisions desktop resources cross-platform (all functions in call and
command/pipeline forms, sandbox-aware via `--readonly-fs`, `--allow-dir`, `--dry-run`, and
`--no-exec`):

| Function | Behavior |
| --- | --- |
| `font-install <path> [--scope user\|machine]` | Validates a font extension (`.ttf`/`.otf`/`.woff`/`.woff2`/`.ttc`/`.otc`), copies it to the user or machine font directory (`$XDG_DATA_HOME/fonts` or `/usr/local/share/fonts` on Linux, `~/Library/Fonts` or `/Library/Fonts` on macOS, `%LOCALAPPDATA%\Microsoft\Windows\Fonts` or `%WINDIR%\Fonts` on Windows), registers the Windows `CurrentVersion\Fonts` value, and runs `fc-cache -f` best-effort on Linux; returns `{name, path, dest, scope, installed: true}` |
| `font-remove <name> [--scope ...]` / `font-list [--scope ...]` | Remove an installed font (`bool`), or list fonts as `{name, path, scope}` records |
| `icon-install <path> <name> [--size 256] [--scope ...]` | Installs an `.svg`/`.png`/`.ico`/`.icns` icon for an app (Linux hicolor `scalable/apps` or `<size>x<size>/apps`, macOS `~/Library/Application Support/vaelshell/icons`, Windows `%LOCALAPPDATA%\vaelshell\icons`, with best-effort `gtk-update-icon-cache`); returns `{name, path, dest, scope, installed: true}` |
| `icon-remove <name> [--size ...] [--scope ...]` | Remove an installed icon (`bool`) |
| `menu-install <name> <exec> [--id <id>] [--comment <c>] [--icon <i>] [--categories <list>] [--terminal] [--mime <list>] [--scope ...]` | Creates an OS menu item (Freedesktop `.desktop` on Linux, a PowerShell `.lnk` in the Start Menu on Windows, a minimal launcher `.app` bundle on macOS); returns `{id, name, path, scope, installed: true}` |
| `menu-remove <name-or-id> [--scope ...]` | Remove a menu item (`bool`) |
| `shortcut-install <name> <exec> [--id <id>] [--comment <c>] [--icon <i>] [--terminal]` | Creates a desktop shortcut (`.desktop` in `$XDG_DESKTOP_DIR`/`~/Desktop` on Linux, `.lnk` on Windows, executable `~/Desktop/<name>.command` on macOS; alias `desktop-shortcut-install`); returns `{id, name, path, installed: true}` |
| `shortcut-remove <name-or-id>` | Remove a desktop shortcut (`bool`) |
| `filetype-register <ext> <app-id> <exec> [--mime <type>] [--description <d>] [--icon <i>] [--scope ...]` | Registers a file-extension association (shared-mime-info XML + `.desktop` on Linux, `HKCU`/`HKLM\Software\Classes` on Windows, `CFBundleDocumentTypes` in the launcher `.app` plist on macOS; `--mime` defaults to `application/x-<ext>`); returns `{ext, app_id, mime, target, scope, registered: true}` |
| `filetype-remove <ext> [--app-id <id>] [--scope ...]` | Remove a file-extension association (`bool`) |

Names and ids are validated against path traversal (`..`, `/`, `\`, NUL). Under `--no-exec`
best-effort refresh commands are skipped (operations that fundamentally spawn one, such as
Windows `.lnk` creation, are refused); `--dry-run` logs `[dry-run] <op> ...` and reports the
would-be record without mutating.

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
let v = winreg-get "HKCU/Software/VaelTest" --name "Count"
```
