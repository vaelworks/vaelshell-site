---
title: Control Flow
description: Branching, iteration, pipelines, redirection, and structured errors.
---

## Conditionals and selection

Use `if`, `else if`, and `else`. `elif` and `elseif` are not valid spellings.

```vsh
if ($mode == "fast") {
  println "fast"
} else if ($mode == "safe") {
  println "safe"
} else {
  println "other"
}
```

`switch` accepts a bare or parenthesized subject. Cases can use comma-separated labels and either a colon or a block form. Use `break` to stop and `fallthrough` to continue into the next case.

```vsh
switch ($kind) {
  case "source", "script":
    println "code"
    break
  case "text" { println "document" }
  default { println "other" }
}
```

`match` is an expression. `_` is the fallback pattern. A ternary expression uses `condition ? yes : no`.

```vsh
let label = match ($status) {
  200 => "ok"
  404, 410 => "missing"
  _ => "error"
}
let active = $count > 0 ? true : false
```

## Loops

`for` iterates lists, slices, and ranges. With two names, the first receives the index and the second the element:

```vsh
for item in $items {
  println $item
}

for i, item in $items[0:10] {
  println "$i: $item"
}

for n in 0..10 {
  println $n
}
```

`0..10` is half-open; `0..=10` includes 10. `while (condition) { ... }` repeats while the condition is true. `break` exits the current loop and `continue` advances to its next iteration.

## Pipelines and logical chaining

The pipeline operator `|` passes a command's or function's output to the next stage. Functions can receive piped data through `@in`, the first unbound parameter, or matching record fields. See [Functions and Attributes](/reference/functions-and-attributes/).

`&&` runs the next command when the prior status is zero; `||` runs it when the prior status is non-zero. `!` negates command exit status.

```vsh
build && test || println "a command failed"
```

## Redirection

| Operator | Effect |
| --- | --- |
| `>` | Redirect stdout, replacing the target. |
| `>>` | Append stdout. |
| `<` | Read stdin from a file. |
| `2>` / `2>>` | Redirect or append stderr. |
| `&>` / `&>>` | Redirect or append stdout and stderr together. |
| `2>&1` / `1>&2` | Duplicate stderr to stdout / stdout to stderr. |
| `<<<` | Supply a here-string as input. |
| `<<EOF`, `<<'EOF'` | Supply a here-document; quoted delimiter form suppresses interpolation. |

## Errors and results

A non-zero command status becomes an `error` record with `message`, `code`, and `trace`. `try` with `catch` handles an error inline:

```vsh
try {
  git push origin dev
} catch (err) {
  println "failed ($err.code): $err.message"
}
```

Standalone `try` (without `catch`) evaluates to `result[T, error]`. Construct result values directly with `ok(value)` and `fail(error)`:

```vsh
let attempt = try { is-file "README.md" }
let success = ok(true)
```
