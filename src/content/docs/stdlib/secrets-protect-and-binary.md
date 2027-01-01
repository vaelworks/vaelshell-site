---
title: Secrets, protect/unprotect, and Binary
description: Honest secret handling, AES-256-GCM VSHP envelopes, std/binary codecs, and the uniform keychain.
---

## Honest secret framing

A `secret` / `secret[string]` / `secret[byte]` value is a **leak-avoidance guardrail, not a
cryptographic enclave**. It masks output by default (`*******` on print/serialize), avoids
needless copies, and `.clear()` / `clear-all` zero its bytes in place — but the plaintext
lives in ordinary process memory while the value exists. Treat `unprotect`/`clear-all`
discipline and OS keychain storage, not the `secret` type itself, as the protection
boundary. Keychain FFI paths zeroize their temporary buffers.

```vsh
var tok: secret = secret("my-token")
println $tok                  // *******
println "$(unprotect $tok)"   // my-token — deliberate, explicit reveal
clear-all $tok                // zeroes in place
```

## `protect` / `unprotect` — AES-256-GCM VSHP envelopes

`protect` and `unprotect` are global builtins (function-call, command, and pipeline forms)
that encrypt values into a self-contained **AES-256-GCM** envelope (pure-Blood
FIPS 197 / SP 800-38D implementation; SHA-256, HMAC-SHA256, PBKDF2-HMAC-SHA256, and
HKDF-SHA256 verified against NIST/RFC vectors). A string encrypts as payload type 1 and
returns `"vshp1:" + base64(envelope)`; a `binary` value (payload type 2) returns the raw
envelope bytes; a `secret` returns the corresponding form.

```vsh
import std/binary
let enc = protect("my-token", --key "correct horse", --iterations 1000)  // "vshp1:<base64>"
let tok = unprotect($enc, --key "correct horse")                            // "my-token"
let blob = protect(bytes-from("raw"), --key "k", --chunk-size 64)           // binary envelope
let raw = unprotect($blob, --key "k")                                       // binary "raw"
```

`unprotect` is backwards compatible: a `secret` simply unmasks to string/binary. A
`binary` envelope or `"vshp1:..."` string (raw base64 also accepted) is parsed, decrypted,
and authenticated; corruption, a wrong key, or any tampered header/ciphertext/tag fails
cleanly. Any other string passes through unchanged.

### Envelope format — 60-byte VSHP binary header

A fixed **60-byte header** is bound as AAD into AES-256-GCM, so tampering with any header
byte fails decryption, followed by the ciphertext:

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | magic `"VSHP"` |
| 4 | 1 | version = `1` |
| 5 | 1 | mode: `1` single-shot, `2` chunked |
| 6 | 1 | payload type: `1` string, `2` binary |
| 7 | 1 | KDF: `1` PBKDF2-HMAC-SHA256, `2` HKDF-SHA256 |
| 8 | 4 | iterations, u32 BE (`0` for HKDF) |
| 12 | 4 | chunk size, u32 BE (`0` in single-shot mode) |
| 16 | 32 | salt (CSPRNG) |
| 48 | 12 | nonce/IV (CSPRNG) |

- **Single-shot (mode 1):** payloads up to the effective chunk size (default **256 KiB**,
  262144 bytes): `header || ciphertext || 16-byte GCM tag`.
- **Chunked AEAD (mode 2):** larger payloads, or whenever `--chunk-size <n>` is given and
  the payload exceeds it: `[4-byte chunk_len BE | chunk_ciphertext | 16-byte tag]` records.
  Chunk *i* uses nonce = base nonce XOR BE-u64(*i*) in the last 8 bytes, AAD =
  `header(60B) || u64be(i) || final_flag`. Decryption rejects trailing garbage and a missing
  final chunk; absurd PBKDF2 iteration counts in untrusted blobs (>10,000,000) are rejected
  before key derivation.

### Key resolution

- With optional `--key`: secret/binary keys contribute raw bytes; a string key is
  base64-decoded when valid base64, otherwise its UTF-8 bytes are used. The 32-byte DEK is
  derived with PBKDF2-HMAC-SHA256 (KDF 1; default 60000 iterations, override with
  `--iterations`) or HKDF-SHA256 (KDF 2, `--kdf hkdf`) over the header salt.
