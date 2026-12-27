---
title: Filesystem, Regex, and HTTP
description: std/fs portable file operations, std/regex linear-time matching, and thin std/http via curl.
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

## `std/http` — thin curl wrapper

`import std/http` is a deliberately **thin** wrapper around `curl` — no embedded TLS
stack. It respects `--no-exec`, `--dry-run`, and `--timeout`. Each function returns
`{status: long, body: string, ok: bool}`. URLs must start with `http://` or `https://`
and are passed after `--` to prevent curl argument injection.

```vsh
import std/http
let res = http-get "https://example.com/health" --headers { "Accept": "application/json" }
let created = http-post "https://example.com/items" '{"name":"x"}' --content-type "application/json"
let got = http-request "GET" "https://example.com/items/1"
if ($res.ok) { println "$res.status: $res.body" }
```
