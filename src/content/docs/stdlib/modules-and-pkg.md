---
title: Modules and pkg
description: Module manifests, visibility, imports, and package management.
---

VaelShell modules are directories described by `module.vshm`; `vsh pkg` installs and maintains
dependencies under the user module directory. Imports resolve installed modules, local manifests,
and standalone `.vsh` files.

## Manifest

A manifest is a VaelShell record exported as `module`. It names the module and version, lists
source files, and may declare dependencies and public-symbol allowlists:

```vsh
export module {
  name: "example/tools",
  version: "1.2.0",
  files: ["main.vsh"],
  dep: [{ type: "github", repo: "acme/lib", version: "^1.0.0" }],
  functions: ["greet"],
  vars: []
}
```

Dependencies may be declared as `dep`, `deps`, or `dependencies`. Entries support `git`, `github`
(or `gh`), `path` (or `local`), and `std`; fields include `url`/`repo`, `path`, `name`, and a
SemVer `version` range. A GitHub `owner/repo` expands to its repository URL. Local dependency paths
are relative to the declaring manifest. Ranges support exact versions, comparators, caret, tilde,
wildcards, and `||` alternatives.

## Visibility

In module source, `export fn`, `export let`, `export var`, and `export const` mark public symbols;
unmarked declarations remain private. Manifest `functions` and `vars` fields are strict allowlists.
`"*"` allows all symbols in that category. If a field is omitted or empty, exported declarations
of that category are exported automatically.

## Package commands and install location

Packages are installed under `$VSH_MODULES_DIR`, or `~/.vsh/modules/` when unset.

```sh
vsh pkg add gh:owner/repo@v1.0.0
vsh pkg add gh:owner/repo@v1.0.0 --path lib/tools
vsh pkg install [dir]
vsh pkg list
vsh pkg update [name]
vsh pkg remove tools
vsh pkg sync [dir]
```

`add` installs a Git/GitHub package and recursively installs missing Git dependencies while
checking standard-library engine constraints. `install` installs manifest dependencies. `update`
updates a named package or applicable installed packages; `remove` removes a package. `sync` scans
manifest files and updates `functions`/`vars` allowlists.

## Imports

```vsh
import example/tools@v1.0.0
import example/tools@^1.0.0
import { greet } from example/tools@^1.0.0
import std/json@^0.1.0
```

An import may select symbols with `{ a, b } from ...`. A version suffix selects an exact installed
version or highest installed version satisfying the range; an unversioned installed import selects
the latest installed version. `std/*@<range>` checks the range against the engine version.

### Multiline imports with `as` aliases

A selected-symbol import may span multiple lines, alias individual symbols with `as`, and end
with a trailing comma. The module path may be quoted or bare. This works for `std/*` and
top-level OS modules as well as user modules, and each selected or aliased symbol keeps the
call, command, and pipeline forms available to the original name:

```vsh
import {
  datetime-new as dt,
  datetime-now as now,
  datetime-add-month as add-month,
} from "std/datetime"

let when = dt(2026, 1, 31, 12, 0, 0) | add-month 1
```

The same multiline, aliased form accepts a bare path — for example,
`import { greet as welcome } from example/tools@^1.0.0` written across lines with a trailing
comma.

Resolution order: built-in `std/*`; installed `<modules-dir>/<name>@<version>/module.vshm`; local
`<name>/module.vshm`; then a local `.vsh` file. Standard modules ship with `vsh` and need no
package installation. Circular dependencies are detected during loading.

## Top-level OS modules

Platform modules import under full top-level keys — `import win/registry` (an alias of
`std/winreg`; either import satisfies `winreg-*` gating — the `reg-*` spellings remain
legacy aliases — and both spellings appear in `list-modules`), `import linux/systemd`,
`import linux/mounts`, `import linux/libsecret`,
`import darwin/plists`, `import darwin/launchd`, `import darwin/keychain`, `import win/acl`,
`import win/scheduler`, `import win/accounts`, `import win/creds` — alongside `std/*` such as
`std/keychain`, `std/binary`, `std/fs`, `std/regex`, and `std/http`. `list-modules` /
`get-module` / `list-functions` / `get-function` see them under those full keys. See
[OS Modules](/stdlib/os-modules/).