- Without `--key`: an automatic per-user master key (KDF 2, HKDF-SHA256 with info
  `"vaelshell-protect-v1"`), first from the **OS keychain** (`std/keychain`, service
  `vaelshell.protect`, account `master-key`; generated and stored on first use), falling
  back to `<state_dir>/protect.key` — 32 random bytes stored as base64 text, `chmod 0600`
  best-effort on Unix — when no OS keychain is available. Setting `$VSH_PROTECT_KEYFILE_ONLY`
  (non-empty, not `"0"`) skips the OS keychain and uses only the 0600 keyfile.

## Encrypted environment variables and `with-secrets`

An environment value can be stored encrypted in the
`vsh:enc:v1:<base64-VSHP-envelope>` form. `env-set-secret` (`import std/env`) encrypts the
value with the `protect` engine above (VSHP AES-256-GCM; a custom `--key <b64>` or the
per-user master key) and stores that prefixed form in the requested scope (default: the
in-memory `process` scope). The same storage form is produced by
`export secret NAME = "value"`, `export NAME = secret("value")` /
`export NAME = protect("value")`, `$env.NAME = secret("value")`, and
`env-set NAME <secret-or-protected-value>`:

```vsh
import std/env
env-set-secret GH_TOKEN "ghp_…"                // stored as vsh:enc:v1:<base64-VSHP>
export secret STRIPE_KEY = "sk_live_…"         // same encrypted storage form
println $env.GH_TOKEN                          // *******
println (env-get "GH_TOKEN")                   // *******
println (env-list)                             // encrypted values shown as "*******"
```

### Already-encrypted values: `export encrypted secret` and dotenv directives

When the ciphertext already exists — produced by an earlier `protect`, another machine, or a
secrets manager emitting VSHP envelopes — it must **not be encrypted again**.
`export encrypted secret NAME = <expr>` (also `:=`) evaluates `<expr>` — a string or raw VSHP
`binary` — accepting raw base64, `"vshp1:<base64>"`, or `"vsh:enc:v1:<base64>"` (surrounding
whitespace trimmed), validates that the decoded bytes are a VSHP envelope (60-byte header with
the `VSHP` magic), and stores the normalized `vsh:enc:v1:` form directly, with **no
double-encryption**. Anything else fails with
`export encrypted secret: invalid encrypted secret (expected base64 VSHP envelope)`. The value
is then read back exactly like any other encrypted variable (`$env.NAME` masks to `*******`,
`unprotect($env.NAME)` decrypts, `with-secrets` / `secret-env-allow` inject it for authorized
commands only):

```vsh
export encrypted secret MY2 = "<base64-VSHP>"   // stored as vsh:enc:v1:<base64-VSHP>, not re-encrypted
```

`.env` files carry the same intent as comment directives applying to the **next assignment**
— honored both by `dotenv <file>` and by `dotenv-parse`; an ordinary comment in between keeps
the directive pending, a blank line clears it, and applying it consumes it:

```ini
PLAIN=hello

# vaelenv:secret
export MY="password"

# vaelenv:encrypted secret
export MY2="<raw-base64-vshp>"

# vaelenv:encrypted secret
MY3="vsh:enc:v1:<raw-base64-vshp>"
```

- `# vaelenv:secret` encrypts the plaintext value on load.
- `# vaelenv:encrypted secret` (also spelled `# vaelenv:encrypted-secret`) validates and stores the
  already-encrypted envelope without re-encrypting; malformed values fail with
  `dotenv: invalid encrypted secret for '<KEY>' (expected base64 VSHP envelope)`.

In `dotenv-parse` both directives yield masked `secret` values, and `dotenv-stringify` emits a
secret wrapping `vsh:enc:v1:<base64>` back as `# vaelenv:encrypted secret` plus the raw base64, so
encrypted `.env` files round-trip.

**Default protection outside `with-secrets`:** reading `$env.NAME` (including
`${env.NAME}` / `$[env.NAME]` interpolation) or `env-get NAME` for an encrypted value
returns a masked secret wrapping the ciphertext — it prints as `*******`, and
`unprotect($env.NAME)` decrypts it directly to plaintext unless `--no-unprotect` is set
(see below). `env-list` masks encrypted values as the literal string `"*******"`, so
dumping `$env` / `env-list` never prints ciphertext or plaintext. Child processes are
default-closed: spawning any external command **omits** every `vsh:enc:v1:…` variable —
not even ciphertext reaches `env` / `printenv` in the child — unless the variable is
active under `with-secrets` or allowlisted for that exact command, in which case only
the decrypted plaintext for those names is passed.

