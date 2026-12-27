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
| `<<EOF` | Here-document as stdin/value (interpolated). |
| `<<'EOF'`, `<<"EOF"` | Literal here-document (no interpolation). |
| `<<-EOF` | Here-document with leading tabs stripped from body and closing delimiter. |

## Errors and results

A non-zero command status becomes an `error` record with `message`, `code`, and `trace`. `try` with `catch` handles an error inline:

```vsh
try {
  git push origin dev
} catch (err) {
  println "failed ($err.code): $err.message"
}
```

A runtime error raised inside a user function (call-style `f(...)` or command-style `f args`), a
closure, or a `source`/`import` load carries a real call stack in its `trace`: `$err.trace` inside
`catch (err) { … }` is the innermost-first list of frame strings — `"at fn <name> (<file>:<line>)"`
for function frames, plus a top-level `"<file>:<line>"` frame for errors outside any function:

```vsh
try {
  inner
} catch (err) {
  for frame in $err.trace { println $frame }   // innermost first
}
```

Standalone `try` (without `catch`) evaluates to `result[T, error]`. Construct result values directly with `ok(value)` and `fail(error)`:

```vsh
let attempt = try { is-file "README.md" }
let success = ok(true)
```

## Collection pipelines

Global builtins work in call and pipeline forms (`map(list, { |x| ... })` / `$list | map { |x| ... }`):

| Builtin | Behavior |
| --- | --- |
| `map` | Transform each element with a block |
| `reduce(list, init, { \|acc, x\| ... })` | Fold with an initial accumulator |
| `sort-by(list, field_or_block, --desc?)` | Sort by record field, closure key, or the values themselves |
| `unique(list)` | First-seen order, deep equality |
| `keys(record)` / `values(record)` | Record keys / values |
| `reverse(list_or_string)` | Reversed list or string |
| `flatten(list)` | Recursively flattened list |
| `take(list, n)` / `skip(list, n)` | First *n* / drop first *n* |

```vsh
let total = [1, 2, 3] | reduce 0 { |acc, x| $acc + $x }
let names = $users | sort-by "name" | map { |u| $u.name }
```

## Deferred cleanup: `defer` / `on-exit`

`defer { ... }` runs its block LIFO when the enclosing block/function/script exits — including when an error unwinds through it. `on-exit({ ... })` registers LIFO handlers that run when the script exits.

```vsh
defer { println "cleanup" }   // LIFO, even on error unwind
on-exit { println "bye" }
```

## Error carets and suggestions

Text-mode lex/parse/check errors print the offending source line with a caret (`^`) under the error column; unknown command/function errors suggest up-to-three close matches (**Did you mean: ...**, edit distance ≤ 2). Both are suppressed under `--error-format=json`. See [CLI Options](/getting-started/cli-options/).
