---
title: Filesystem, Regex, and HTTP
description: std/fs portable file operations, std/regex linear-time matching, native std/http, std/checksum digests, and std/archive archives.
---

## `std/fs` — portable filesystem scripting

`import std/fs` is sandbox-aware: it respects `--allow-dir`, `--readonly-fs`, and
`--dry-run`. Operations are implemented with portable filesystem operations, never by
shelling out.

| Function | Behavior |
| --- | --- |
| `glob(pattern, --dir <dir>?)` | `list[string]`, sorted; recursive `**` plus single-segment `*`/`?` |
| `list-dir(path?)` | `list[record]` `{name, path, is_dir, is_file, size}`, sorted by name |
| `stat-file(path)` | `{path, exists, is_dir, is_file, size}` record or `null` |
| `mktemp(--dir?, --prefix "vsh-")` | Unique temp file path; a directory when `--dir` is given |
| `mkdir-all(path)` | Create a directory tree |
| `rm-all(path)` | Remove a file or tree |
| `cp-all(src, dst)` | Copy a file or tree |
| `mv-path(src, dst)` | Move/rename |

```vsh
import std/fs
let logs = glob("/tmp/logs/**/*.txt")
for info in list-dir "/tmp/logs" { println "$info.name ($info.size bytes)" }
let scratch = mktemp --dir
mkdir-all "$scratch/out"
```

## `std/regex` — linear-time regular expressions

`import std/regex` implements matching with a bounded, linear-time Thompson NFA
(Pike VM; no catastrophic backtracking). Supported: `.`, `*`, `+`, `?`, `^`, `$`,
`[a-z]`, `[^a-z]`, `\d`, `\w`, `\s` (and negations), `|`, `(...)` groups. Matching is
leftmost-first over Unicode scalar values.

| Function | Behavior |
| --- | --- |
| `regex-match(pattern, text)` | `bool` |
| `regex-find(pattern, text)` | First match or `null` |
| `regex-find-all(pattern, text)` | `list[string]` |
| `regex-replace(pattern, text, replacement, --all?)` | Replaced text |
| `regex-split(pattern, text)` | `list[string]` |

```vsh
import std/regex
let ids = regex-find-all("[0-9]+", "id=42; port=8080")   // ["42", "8080"]
if (regex-match("^ERR\\d+$", "ERR12")) { println "matched" }
```

## `std/http` — native HTTP client

`import std/http` is a **native** Blood `http.Client` over `tls.Tls` — there is **no
`curl` subprocess** and no external HTTP tool involved. It respects `--no-exec`,
`--dry-run`, and `--timeout`, enforces `--allow-dir` and `--readonly-fs` on downloads,
and HTTPS verifies certificates against system roots. URLs must start with `http://`
or `https://`.

| Function | Behavior |
| --- | --- |
| `http-get(url, --headers <record>?, --out <dest>?)` | `{status, body, ok}`. With `--out` (alias `-o`) it delegates directly to the native download implementation below — forwarding `--progress`/`--no-progress`, `--resume`, `--checksum`, `--algo`, `--headers`, `--timeout`, and `--max-redirects` — and returns its `{status, bytes, path, resumed, ok}` record instead of `{status, body, ok}` |
| `http-post(url, body, --headers <record>?, --content-type "application/json"?)` | `{status, body, ok}` |
| `http-request(method, url, --body?, --headers <record>?)` | `{status, body, ok}` |
| `http-download(url, dest, --progress?, --no-progress?, --resume?, --checksum <hex>?, --algo "sha256"?, --headers <record>?, --timeout <dur>?, --max-redirects 5?)` | `{status, bytes, path, resumed, ok}`; fully native (never `curl`) |

`http-download` follows 301/302/303/307/308 redirects up to `--max-redirects` (default 5)
while **strictly refusing HTTPS → HTTP downgrades**. With `--resume` it resumes from
`<dest>.part` (or a partial `<dest>`) via a `Range` request (`206` appends, `200` restarts).
A `\r` progress line is rendered to stderr when interactive or `--progress` is passed
(suppressed by `--no-progress` / `--progress=false`), and `--checksum <hex>`
(`--algo "sha256"` by default) is verified against the fully assembled file before the
`.part` file is moved into place — a mismatch aborts and removes the partial file. Under
`--dry-run` it logs `[dry-run] http-download <url> -> <dest>` without downloading.