`with-secrets` (a global builtin) decrypts the named variables for a block or a single
command only, in all three forms — block, one-shot command (`--`), and call form:

```vsh
with-secrets GH_TOKEN STRIPE_KEY {              // block form (multiple secrets)
  gh pr list
  println "token is $env.GH_TOKEN"              // prints "token is *******"
}
with-secrets GH_TOKEN -- gh pr list             // one-shot command form
with-secrets(["GH_TOKEN"], { gh pr list })      // call form; --key <b64> selects a custom protect key
```

While `with-secrets` is active, child processes receive the decrypted plaintext for
only the named variables, `$env.NAME` still reads as masked `*******`, and **all**
output is scrubbed — `println` / `print` / `eprintln` / `echo` and captured child
stdout/stderr have every active secret (length ≥ 4, longest-first) replaced with
`*******` for the duration. Activation resolves every name up front: a missing variable
or a failed decryption aborts before anything runs. The plaintext is always scrubbed on
exit — normal, error, or return unwind — wiping the plaintext stacks.

**Per-command allowlist.** Global builtins (also available to embedders as
`RunOptions.secret_env_allow`, a `Map`/record of command → variable names) authorize a
command to receive decrypted values automatically on every spawn, with the same output
redaction:

```vsh
secret-env-allow gh GH_TOKEN STRIPE_KEY   // <cmd> matched by basename (e.g. gh)
secret-env-list                           // { gh: ["GH_TOKEN", "STRIPE_KEY"] }
secret-env-revoke gh GH_TOKEN             // remove one variable (no VARs: all for gh)
```

**`--no-unprotect` (agent sessions).** With `--no-unprotect`
(`RunOptions.allow_unprotect = false`), every script-level `unprotect(...)` call fails
with `sandbox: unprotect is disabled`, and the `with-secrets` block form is refused.
The allowlist machinery may still decrypt internally to hand plaintext to an authorized
child: the `with-secrets … -- <cmd>` one-shot form runs only when the target command is
allowlisted for those variables, and `secret-env-allow`-listed commands receive the
decrypted values (output redacted) on every spawn. So an agent in a `--no-unprotect`
session can run an allowlisted `gh pr list` — `gh` receives its token, output is
redacted — without ever being able to call `unprotect` or read the token itself. See
[CLI Options](/getting-started/cli-options/).

> **What this does and does not protect against.** It guards against
> accidental/agent leakage of secrets into transcripts, logs, `env` / `printenv` dumps,
> `echo` output, and child-process environments that were never meant to receive them.
> It is **not a kernel enclave**: plaintext necessarily exists in the shell's (and any
> authorized child's) memory and environment while active — readable by that child and
> by same-user process inspection (e.g. `/proc/<pid>/environ`) — and redaction only
> covers output that flows back through the shell. Pair `--no-unprotect` with
> `--allow-dir` sandboxing and OS-keychain-backed master keys (`std/keychain`) for a
> complete posture.

## `vsh protect` / `vsh unprotect` CLI subcommands

