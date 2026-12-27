---
title: Testing Scripts and Modules
description: Write named VaelShell tests, assert behavior, filter the test run, and check code in CI.
---

# Test scripts and modules

VaelShell registers named tests with `test <name> { ... }`; the CLI discovers
`*_test.vsh` and `*.test.vsh` files when no paths are specified. Keep tests
small and give each one a name that can be selected by `--filter`.

## 1. Put testable logic in a script

Create `math.vsh`:

```vsh
fn add(left: long, right: long) long {
  $left + $right
}
```

Create `math_test.vsh` in the same directory. Import `std/assert` for its
assertions. `ok` and `fail` take a boolean condition; `assert-throws` accepts a
block and optionally a block predicate or message.

```vsh
import std/assert
source "math.vsh"

test "add returns the sum" {
  assert-equal(add(2, 3), 5)
}

test "values differ" {
  assert-not-equal(add(2, 3), 6)
}

test "type and null checks" {
  assert-type(add(1, 1), "long")
  assert-null(null)
  assert-not-null("ready")
  ok(add(1, 2) == 3, "addition should work")
  fail(add(1, 2) == 4, "unexpected sum")
}

test "bad type is rejected" {
  assert-throws({ add("two", 3) })
}

test "platform-only integration" --skip ($host.OS_FAMILY != "windows") {
  // Put Windows-specific integration work here.
  ok(true)
}
```

Use `--skip condition` when the test is inapplicable in the current
environment. A skipped test is reported as skipped, not passed. Test bodies run
in the current evaluator; avoid irreversible integration side effects.

## 2. Run tests locally

```sh
vsh test
vsh test math_test.vsh
vsh test --filter 'add*'
vsh test math_test.vsh --filter '*type*'
```

`--filter` accepts a case-sensitive glob: `*` matches any run of characters
and `?` matches one character. The CLI returns a non-zero status if any test
fails, which makes it suitable for automation.

## 3. Check scripts before executing them

`vsh check` validates syntax, definite assignment, type hints, and known
function signatures without running external commands:

```sh
vsh check math.vsh
vsh check math_test.vsh
```

## 4. Add the checks to CI

Run the same commands from the project root in the CI job after installing
VaelShell. Do not use `vsh run` as a substitute for static validation.

```sh
vsh check math.vsh
vsh check math_test.vsh
vsh test
```

Add additional test paths explicitly when the repository's naming convention
does not match the automatic `*_test.vsh` / `*.test.vsh` discovery patterns.

## 5. Get machine-readable results

For CI logs and agents, ask for JSON instead of scraping text (exit codes are unchanged):

```sh
vsh check --json math.vsh          # all static errors as one object; exit 0 ok / 2 failed
vsh inspect math.vsh --json        # declared surface only; the file is never executed
vsh test --json                    # {"passed","failed","skipped","total","files":[...]}; exit 0 iff no failures
vsh --no-exec --readonly-fs --timeout 5s test   # sandboxed test run
```

See [Testing and Assert](/stdlib/testing-and-assert/) and [CLI Options](/getting-started/cli-options/).
