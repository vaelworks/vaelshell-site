---
title: Functions and Attributes
description: Function signatures, command and expression calls, pipeline binding, and closures.
---

## Declarations and call styles

Declare a function with `fn`, parameters, an optional return type, and a block. The block's final expression is returned implicitly; `return` can be used for an explicit or early return.

```vsh
fn greet(name: string = "world") string {
  "hello, $name"
}
```

Functions have two call styles using the same signature, type checks, and defaults:

```vsh
greet --name "Ada"          // command style
let message = greet("Ada")  // expression style
let default_message = greet()
```

Command style supports positional arguments, `--option value`, `--option=value`, and short/long boolean flags (`-b`, `--beta`, `--no-beta`). Expression style uses comma-separated positional or named arguments (`greet(name: "Ada")`).

## Parameters

Parameters can have default expressions, union types, and rest/spread collection:

```vsh
fn append<T>(items: list[T], value: T) list[T] {
  $items += $value
  $items
}

fn collect(...items: list[string]) list[string] {
  $items
}
```

Use `T1 | T2` for a union type. A rest parameter collects additional arguments into a `list[string]` here.

## Function and parameter attributes

Attributes use `@name` syntax without square brackets. They may be placed vertically on their own lines or horizontally before the annotated declaration/parameter.

| Attribute | Where | Purpose |
| --- | --- | --- |
| `@alias("x")` | Parameter | Short command-style option alias. |
| `@index(0)` | Parameter | Positional argument index. |
| `@in` | Parameter | Explicit pipeline input binding; at most one parameter per function. |
| `@help("text")` | Function or parameter | Help text. |
| `@desc("text")` | Function or parameter | Description text. |
| `@example("...")` | Function | Repeatable usage example. |
| `@tab(expr)` | Parameter | Completion candidates from a list, block, closure, or function reference. |

```vsh
fn deploy(
  @help("target environment")
  @alias("e")
  @tab({ |ctx| ["dev", "prod"] })
  env: string,
  @index(1) @alias("m") mode: string = "fast"
) string {
  "$env/$mode"
}

@help("Return a greeting")
@example("greet --name Ada")
fn greet(@index(0) @alias("n") name: string) string { "hello, $name" }
```

`@tab` handlers receive completion context when called and provide candidate strings or records. Completion is shared by the REPL, `complete-line`, and `vsh complete`. The TextMate grammar highlights `@tab` and the `defer` keyword (see [Control Flow](/reference/control-flow/) for `defer { ... }` / `on-exit({ ... })`).

## Pipeline input

With `@in`, piped input binds to that parameter even if it is not first. Without it, a non-record value binds to the first unbound parameter; a record binds fields to parameters with matching names. Explicit call arguments take precedence over piped values.

```vsh
fn summarize(
  @alias("f") format: string = "short",
  @in input: string = ""
) string {
  "$format: $input"
}

echo "ready" | summarize --format full
```

## Raw arguments and blocks

Every function has `$args`, the list of raw arguments supplied to the call. A function declared with an empty parameter list accepts arguments for manual parsing:

```vsh
fn show-raw() {
  for arg in $args { println $arg }
}
show-raw --mode fast
```

Blocks are first-class closures and can capture outer bindings. A parameterized block uses `{ |parameter| ... }`:

```vsh
let threshold = 10
let selected = [3, 12, 20] | where { |n| $n > $threshold }
let names = $selected | join ","
let has_twelve = $selected | contains { |n| $n == 12 }
```

Common collection pipeline functions include `where`, `contains`, `index-of`, and `join`.

## Command resolution

When a command-style call executes, VaelShell resolves the command in this order:

1. In-scope user functions and builtins.
2. An executable found on `PATH` or at an explicit path.
3. Optional POSIX fallback utilities.
4. Command-not-found error with status `127`.

POSIX fallbacks are disabled by default on Unix and enabled by default on Windows; `--posix-fallbacks` enables them explicitly. `builtin:<name>` bypasses functions, aliases, and PATH resolution to select a builtin.