The same VSHP engine is exposed as CLI subcommands for shell pipelines and scripts (see
[CLI Options](/getting-started/cli-options/#vsh-protect--vsh-unprotect)):

```sh
echo "my-token" | vsh protect                       # base64 VSHP envelope + "\n" (one trailing stdin newline trimmed; --raw keeps it)
vsh protect "my-token"                              # positional value
vsh protect --input-file secret.txt -o secret.enc   # exact raw bytes in, atomic 0600-best-effort file out
MY_TOKEN=... vsh protect --input-env MY_TOKEN       # value from an OS environment variable (fails when unset)
vsh protect --prefix "my-token"                     # "vsh:enc:v1:<base64>"
vsh protect --binary --input-file secret.bin        # raw VSHP bytes instead of base64 text
vsh protect --key "$VSH_KEY_B64" "my-token"         # custom base64 key (PBKDF2/HKDF-SHA256); --key-env <var> reads it from the OS env
vsh unprotect secret.enc                            # auto-detects raw VSHP, vsh:enc:v1:<base64>, vshp1:<base64>, or bare <base64>
vsh protect --encrypt-env .env                      # encrypt every `# vaelenv:secret` entry in-place
vsh unprotect --decrypt-env .env                    # and back to `# vaelenv:secret` + plaintext
```

| Option | Effect |
| --- | --- |
| `[value]` (positional) | The value to encrypt/decrypt. Mutually exclusive with `-i/--input-file`, `-e/--input-env`, and `--encrypt-env`/`--decrypt-env` (usage error, exit 2). |
| stdin (default) | With no input flag, `protect` reads stdin (trimming a single trailing `\r\n` or `\n` unless `--raw`); `unprotect` reads stdin byte-exactly, so raw `--binary` output pipes straight through. |
| `-i`, `--input-file <path>` | Read exact raw bytes from a file. |
| `-e`, `--input-env <VAR>` | Read the value from the OS environment variable `VAR`; fails when it is unset. |
| `-o`, `--out-file <path>` | Write output to a file atomically (sibling temp file + rename) instead of stdout — or instead of in-place for `--encrypt-env`/`--decrypt-env`. |
| `--prefix` | `vsh protect` emits `vsh:enc:v1:<base64>` instead of the bare base64 envelope. |
| `--binary` | `vsh protect` emits the raw VSHP envelope bytes (no trailing newline) instead of base64 text. |
| `--raw` | `vsh protect` from stdin: keep the trailing newline instead of trimming one `\r\n`/`\n`. |
| `--key <b64>`, `--key-env <VAR>` | Use a custom base64 key (PBKDF2/HKDF-SHA256, as in the `protect` builtin); `--key-env` reads it from the OS environment. Without either, the per-user master key is used (see [Key resolution](#key-resolution)). |
| `--encrypt-env <path>` (`vsh protect`) | Encrypt every `# vaelenv:secret` entry in a dotenv file (see below). |
| `--decrypt-env <path>` (`vsh unprotect`) | Decrypt every `# vaelenv:encrypted secret` entry back to `# vaelenv:secret` + plaintext. |
| `--no-unprotect` | Refuses decryption (`sandbox: unprotect is disabled`, exit 1) — given on `vsh unprotect`, or before the subcommand. |

- **`vsh protect` output** is the base64 VSHP envelope plus `\n` on stdout (or in
  `-o/--out-file`, written atomically) — ready to paste into a `# vaelenv:encrypted secret` entry
  or an `export encrypted secret` line. `--prefix` emits `vsh:enc:v1:<base64>`; `--binary`
  emits the raw envelope bytes with no trailing newline.
- **`--encrypt-env <path>`** preserves every unrelated line, blank line, and comment verbatim
  (including quote style and `export` prefixes on untouched entries). For every `# vaelenv:secret`
  comment followed by an assignment, the directive is rewritten to `# vaelenv:encrypted secret`
  (indentation and trailing comment text preserved) and the assignment becomes
  `[export ]KEY="<base64-VSHP>"`, encrypted with `--key`/`--key-env` or the per-user master
  key. Plain entries and existing `# vaelenv:encrypted secret` entries are left completely
  untouched, so re-running `--encrypt-env` is idempotent (0 changes). Output goes to
  `-o/--out-file` when given, otherwise atomically in-place. **`vsh unprotect
  --decrypt-env <path>`** is the exact reverse: each `# vaelenv:encrypted secret` becomes
  `# vaelenv:secret` again and its value is decrypted back to the double-quoted plaintext.
- **Sandbox flags** work as usual: `--readonly-fs` refuses any planned file write
  (`sandbox: filesystem is read-only`, exit 1); `--dry-run` logs the planned write to stderr
  without touching disk — for dotenv files exactly
  `[dry-run] protect --encrypt-env <path> -> <dest> (<N> secret(s))` (and the
  `unprotect --decrypt-env` mirror), for `-o` writes `[dry-run] protect -> <path>` /
  `[dry-run] unprotect -> <path>`. Global startup flags may precede the subcommand
  (`vsh --clean protect ...`, `vsh --no-unprotect unprotect ...`).

## Clearing secrets from memory

Secrets are cleared from all live evaluator state explicitly, on overwrite/unset, and
automatically on exit:

- **Explicit clearing.** `clear-secret <target>...` (aliases `clear` / `clear-all` with
  arguments) clears each target in order: a `secret` variable is zeroized in place, and an
  encrypted env var named directly — bare name (`clear-secret GH_TOKEN`), `$env.NAME`
  field/value (`clear-secret $env.GH_TOKEN`), or string name (`clear-secret("GH_TOKEN")`) —
  is removed from the environment with its active-secret state evicted. `clear-all` with
  arguments (`clear-all $a $b`, `clear-all GH_TOKEN STRIPE_KEY`) does the same for every
  argument. **`clear-all` with no arguments scrubs everything** (third bullet below): every `secret`
  slot and every encrypted env var.

  ```vsh
  var tok: secret = secret("my-token")
  clear-secret $tok          // tok zeroized in place
  clear-secret GH_TOKEN      // encrypted env var removed, active state evicted
  clear-all $a $b            // each argument, as above
  clear-all                  // no arguments: wipe all secrets & encrypted env vars
  ```

- **Automatic eviction on overwrite/unset.** Whenever an encrypted env var is overwritten
  with a plain (non-encrypted) value or unset, its secret state is evicted and scrubbed
  first: the name is removed from the active secrets and its old decrypted plaintext is
  removed from the output redactions, so `$env.NAME` now reads as the plain string (not
  masked `*******`), `unprotect` no longer sees the old secret, and the old plaintext no
  longer reaches child processes or redacts output. This covers `export NAME = "plain"`
  over a prior `export secret NAME = ...`, `$env.NAME = "plain"`, `env-set NAME "plain"`
  (process scope), `unset NAME`, `env-delete`/`env-unset NAME`, and `dotenv` loading a
  plain `NAME=plain` over a previously encrypted `NAME` — including inside a
  `with-secrets NAME { ... }` block, where an evicted inner activation never pops an
  enclosing one.

- **Automatic clearing on exit.** `scrub_all_secrets()` runs automatically on every
  script/REPL/CLI exit — after `on-exit`/`defer` handlers, on normal return and error unwind
  alike (including a secret returned as the script value), at REPL teardown, and in the
  `vsh protect` / `vsh unprotect` CLI helpers before they return. It zeroizes every `secret`
  slot in every scope (list/record slots containing a secret are emptied, result payloads
  cleared), scrubs the `globals` map, clears the active-secret/redaction state, removes every
  `vsh:enc:v1:...` entry from the environment (plain entries stay intact), and drops saved
  secret state in directory-rc layers. Per-line REPL evaluations do **not** scrub, so a REPL
  session keeps its secrets between lines until exit.

  > **Honest framing:** Blood strings are heap-managed, so `scrub_all_secrets()` clears all
  > live VaelShell references/slots/maps and zeroizes owned key/secret buffers where mutable,
  > preventing any post-exit or post-overwrite retention in evaluator state. It cannot scrub
  > copies the runtime may have made of string data outside those slots/maps — as with the
  > `secret` type itself, it masks output and avoids retention in the shell, but it is not a
  > cryptographic enclave (see [Honest secret framing](#honest-secret-framing)).

## `std/binary`

`import std/binary` (gated like other `std/*` modules; all accept piped input as their
first argument in pipeline form). Canonical names are `area-verb` (`base64-encode`,
`bytes-from`, …); the legacy verb-first spellings (`encode-base64`, `to-bytes`, `from-bytes`,
`slice-bytes`, `concat-bytes`, …) remain working aliases:

| Function | Behavior |
| --- | --- |
| `base64-encode(string\|binary)` | Base64 text |
| `base64-decode(string)` | `binary`; fails cleanly on invalid base64 |
| `hex-encode(string\|binary)` | Lowercase hex text |
| `hex-decode(string)` | `binary`; fails cleanly on invalid hex |
| `sha256(string\|binary)` | Lowercase hex SHA-256 digest |
| `bytes-from(string)` / `bytes-to-str(binary)` | Text ⇄ bytes (lossy UTF-8 decode) |
| `bytes-slice(bin, offset, length?)` | Byte slice |
| `bytes-concat(bin1, bin2, ...)` | Concatenated bytes |

## Uniform keychain

`import std/keychain` provides `keychain-get(service, account)` → `secret|null`,
`keychain-set(service, account, secret, --label <label>)`,
`keychain-delete(service, account)` → `bool`, and `keychain-exists(service, account)` →
`bool` on every platform, dispatching to `linux/libsecret`, `darwin/keychain`, or
`win/creds`. See [OS Modules](/stdlib/os-modules/).
