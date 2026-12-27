---
title: Variables and Environment
description: Binding forms, definite assignment, variable references, and process environment access.
---

## Declarations and assignment

| Form | Mutability and behavior |
| --- | --- |
| `var x = value`, `var x: T = value` | Mutable binding, inferred or explicit type. |
| `var x: T` | Mutable but uninitialized; assign before reading unless `T` is nullable. |
| `let x = value`, `let x: T = value` | Immutable binding. |
| `let x: T` | Immutable, assigned exactly once before reading unless nullable. |
| `const X = value` | Parse/check-time constant; initializer must be constant. |
| `x := value` | Shorthand mutable declaration with inferred type and initial value. |

The checker reports use before definite assignment. A nullable declaration such as `var maybe: string?` defaults to `null`; `T?` accepts either `T` or `null`.

## `$` references and environment fallback

Use `$` to distinguish values from command names, flags, and paths in command syntax and interpolated strings:

```vsh
let message = "hello"
println $message
println "$message"
```

`$name` resolves a local `var`, `let`, or `const` first. If no local binding exists, it falls back to the process environment and yields a string or `undefined`. Local identifiers are conventionally lowercase; environment names are conventionally uppercase. A local binding can shadow an environment variable.

Use `$env.NAME` (or `env.NAME` in expression contexts) to explicitly access the environment even when a local name shadows it:

```vsh
let HOME = "local value"
println $HOME
println $env.HOME
```

## Export, unset, and command-scoped overrides

`export` sets a process environment variable and accepts string values only. `unset` removes one:

```vsh
export APP_MODE = "test"
export GREETING := "hello"
unset GREETING
```

A quoted `"KEY=VALUE"` prefix sets an environment override only for that child command:

```vsh
"APP_MODE=build" some-command --check
```

The override does not export a persistent binding into the parent evaluator.

## Reserved globals

These names have runtime-defined meanings and should be treated as reserved:

| Global | Purpose |
| --- | --- |
| `$env` | Process environment map. |
| `$host` | Read-only host/platform and VaelShell version/configuration information. |
| `$globals` | Shared mutable global record; `$globals.args` and `$globals.host` are read-only. |
| `$args` | Top-level script arguments; inside a function, raw arguments passed to that call. |
| `$SCRIPT_DIR`, `$SCRIPT_FILE` | Current script/source/module path and parent directory. |
| `$PWD`, `$CWD` | Current and working directory values, updated by directory operations. |
| `$LAST_EXIT_CODE` | Most recent command exit status; also reflected in `$env.LAST_EXIT_CODE`. |
| `$IS_INTERACTIVE` | Top-level read-only bool mirroring `$host.IS_INTERACTIVE` (false under `--noninteractive`). |
| `builtin:<name>` | Explicit access to a builtin, bypassing aliases, user functions, and PATH tools. |

The `env`, `host`, and `builtin` namespaces are reserved. `builtin:<name>` is useful when a function or external command has the same name as a builtin.