```vsh
import std/http
let res = http-get "https://example.com/health" --headers { "Accept": "application/json" }
let created = http-post "https://example.com/items" '{"name":"x"}' --content-type "application/json"
let got = http-request "GET" "https://example.com/items/1"
if ($res.ok) { println "$res.status: $res.body" }

// Download to a file with progress, resume, and checksum verification:
let dl = http-download "https://example.com/app.tar.gz" "/tmp/app.tar.gz" --progress --resume --checksum "abc123…"
let saved = http-get "https://example.com/app.tar.gz" --out "/tmp/app.tar.gz" --resume
```

## `std/checksum` — file digests and checksum manifests

`import std/checksum` computes file digests and `SHA256SUMS`-style manifests. It is
sandbox-aware: `--allow-dir` gates reads, and `--readonly-fs`/`--dry-run` gate `--output`.

| Function | Behavior |
| --- | --- |
| `checksum-file(path, --algo "sha256"?)` | Lowercase hex digest string |
| `checksum-verify(path, expected, --algo?)` | `bool`; case-insensitive, whitespace-trimmed comparison |
| `checksum-create(paths..., --algo?, --output <file>?)` | One `<hex>  <filename>` line per path, returned as a string; with `--output`, the manifest is written atomically (sibling temp file + rename) |
| `checksum-verify-file(sums-file, --dir <dir>?, --algo?)` | `{ok, passed, failed, results: [{file, expected, actual, ok}]}`; parses `<hex>  <file>` and `<hex> *<file>`, skips blank/`#` lines, and resolves relative entries against `--dir` or the sums file's directory |

Algorithms cover every digest Blood 0.0.28 exposes: `md5`, `sha1`, `sha256`, `sha384`,
`sha512`, `sha3-224`/`sha3-256`/`sha3-384`/`sha3-512`, `blake2b`, `blake2s`, and `blake3`
(spellings like `SHA-256` normalize).

```vsh
import std/checksum
let sum = checksum-file "app.tar.gz" --algo "sha256"
if (checksum-verify-file "SHA256SUMS") { println "all files verified" }
checksum-create "app.tar.gz" "lib.tar.zst" --output "SHA256SUMS"
```

## `std/archive` — list, extract, and create archives

`import std/archive` handles archives cross-platform via the native Blood `zip`, `tar`,
and `xz` packages plus gzip/zstd — identical on Linux, macOS, and Windows, with no external
tools. Supported formats: `.zip`, `.tar`, `.tar.gz`/`.tgz`, `.tar.xz`/`.txz`,
`.tar.zst`/`.tzst`, and `.tar.bz2`/`.tbz2` (bzip2 has no pure-Blood codec in Blood 0.0.28,
so `.tar.bz2`/`.tbz2` cleanly delegates to an external `tar` after the same in-process
entry-list traversal inspection).

| Function | Behavior |
| --- | --- |
| `archive-list(archive)` | `[{path, size, is_dir}]` entries |
| `archive-extract(archive, dest, --strip <n>?, --overwrite?)` | `{extracted, dest}`; existing files are not overwritten unless `--overwrite` is given |
| `archive-create(output, paths...)` | `{archive, entries}`; format inferred from the output extension, directories walked recursively, entry names rooted at each input's basename |

Extraction inspects **every** entry (and link target, and existing symlink components under
the destination) before writing anything, and rejects path traversal: `..` segments (on `/`
or `\`), leading `/`/`\`, Windows drive letters, NULs, and symlinks escaping the destination.

```vsh
import std/archive
for entry in archive-list "release.tar.gz" { println "$entry.path ($entry.size bytes)" }
archive-extract "release.tar.gz" "/tmp/release" --strip 1
archive-create "backup.zip" "./src" "./docs"
```
