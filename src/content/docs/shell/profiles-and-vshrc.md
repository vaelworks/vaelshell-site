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
global interactive rc by default. They do load directory-scoped `.vshrc` layers unless disabled.
This keeps scripts independent of user-global interactive configuration while permitting
project-specific setup.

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
| `--clean` | Shorthand for `--no-rc --no-profile` |

Embedded `RunOptions` exposes `is_login`, `is_interactive`, `no_rc`, `no_profile`, and `custom_rc`.
The session also exposes the resolved config, state, and history paths, mirrored on `$host`.

```sh
vsh --login
vsh --rc ./project-rc.vsh
vsh --clean -c 'println "$host.CONFIG_DIR"'
```
