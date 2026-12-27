---
title: Profiles and .vshrc
description: Startup file lookup, directory-scoped configuration, and embedding options.
---

Startup files have separate purposes: login profiles configure login sessions, the interactive rc
configures the REPL, and directory `.vshrc` files provide reversible project-local state.

## Resolved directories

| Value | Resolution |
| --- | --- |
| `CONFIG_DIR` | Non-empty `$VSH_CONFIG_DIR`, then `$XDG_CONFIG_HOME/vsh` (all platforms), then Windows `%APPDATA%/vsh`, otherwise `~/.config/vsh` |
| `STATE_DIR` | `$XDG_STATE_HOME/vsh` (all platforms), then Windows `%LOCALAPPDATA%/vsh`, otherwise `~/.local/state/vsh` |
| `HISTORY_FILE` | Non-empty `$VSH_HISTORY_FILE`, otherwise `<STATE_DIR>/history` |
| System config | Windows `%ProgramData%/vsh`; otherwise `/etc/vsh` |

These paths are exposed read-only as `$host.CONFIG_DIR`, `$host.STATE_DIR`, and
`$host.HISTORY_FILE`.

## Startup lookup

At each level, the first existing regular file in the listed order is selected. System and user
files both run, system first.

| Purpose | Lookup order |
| --- | --- |
| Login profile | system `profile.vsh`, `profile`; user `<CONFIG_DIR>/profile.vsh`, `<CONFIG_DIR>/profile`, `~/.profile.vsh` |
| Interactive rc | system `vshrc.vsh`, `vshrc.sh`, `vshrc`; user `<CONFIG_DIR>/vshrc.vsh`, `<CONFIG_DIR>/vshrc.sh`, `~/.vshrc` |
| Login logout | `<CONFIG_DIR>/logout.vsh`, `<CONFIG_DIR>/logout`, `~/.logout.vsh` |

`--rc <file>` replaces the interactive-rc lookup. An unreadable custom rc is reported on stderr
without aborting startup. Files run in the current evaluator; `$SCRIPT_FILE` and `$SCRIPT_DIR`
refer to the file while it runs and are restored afterward. Errors are reported without crashing
the shell. Logout files run on clean login-shell exit.

Scripts (`vsh file.vsh`, `vsh run file.vsh`, and `vsh -c ...`) do not load the login profile or
global interactive rc by default. They load directory-scoped `.vshrc` layers only when trusted
(see the trust store below) unless disabled. This keeps scripts independent of user-global
interactive configuration while permitting project-specific setup.

## Directory-scoped `.vshrc`

At startup and after `cd`, `pushd`, or `popd`, VaelShell checks ancestors from filesystem root to
cwd and loads regular `.vshrc` files outermost to innermost. The home directory is excluded:
`~/.vshrc` is the global interactive rc, not an overlay.

Common ancestor layers remain active across directory changes. Leaving a layer unloads it in
reverse order (LIFO) and rolls back changes to environment variables, variables, functions, aliases,
and registered completers. Added keys are removed and shadowed values restored. This keeps nested
project configuration reversible rather than leaving stale state after `cd`.

## Flags and embedding

| Flag | Effect |
| --- | --- |
| `-l`, `--login` | Enable login profile and logout processing |
| `--rc <file>` or `--rc=<file>` | Use this rc instead of the normal rc lookup |
| `--no-rc`, `--norc` | Skip rc and directory-scoped `.vshrc` files |
| `--no-profile`, `--noprofile` | Skip profile/logout and directory-scoped `.vshrc` files |
| `--clean` | Shorthand for `--no-rc --no-profile` (`VSH_CLEAN=1` is equivalent) |
| `--noninteractive`, `--non-interactive` | Never prompt; forces `$IS_INTERACTIVE` false and skips untrusted directory `.vshrc` files |
| `--allow-dir-rc` | Load directory `.vshrc` files without trust for this run |
| `--readonly-fs`, `--allow-dir <dir>`, `--no-exec`, `--dry-run`, `--timeout <duration>` | Sandbox flags (see [CLI Options](/getting-started/cli-options/)) |
| `--error-format=json` | Single-line JSON diagnostics on stderr |

Embedded `RunOptions` exposes `is_login`, `is_interactive`, `non_interactive`, `allow_dir_rc`, `no_rc`, `no_profile`, and `custom_rc`, plus the sandbox fields `readonly_fs`, `allow_dirs`, `no_exec`, `dry_run`, and `timeout_ms` (all safe-defaulted off).
The session also exposes the resolved config, state, and history paths, mirrored on `$host`.

```sh
vsh --login
vsh --rc ./project-rc.vsh
vsh --clean -c 'println "$host.CONFIG_DIR"'
```

## Directory `.vshrc` trust store (SHA-256)

System config (`/etc/vsh/*`, `%ProgramData%/vsh/*`) and user config (`$VSH_CONFIG_DIR/*`,
`$XDG_CONFIG_HOME/vsh/*`, `~/.config/vsh/*`, `~/.vshrc`, `~/.profile.vsh`, `~/.logout.vsh`) are
**always trusted** and never prompt. A project `<dir>/.vshrc` loads only when its current
**SHA-256** is trusted, checked in order:

1. `<state_dir>/trusted.json` maps the file's canonical path to its current SHA-256 hex digest (any modification invalidates the entry until re-trusted).
2. `--allow-dir-rc` was passed.
3. The user already answered once/trust for this path in this session (a deny in this session skips silently).
4. Interactive (`$IS_INTERACTIVE`, i.e. interactive and not `--noninteractive`): prompt
   `Untrusted .vshrc at <path>. [t]rust / [o]nce / [v]iew / [d]eny?` on stdout and read one line
   from stdin — `v`/`view` prints the file and re-prompts, `t`/`trust` persists path → SHA-256 to
   `trusted.json` and loads, `o`/`once` loads for this session only, anything else (including EOF)
   denies for this session.
5. Non-interactive (`vsh -c`, `vsh run`, `vsh complete`, CI, agents): never block — skip the file
   and print one notice to stderr (`vsh: skipping untrusted .vshrc at <path> (run 'vsh trust <path>' or pass --allow-dir-rc)`).

Untrusted layers are recorded as empty layers so the layer stack stays consistent. Manage the
store with `vsh trust [path]` (defaults to `./.vshrc`; a directory argument gets `/.vshrc`
appended), `vsh trust list`, and `vsh untrust [path]`. The store is plain JSON under
`$host.STATE_DIR` and can be inspected or edited by hand.

```sh
vsh trust ~/work/app
vsh trust list
vsh untrust ~/work/app/.vshrc
vsh --allow-dir-rc -c 'println "$APP_ENV"'   # trusted-for-this-run only
vsh --noninteractive -c 'println "$APP_ENV"' # never prompts; untrusted .vshrc skipped
```
