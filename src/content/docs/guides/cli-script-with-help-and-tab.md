---
title: CLI Script with Help and Tab Completion
description: Build, document, validate, and exercise a typed VaelShell command-line script.
---

# Build a CLI script with help and completion

This recipe creates a small deployment command. Keep parameter metadata next to
the signature: `std/help`, completion, and command-style flag parsing all use it.

## 1. Create the executable script

Save as `deploy.vsh`. The `@index(0)` parameter is the first positional
argument; `@in` routes pipeline input to `manifest`; `@alias` adds a short flag;
and `@tab` supplies completion candidates. `@help` and repeatable `@example`
describe the function and its parameters.

```vsh
#!/usr/bin/env vsh
import std/help

@help("Validate a deployment request and print its target.")
@example("deploy.vsh prod --manifest release.json")
fn deploy(
  @help("Target environment.")
  @alias("e")
  @index(0)
  @tab({ |ctx| ["dev", "stage", "prod"] })
  environment: string,
  @help("Manifest path; may also be piped in.")
  @alias("m")
  @in
  manifest: string = "deploy.json"
) string {
  "target=$environment manifest=$manifest"
}

if ($args.len() > 0 && $args[0] == "--help") {
  help deploy
} else {
  println "$(deploy $args)"
}
```

Run the function directly if you want to see help rather than invoke the script
body. The script above demonstrates call binding; a typical command invocation
is:

```sh
vsh run deploy.vsh prod --manifest release.json
```

Command-style calls accept `--environment value` / `-e value` and
`--manifest value` / `-m value`; expression-style calls use named arguments.
Piped input binds to `manifest` because it is marked `@in`, unless an explicit
argument is supplied.

## 2. Inspect generated help

`std/help` exports `help` and `help-info`. The focused parameter form accepts
the full parameter name or its short alias.

```vsh
import std/help
help
help deploy
help deploy --param environment
help deploy -p m
let metadata = help-info deploy
println $metadata.signature
```

For CLI usage, put the same commands in a small `help.vsh` that sources or
duplicates the declarations, or use the script's `--help` dispatch. `help` is
a VaelShell builtin after importing `std/help`, not a separate `vsh help`
subcommand.

## 3. Exercise completion without executing the command

`complete-line` returns candidate records with `text`, `description`, and
`kind`. The CLI prints candidate text by default; add `--json` to retain records.

```vsh
import std/help
@tab({ |ctx| ["dev", "stage", "prod"] })
fn deploy(@index(0) environment: string) string { $environment }

let targets = complete-line("deploy pr")
let flags = complete-line("deploy --")
```

```sh
vsh complete 'deploy pr'
vsh complete 'deploy --' --json
vsh complete 'deploy --environment pr' --cursor 25
```

The first query should offer `prod`; the second lists flag names. To test an
external command handler, register it before calling `complete-line`:

```vsh
register-completer "git" { |ctx| ["checkout", "cherry-pick", "commit", "status"] }
let choices = complete-line("git ch")
unregister-completer "git"
```

## 4. Check before running

`vsh check` parses and statically validates the file without executing commands.
Then run it with a realistic argument and verify output.

```sh
vsh check deploy.vsh
vsh run deploy.vsh prod --manifest release.json
```

Use `vsh check` in the edit loop: an unknown function, invalid type, or malformed
attribute should be fixed before external work can run. Completion queries are
safe probes; they do not execute the completed command.
