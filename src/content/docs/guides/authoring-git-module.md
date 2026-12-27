---
title: Authoring a Git Module
description: Structure, validate, synchronize, tag, and consume a versioned VaelShell module hosted on GitHub.
---

# Author and publish a Git module

A VaelShell module is a directory containing `module.vshm` and the flat `.vsh`
files listed by its `files` field. Export public functions and values in those
files; keep implementation helpers private.

## 1. Create the module files

Use this layout:

```text
acme-tools/
├── module.vshm
├── helpers.vsh
└── tools.vsh
```

Create `helpers.vsh`:

```vsh
fn normalize-name(value: string) string {
  $value
}
```

Create `tools.vsh`:

```vsh
export fn greet(name: string) string {
  "hello, $(normalize-name $name)"
}

export let default-name = "world"
```

Files listed in the manifest share module-private declarations. `normalize-name`
is private; `greet` and `default-name` are exported.

## 2. Write the manifest and declare typed dependencies

Create `module.vshm`. Dependency entries use `type: "std"`, `"github"` (or
`"gh"`), `"git"`, and `"path"` (or `"local"`). Version strings can be exact
versions or SemVer ranges.

```vsh
export module {
  name: "mod",
  version: "1.0.0",
  dep: [
    { type: "std", name: "std/json", version: "^0.1.0" },
    { type: "github", repo: "acme/shared", version: "^1.0.0" },
    { type: "path", path: "../local-helper", version: ">=0.5.0" }
  ],
  files: [
    "helpers.vsh",
    "tools.vsh"
  ],
  functions: [],
  vars: []
}
```

The explicit `functions` and `vars` lists are strict public allowlists. Run
`vsh pkg sync` after changing exports to regenerate them from the listed files.
Omitting or leaving a list empty lets exported declarations be discovered
automatically by module loading; `sync` writes the explicit lists.

## 3. Check and synchronize before publishing

Run the checker on every module source file, then synchronize the manifest:

```sh
vsh check helpers.vsh
vsh check tools.vsh
vsh pkg sync .
```

`vsh pkg sync` reads the declared `files`, scans `export fn` and exported
`let`/`var`/`const` declarations, and rewrites the manifest's `functions` and
`vars` allowlists. Review the resulting manifest and test the module with a
small consumer script before release.

## 4. Publish a SemVer tag

Commit the module files in the Git repository, then create and push a release
tag. `vsh pkg add` checks out the named Git ref; use a concrete tag such as
`v1.0.0`.

```sh
git add module.vshm helpers.vsh tools.vsh
git commit -m "Release mod 1.0.0"
git tag v1.0.0
git push origin main
git push origin v1.0.0
```

## 5. Install and import the module

In a consumer project, install the tagged GitHub module, then import the
installed module with a compatible range:

```sh
vsh pkg add gh:acme/repo@v1.0.0
```

```vsh
import acme/mod@^1.0.0

println "$(greet "VaelShell")"
println $default-name
```

The import path is the installed module name (`acme/mod` in this example);
adjust the manifest `name` and package path to match the namespace your project
uses. `@^1.0.0` selects the highest installed version satisfying that range.
The package manager installs under `$VSH_MODULES_DIR` when set, otherwise
`~/.vsh/modules/`.
