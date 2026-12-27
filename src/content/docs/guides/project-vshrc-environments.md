---
title: Project .vshrc Environments
description: Layer project-local environment, helper functions, and completion with directory-scoped .vshrc files.
---

# Configure project-scoped environments

Directory `.vshrc` files let a project set environment variables and define
helpers only while a VaelShell evaluator is in that directory tree. Layers load
from ancestors to the current directory and unload in reverse order.

## 1. Create a project and child directory

```sh
mkdir -p sample-app/tools
cd sample-app
```

## 2. Add the project-level layer

Create `sample-app/.vshrc`. Exports affect the current VaelShell evaluator;
they are not written back into the parent operating-system shell.

```vsh
export APP_ENV := "development"
export APP_ROOT := "$PWD"

fn app-root() string {
  $APP_ROOT
}

register-completer "app" { |ctx|
  ["build", "check", "deploy", "test"]
}
```

Entering the directory prompts the first time: `Untrusted .vshrc at <path>. [t]rust / [o]nce / [v]iew / [d]eny?` — `t` trusts its current SHA-256 persistently, `o` loads once for this session, `v` views the file and re-prompts, `d` (or anything else/EOF) denies for this session. Trust it ahead of time (e.g. for CI) with `vsh trust <dir>`; inspect with `vsh trust list`; revoke with `vsh untrust [path]`. Non-interactive runs never prompt: an untrusted layer is skipped with a stderr notice (or loaded with `--allow-dir-rc`). Any edit to the file invalidates its stored SHA-256 until re-trusted. See [Profiles and .vshrc](/shell/profiles-and-vshrc/). Once trusted (or allowed), the helper and completer are available in the REPL, `vsh -c`, and script evaluators.

```sh
cd sample-app
vsh -c 'println "$APP_ENV"; println "$(app-root)"; println "$(complete-line "app de")"'
```

## 3. Add a nested override

Create `sample-app/tools/.vshrc` to specialize the child directory. This
overrides the parent value and registers a narrower completer for the same
command.

```vsh
export APP_ENV := "tools"

fn tool-root() string {
  "$APP_ROOT/tools"
}

register-completer "app" { |ctx| ["check", "test"] }
```

From `sample-app/tools`, verify that the innermost layer wins:

```sh
cd tools
vsh -c 'println "$APP_ENV"; println "$(tool-root)"; println "$(complete-line "app ")"; println "$(complete-line "app de")"'
```

The result includes the inherited project helper, the child helper, and only
the nested completer's matching candidates for `app`.

## 4. Verify LIFO rollback

Use one interactive `vsh` process so directory changes happen in the same
evaluator. The child layer unloads first when leaving `tools`, restoring the
parent value and completer; leaving the project then removes the project
additions.

```sh
vsh
```

At the REPL:

```vsh
cd sample-app
println "$APP_ENV"
cd tools
println "$APP_ENV"
cd ..
println "$APP_ENV"
println "$(complete-line "app de")"
cd ..
println "$APP_ENV"
println "$(complete-line "app ")"
```

After the first `cd ..`, `APP_ENV` is `development`, and `app de` again offers
`deploy`. After leaving the project, the value added by the project is removed
(a pre-existing value, if any, is restored), and the project's completer is no
longer registered. Changes are unwound innermost-first, including environment
variables, root variables, functions, aliases, and registered completers.

## 5. Bypass project configuration

Use `--clean` when a command must ignore profiles and all rc layers, including
directory `.vshrc` files:

```sh
vsh trust sample-app          # persist SHA-256 trust for sample-app/.vshrc
vsh trust list                   # show trusted paths
vsh untrust sample-app/.vshrc    # revoke
vsh --allow-dir-rc -c 'println "$APP_ENV"'   # load without stored trust, this run only
vsh --clean -c 'println "$APP_ENV"'          # prints undefined; no rc/dir-rc loaded (VSH_CLEAN=1 is equivalent)
```

`--no-rc` and `--no-profile` also suppress directory layers. Ordinary scripts
and `-c` load applicable directory `.vshrc` files only when trusted (SHA-256
trust store), with `--allow-dir-rc`, or after a `[o]nce`/`[t]rust` answer;
`--noninteractive` suppresses all prompts and skips untrusted files.
