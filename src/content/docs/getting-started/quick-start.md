---
title: Quick Start
description: Run scripts, transform structured data, define functions, and use the REPL.
---

## Run source and files

Put VaelShell source in `hello.vsh` (scripts may also use the `.vash` extension — `.vash` avoids collisions with shader files and V scripts; modules use `.vshm`), then run or check it:

```vsh
println "hello, $env.USER"
```

```sh
vsh hello.vsh
vsh -c 'println "hello from -c"'
vsh check hello.vsh
```

`vsh check` reports syntax and static-checking problems without running the script's commands.

You can also pipe a script in on stdin — `vsh - [args...]` and `vsh -s [-- args...]` run it non-interactively (never entering the REPL, `$IS_INTERACTIVE` is `false`) and pass everything after `-`/`-s` as `$args` (a single leading `--` is consumed, so a script can receive its own flags). That makes `curl <url> | vsh -` one-liners work:

```sh
printf 'println "hi $($args[0])"\n' | vsh --clean - hello        # $args = ["hello"]
printf 'println "hi $($args[0])"\n' | vsh --clean -s -- world
curl -fsSL https://example.com/install.vsh | vsh - vscode neovim vim
```

In stdin mode `$SCRIPT_DIR` is the cwd (there is no script file), and malformed UTF-8 on stdin fails cleanly. See [CLI Options](/getting-started/cli-options/) for the full flag table.

## Variables and environment

Bindings are referenced with `$` in command arguments and interpolated strings. `export` writes a string into the process environment:

```vsh
let greeting = "hello"
var count: long = 1
count = $count + 1
export APP_MODE = "development"

println "$greeting: $count ($APP_MODE)"
```

## Parse JSON and use a pipeline

Import the JSON module, parse JSON text into VaelShell data, filter a list, and join the selected values:

```vsh
import std/json

let users = '[{"name":"Ada","active":true},{"name":"Lin","active":false}]' | parse-json
let names = $users | where { |user| $user.active } | join ", "
println $names
```

`parse-json` returns native values (records, lists, and primitives), so a parsed record's fields can be accessed with dot syntax.

## Define and call a typed function

Attributes may appear on separate lines or alongside a parameter. `@index(0)` fixes the first positional parameter index; `@alias("n")` adds a short command-style option alias.

```vsh
fn greet(
  @index(0)
  @alias("n")
  name: string = "world"
) string {
  "hello, $name"
}

greet --name "Ada"       // command style
let message = greet("Ada") // expression style
println $message
```

The command form accepts option flags; the expression form uses ordinary function-call syntax. Both use the same parameter types and defaults.

## Protect a secret value

Secret values are redacted when printed. Honest framing: a `secret` is a leak-avoidance guardrail — it masks output, avoids needless copies, and `clear-all` zeroes it in place — **not a cryptographic enclave**; the plaintext lives in ordinary process memory, so the OS keychain is the protection boundary. `unprotect` explicitly reads the underlying value; avoid printing that result unless disclosure is intended. For encrypted-at-rest values use the global `protect`/`unprotect` AES-256-GCM VSHP envelopes and `std/binary` — see [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/).

```vsh
let token: secret = secret("example-token")
println $token                  // *******
let revealed = unprotect($token)
```

## Start the REPL

Run `vsh` with no command or file to start the interactive REPL:

```sh
vsh
```

At the prompt, enter VaelShell statements directly. Use `vsh --clean` to start without profile, rc, or directory-scoped `.vshrc` startup files.
