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
let blob = protect(to-bytes("raw"), --key "k", --chunk-size 64)             // binary envelope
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

## `std/binary`

`import std/binary` (gated like other `std/*` modules; all accept piped input as their
first argument in pipeline form):

| Function | Behavior |
| --- | --- |
| `encode-base64(string\|binary)` | Base64 text |
| `decode-base64(string)` | `binary`; fails cleanly on invalid base64 |
| `encode-hex(string\|binary)` | Lowercase hex text |
| `decode-hex(string)` | `binary`; fails cleanly on invalid hex |
| `sha256(string\|binary)` | Lowercase hex SHA-256 digest |
| `to-bytes(string)` / `from-bytes(binary)` | Text ⇄ bytes (lossy UTF-8 decode) |
| `slice-bytes(bin, offset, length?)` | Byte slice |
| `concat-bytes(bin1, bin2, ...)` | Concatenated bytes |

## Uniform keychain

`import std/keychain` provides `keychain-get(service, account)` → `secret|null`,
`keychain-set(service, account, secret, --label <label>)`,
`keychain-delete(service, account)` → `bool`, and `keychain-exists(service, account)` →
`bool` on every platform, dispatching to `linux/libsecret`, `darwin/keychain`, or
`win/creds`. See [OS Modules](/stdlib/os-modules/).
