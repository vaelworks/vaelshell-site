---
title: CLI Options
description: Commands, startup switches, arguments, and exit statuses for vsh.
---

## Commands

| Invocation | Behavior |
| --- | --- |
| `vsh` | Start the interactive REPL. |
| `vsh -c <source>` | Evaluate the supplied source string. |
| `vsh - [args...]` | Read a script from stdin and run it non-interactively; everything after `-` becomes `$args`. |
| `vsh -s [-- args...]` | Read a script from stdin and run it non-interactively; a single leading `--` is consumed, so args after it (even `--dry-run`) become `$args`. |
| `vsh run <file.vsh> [args...]` | Run a script file with subsequent arguments available as script arguments. |
| `vsh <file.vsh> [args...]` | Run a script file (short form of `run`). |
| `vsh check <file.vsh> [--json]` | Read and statically check a script without executing it; `--json` prints all errors as one JSON object (exit 0 if ok, else 2). |
| `vsh inspect <file> [--json]` | Zero-execution inspection: tokenize+parse only, never run the file; `--json` prints the declared surface (functions/typedefs/imports). |
| `vsh trust [path]` / `vsh trust list` / `vsh untrust [path]` | Manage the directory `.vshrc` SHA-256 trust store (see [Profiles and .vshrc](/shell/profiles-and-vshrc/)). |
| `vsh test [paths...] [--filter <glob>] [--json]` | Run tests in explicit paths; with no paths, discover test files recursively from `.`. `--json` prints structured results (exit 0 iff no failures). |
| `vsh complete <line> [--cursor <n>] [--json]` | Print completion candidates, one per line or as JSON records. |
| `vsh lsp` | Start the Language Server Protocol server on stdio. |
| `vsh protect [options] [value]` | Encrypt a value into a VSHP (AES-256-GCM) envelope: from the positional value, stdin (default), `--input-file`/`-i`, or `--input-env`/`-e`; output (base64 envelope, or raw bytes with `--binary`) to stdout or `-o`/`--out-file`; `--prefix`, `--raw`, `--key`/`--key-env` select the output form and key. `--encrypt-env <path>` instead rewrites every `# vaelenv:secret` dotenv entry in place (or to `-o`) as `# vaelenv:encrypted secret`. See [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/#vsh-protect--vsh-unprotect-cli-subcommands). |
| `vsh unprotect [options] [value]` | Decrypt a VSHP envelope (raw VSHP, `vsh:enc:v1:<base64>`, `vshp1:<base64>`, or bare base64) from the positional value, stdin (default), `--input-file`/`-i`, or `--input-env`/`-e`; output to stdout or `-o`/`--out-file`; `--key`/`--key-env` select the key. `--decrypt-env <path>` instead rewrites every `# vaelenv:encrypted secret` dotenv entry back to `# vaelenv:secret` + plaintext (in place, or to `-o`). Refused under `--no-unprotect`. See [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/#vsh-protect--vsh-unprotect-cli-subcommands). |
| `vsh pkg add <spec> [options]` | Add a package; package operations are listed below. |

Script files use the `.vsh` or `.vash` extension — `.vash` avoids collisions with shader files and V scripts — and modules use `.vshm`; `<file.vsh>` above stands for either script extension.

`vsh pkg` supports `add`, `install`, `list`, `update`, `remove`, and `sync`. Package arguments vary by subcommand; for example, `vsh pkg update [name]` and `vsh pkg sync [dir]`.

For `vsh complete`, multiple unquoted line words are joined with spaces. `--cursor <n>` selects the cursor position (default: end of line); `--json` emits candidate records. Completion also accepts startup flags such as `--clean`.

### `vsh protect` / `vsh unprotect`

`vsh protect` and `vsh unprotect` expose the VSHP (AES-256-GCM) envelope engine to shell pipelines and scripts. The input is a positional value, `-i`/`--input-file <path>` (exact raw bytes), or `-e`/`--input-env <VAR>` (the OS environment variable, failing when unset) — these are mutually exclusive (usage error, exit 2) — or **stdin by default**: `protect` trims a single trailing `\r\n`/`\n` unless `--raw` is given, while `unprotect` reads stdin byte-exactly so raw `--binary` output pipes straight through. `vsh protect` prints the base64 envelope plus `\n` (ready to paste into an `export encrypted secret` line or a `# vaelenv:encrypted secret` dotenv entry); `--prefix` emits `vsh:enc:v1:<base64>` instead, and `--binary` emits the raw envelope bytes with no trailing newline. `vsh unprotect` auto-detects raw VSHP, `vsh:enc:v1:<base64>`, `vshp1:<base64>`, or bare base64. Either subcommand accepts `--key <b64>` or `--key-env <VAR>` for a custom key; without one, the per-user master key is used. Output goes to stdout, or to `-o`/`--out-file <path>` (written atomically via a sibling temp file + rename).

```sh
echo "my-token" | vsh protect                       # base64 VSHP envelope
echo "my-token" | vsh protect | vsh unprotect       # prints my-token
vsh protect --input-file secret.txt -o secret.enc   # exact bytes in, atomic file out
MY_TOKEN=... vsh protect --input-env MY_TOKEN -o secret.enc
vsh protect --prefix "my-token"                     # vsh:enc:v1:<base64>
vsh protect --binary --input-file secret.bin > secret.vshp
vsh protect --key "$VSH_KEY_B64" "my-token"
```

For dotenv files, `vsh protect --encrypt-env <path>` rewrites every `# vaelenv:secret` entry to `# vaelenv:encrypted secret` + `[export ]KEY="<base64-VSHP>"` (preserving all unrelated lines verbatim; idempotent on re-run), and `vsh unprotect --decrypt-env <path>` reverses it back to `# vaelenv:secret` + double-quoted plaintext. Output goes to `-o`/`--out-file` when given, otherwise atomically in-place:

```sh
vsh protect --encrypt-env .env
vsh unprotect --decrypt-env .env
vsh protect --encrypt-env .env -o .env.enc
```

Sandbox flags apply as usual: `--readonly-fs` refuses any planned file write (exit 1), `--dry-run` logs the planned write to stderr (`[dry-run] protect --encrypt-env <path> -> <dest> (<N> secret(s))`, `[dry-run] protect -> <path>`, and mirrors) without touching disk, and `--no-unprotect` — on `vsh unprotect` or before the subcommand (`vsh --no-unprotect unprotect ...`) — refuses decryption. Global startup flags may precede the subcommand (`vsh --clean protect ...`). See [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/#vsh-protect--vsh-unprotect-cli-subcommands) for the full reference, including `export encrypted secret`, the `# vaelenv:secret` / `# vaelenv:encrypted secret` dotenv directives, and [Clearing secrets from memory](/stdlib/secrets-protect-and-binary/#clearing-secrets-from-memory).

## Options and flags

| Option | Effect |
| --- | --- |
| `-`, `-s` | Read the script from stdin and run it non-interactively (`vsh - [args...]`, `vsh -s [-- args...]`): never prompts and never enters the REPL (`$IS_INTERACTIVE` is `false`); everything after `-`/`-s` (with a single leading `--` consumed, so `vsh -s -- --dry-run` passes `--dry-run` to the script) becomes `$args`. Malformed UTF-8 on stdin fails cleanly. In this mode `$SCRIPT_DIR` is the cwd (there is no script file). |
| `-h`, `--help` | Print usage and return success. |
| `-V`, `--version` | Print the `vsh` version and return success. |
| `-l`, `--login` | Enable login startup behavior, including profile loading and logout on clean exit. |
| `--rc <file>`, `--rc=<file>` | Use the specified rc file instead of normal rc lookup. |
| `--no-rc`, `--norc` | Suppress rc loading, including directory-scoped `.vshrc` layers. |
| `--no-profile`, `--noprofile` | Suppress profile/logout loading and directory-scoped `.vshrc` layers. |
| `--clean` | Shorthand for `--no-rc --no-profile`. `VSH_CLEAN=1` is equivalent to `--clean`. |
| `--noninteractive`, `--non-interactive` | Never prompt: forces non-interactive mode (`$IS_INTERACTIVE` / `$host.IS_INTERACTIVE` false) and skips untrusted directory `.vshrc` files even on a TTY. |
| `--allow-dir-rc` | Load directory `.vshrc` files without trust for this run. |
| `--error-format=json` (or `--error-format json`) | Machine-readable diagnostics: lex/parse/check/runtime failures print one JSON object (`kind`/`code`/`line`/`col`/`message`/`trace`) to stderr; for runtime errors the `trace` array holds the innermost-first call-stack frames. |
| `--readonly-fs` | Sandbox: block writes, output redirections, mutating commands (`mkdir`/`rm`/`cp`/`mv`/`touch`/`tee`/`ln`/`rmdir`), and `vsh pkg` mutations. |
| `--allow-dir <dir>` (repeatable) | Sandbox: confine reads/writes/`source` to paths inside `<dir>`. |
| `--allow-module <pattern>` (repeatable) | Embedder module policy: only import modules matching `<pattern>` (exact name or `*`/`?` glob, e.g. `std/*`). See "Module access policy" below. |
| `--deny-module <pattern>` (repeatable) | Embedder module policy: never import modules matching `<pattern>`; denied patterns always win over `--allow-module`. See "Module access policy" below. |
| `--no-exec` | Sandbox: block external OS command execution (in-process builtins are unaffected). |
| `--no-unprotect` | Sandbox: disable script-level `unprotect(...)` (`sandbox: unprotect is disabled`; `RunOptions.allow_unprotect = false`); the `with-secrets` block form is refused, but `with-secrets … -- <cmd>` / `secret-env-allow`-listed spawns may still decrypt internally for allowlisted commands (`RunOptions.secret_env_allow`). See [Encrypted environment variables and `with-secrets`](/stdlib/secrets-protect-and-binary/#encrypted-environment-variables-and-with-secrets). |
| `--dry-run` | Sandbox: log `[dry-run] <cmd> <args>` to stderr and return success without performing anything. |
| `--timeout <duration>` | Default external-command timeout (`500ms`, `5s`, `2m`, …); also `timeout(dur, { ... })` in-script. |
| `--no-runtime-types`, `--fast` | Disable optional runtime type validation. Static checking remains a separate behavior. |
| `--posix-fallbacks` | Enable optional POSIX fallback commands. |
| `--` | Treat all following arguments as script arguments. |

Global startup/runtime options are parsed before dispatch. Put `--` before script arguments when an argument might otherwise be interpreted as a `vsh` option. `--filter` also accepts `-f` and `--filter=<glob>` for `vsh test`; `--cursor` accepts `--cursor=<n>` for `vsh complete`.

### Module access policy (embedders)

`--allow-module <pattern>` and `--deny-module <pattern>` (both repeatable) restrict which modules a script may import. Patterns match exact module names (`std/json`, `win/hyperv`, `./local.vsh`) or `*`/`?` globs (`std/*`, `win/*`, `linux/*`, `darwin/*`, `*`). **Denied patterns always win** over allowed ones (fail-closed). The policy is enforced at **every** `import` statement — built-in `std/*`, top-level OS modules, local files, and manifest/package/git dependencies — before anything loads, failing with `sandbox: module '<name>' is not permitted`.

```sh
vsh --allow-module "std/*" --deny-module "std/env" run app.vsh   # std/* except std/env
vsh --allow-module "std/json" --allow-module "std/log" run app.vsh
```

Embedders driving VaelShell through `RunOptions` get the same policy: `allowed_modules: Option<Vec<str>>` (default `.None` = allow all) and `denied_modules: Vec<str>` (default `[]`), with builders `RunOptions.allow_only_modules(list)` / `RunOptions.deny_modules(list)` and the pure predicate `is_module_permitted(opts, mod_name)`.

### Non-interactive stdin scripts (`vsh -` / `vsh -s`)

`vsh - [args...]` and `vsh -s [-- args...]` read the whole script from stdin and run it non-interactively — it never prompts and never enters the REPL (`$IS_INTERACTIVE` is `false`), so it is safe for pipes, CI, and `curl … | vsh -` one-liners. Everything after `-`/`-s` becomes `$args`; a single leading `--` is consumed, which is how a script receives its own flags (for example its `--dry-run`) without `vsh` claiming them first. Malformed UTF-8 on stdin fails cleanly, and `$SCRIPT_DIR` is the cwd in this mode (there is no script file):

```sh
printf 'println "hi $($args[0])"\n' | vsh --clean - hello        # $args = ["hello"]
printf 'println "hi $($args[0])"\n' | vsh --clean -s -- world
curl -fsSL https://example.com/install.vsh | vsh - vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh - vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh -s -- --dry-run vscode
```

Scripts and `-c` do not load the global profile or interactive rc by default. Directory `.vshrc` files load only when their current SHA-256 is trusted (or with `--allow-dir-rc`); see [Profiles and .vshrc](/shell/profiles-and-vshrc/). `--login` or `--rc` explicitly opts into startup behavior for scripts.

## AI agent ergonomics: JSON output & sandboxing

Agents and tooling should prefer structured surfaces over scraping human text. Human text errors print the offending source line with a **caret** (`^`) under the error column and, for unknown commands/functions, **Did you mean** suggestions (up to three close matches, edit distance ≤ 2); both are suppressed under `--error-format=json`.

Runtime errors raised inside user functions, closures, or `source`/`import` loads carry a call stack: `$err.trace` is innermost-first (`"at fn <name> (<file>:<line>)"` frames, plus a top-level `"<file>:<line>"` frame outside any function — see [Control Flow](/reference/control-flow/)). In text mode the CLI prints each frame indented under the error message (`  at fn …`); with `--error-format=json` the same frames appear in the `"trace"` array of the JSON object (empty for lex/parse/check errors).

```sh
vsh check --json src/app.vsh          # {"ok":false,"file":"...","errors":[{"kind","line","col","message"}]} — all errors, exit 0/2
vsh inspect src/app.vsh --json        # declared functions/typedefs/imports; tokenize+parse ONLY, never executes the file
vsh test --json --clean tests/        # {"passed","failed","skipped","total","files":[{...,"results":[...]}]} — exit 0 iff no failures
vsh --no-exec -c 'ls' --error-format=json
# stderr: {"kind":"runtime","code":1,"line":0,"col":0,"message":"sandbox: external command execution is disabled","trace":[]}
vsh trust ~/work/app                  # trust a project .vshrc (SHA-256); vsh trust list / vsh untrust [path]
VSH_CLEAN=1 vsh --readonly-fs --dry-run --timeout 5s -c 'println $IS_INTERACTIVE'   # false
```

The sandbox flags (`--readonly-fs`, `--allow-dir`, `--no-exec`, `--dry-run`, `--timeout`) are also `RunOptions` fields (`readonly_fs`, `allow_dirs`, `no_exec`, `dry_run`, `timeout_ms`, all safe-defaulted off). `$IS_INTERACTIVE` mirrors `$host.IS_INTERACTIVE`.

For agent sessions, `--no-unprotect` is also a `RunOptions` field: `allow_unprotect: bool` (default `true`; `false` blocks script-level `unprotect(...)` with `sandbox: unprotect is disabled`) plus `secret_env_allow: Map<str, Vec<str>>` (default empty; the per-command allowlist for encrypted `vsh:enc:v1:…` environment variables, managed at runtime by `secret-env-allow` / `secret-env-revoke` / `secret-env-list`). An embedder or host can preset that allowlist (e.g. `gh` may receive `GH_TOKEN`) so an agent under `--no-unprotect --allow-dir <dir>` can run the allowlisted command — which receives the decrypted value with output redacted — without ever being able to `unprotect` or read the secret itself. See [Encrypted environment variables and `with-secrets`](/stdlib/secrets-protect-and-binary/#encrypted-environment-variables-and-with-secrets).

## Exit statuses

| Status | Meaning |
| --- | --- |
| `0` | Success; also returned for help/version and a successful check. |
| `1` | Runtime/evaluation failure, unreadable or invalid-UTF-8 script, or failing test run. |
| `2` | CLI usage error (for example a required argument is missing) or a failed static check. |
| Script status | A script's `exit` status or returned process status is propagated; command-not-found errors use code `127` in the language runtime. |

The `vsh test` command returns `1` when any test fails and `0` otherwise. `vsh check` returns `2` for lexer, parser, or checker diagnostics; an unreadable file returns `1`.
