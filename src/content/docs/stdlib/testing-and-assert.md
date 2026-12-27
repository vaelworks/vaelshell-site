---
title: Testing and Assert
description: Register and run VaelShell tests and use standard assertions.
---

VaelShell tests are named blocks registered with the evaluator and run by its test runner.
Assertions raise failures that the runner reports; a failed assertion is not a false return value.

## Declaring and running tests

`test <name> [--skip [cond]] { ... }` registers a test block. The optional skip condition lets a
test be skipped conditionally. `run-tests [filter]` runs registered tests, optionally filtering
names.

```vsh
import std/assert
test "addition" { assert-equal(2 + 2, 4) }
run-tests
```

From the CLI, `vsh test [paths...] [--filter <glob>]` runs tests in supplied paths; the filter is
a glob rather than a regular expression.

```sh
vsh test tests --filter '*path*'
```

## Assertions

Import `std/assert` for:

| Assertion | Meaning |
| --- | --- |
| `ok(condition, message?)` | Require a truthy/success condition |
| `fail(condition, message?)` | Require the condition to be false |
| `assert-equal(left, right, message?)` | Require deep strict equality |
| `assert-not-equal(left, right, message?)` | Require values to differ |
| `assert-throws(action, match?, message?)` | Require a throw; optionally match the error |
| `assert-null(value, message?)` / `assert-not-null(...)` | Check explicit nullness |
| `assert-type(value, type, message?)` | Check the runtime type |

The optional message supplies diagnostic context. State expected contracts directly so test output
identifies the violated condition.
