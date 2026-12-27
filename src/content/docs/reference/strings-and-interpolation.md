---
title: Strings and Interpolation
description: Quote styles, escape sequences, interpolation forms, and command text rules.
---

## Quote styles

All three string forms can span multiple lines.

| Form | Interpolation | Escapes |
| --- | --- | --- |
| `'...'` | No; literal text | None |
| `"..."` | Yes | Supported escape sequences |
| `` `...` `` | Yes | Supported escape sequences; double quotes need no escaping |

Double-quoted and backtick strings support `\n`, `\r`, `\t`, `\a`, `\b`, `\f`, `\v`, `\e` (ESC), `\0`, `\\`, `\"`, `\$`, `` \` ``, `\xHH`, `\uHHHH`, and `\u{...}`. The `\u` forms represent Unicode scalar values.

## Interpolation

Interpolation applies inside double-quoted and backtick strings. A bare `$name` accesses a variable (with environment fallback), and `$record.field` traverses record fields.

| Form | Meaning |
| --- | --- |
| `$var`, `$record.prop` | Variable or field access. |
| `${VAR}` | Environment variable expansion. |
| `${VAR:-def}` | Use `def` when unset or empty. |
| `${VAR:=def}` | Use and assign the default when unset or empty. |
| `${VAR:+alt}` | Use `alt` when set and non-empty. |
| `${VAR:?msg}` | Require a set, non-empty value; report `msg` on failure. |
| `$[record.'my prop']` | Bracketed access for keys containing spaces/special characters. |
| `$[record.prop:'fmt']` | Access with type-aware formatting. |
| `$(expr)` | Evaluate an expression, command, or function and substitute its result. |
| `$({ ... })` | Evaluate a block and substitute its result. |

The `${...}` forms are environment-variable expansion; they are not the syntax for local variables.

```vsh
let person = { name: "Ada", "my prop": "value" }
println "Hi, $person.name"
println "Field: $[person.'my prop']"
println "Count: $[person.count:'%04d']"
println "Total: $({ let n = 4 + 7; $n })"
```

`$(...)` is also valid outside strings and may contain a command:

```vsh
let current = $(pwd)
```

## Command continuations and argument escaping

A backslash at the end of a physical command line joins the next line. This works for long commands, pipelines, and logical chains:

```vsh
git log --oneline \
  | grep fix \
  && echo "found fixes" \
  || echo "none"
```

Within an unquoted command argument, backslash escapes the next character, allowing spaces or shell punctuation to be literal:

```vsh
echo my\ file.txt
echo \$literal
```

## Comments, separators, and returns

VaelShell supports `//` line comments, `#` line comments at token boundaries, `/* ... */` block comments, and a first-line `#!` shebang. A semicolon separates statements on one line. The last expression in a function or block is returned implicitly; `return value` makes a return explicit or early. `exit`, `exit code`, and `exit(code)` terminate the script with a status.
