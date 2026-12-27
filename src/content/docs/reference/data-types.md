---
title: Data Types
description: Primitive and composite types, checking, records, collections, and file encodings.
---

VaelShell is gradually typed. `vsh check file.vsh` checks syntax, definite assignment, constants, annotations, and known function signatures before execution. Runtime type validation is on by default at dynamic boundaries such as `any`, parsed JSON, environment values, and command output. `--no-runtime-types` (alias `--fast`) disables those runtime checks; it does not replace static checking.

## Primitive types

| Type | Meaning |
| --- | --- |
| `string` | UTF-8 text; the primary shell value. |
| `long` | Signed 64-bit integer. |
| `double` | 64-bit IEEE-754 floating-point number. |
| `bool` | `true` or `false`. |
| `binary` | Raw bytes. |
| `duration` | Time span, such as `250ms`, `5s`, or `2m`. |
| `datetime` | Timestamp or calendar date-time. |
| `semver` | Semantic version value with version components and comparison support. |
| `secret`, `secret[string]` | Redacted secret string; printing/serialization shows `*******`. |
| `secret[byte]` | Redacted secret byte buffer. |

`secret` is the general string-secret spelling. `unprotect($value)` intentionally exposes a secret's contents. The secret `.clear()` operation zeroes its buffer in place; `+=` appends in place without extra copies. Honest framing: this masking/zeroing is a leak-avoidance guardrail that avoids needless copies — it is **not a cryptographic enclave** (plaintext lives in ordinary process memory while the value exists), so treat `unprotect`/`clear-all` discipline and OS keychain storage as the boundary. For encrypted envelopes (AES-256-GCM, 60-byte `VSHP` header) see [Secrets, protect/unprotect, and Binary](/stdlib/secrets-protect-and-binary/).

## Composite and special types

| Type | Meaning |
| --- | --- |
| `list[T]`, `T[]` | Ordered list of values; supports slicing and iteration. |
| `slice[T]` | Live mutable view into a list. |
| `range` | Integer range: `0..10` is half-open; `0..=10` includes the end. |
| `record`, `object` | Insertion-ordered key/value data object. Typed hints include `record[V]` and `record[K, V]`. |
| `block` | Deferred code block or closure, optionally with parameters. |
| `T1 \| T2` | Union: accepts either alternative. |
| `result[T, error]` | Success or failure result, constructed with `ok(value)` or `fail(error)`. |
| `error` | Error record with `message`, `code`, and `trace`. |
| `any` | Dynamic value. |
| `void` | Type-level indication that a function/block returns no value. |
| `T?` | Nullable `T`; accepts `T` or `null`. |
| `undefined` | Missing binding, property, or function result. |

`void`, `null`, and `undefined` are distinct: `void` is not a value to assign; `null` is explicit absence accepted by nullable types; `undefined` represents something missing.

## Records, typedefs, spread, and destructuring

Records are data-only; VaelShell has no classes or inheritance. `typedef` names a structural shape. Nullable fields default to `null` when omitted.

```vsh
typedef User {
  name: string
  age: long?
}

let base = { name: "Ada" }
let extra = { age: 37 }
let user: User = { ...base, ...extra }
let { name, age } = $user
```

The `...` spread operator copies fields from records into a record literal. Destructuring binds named fields from a record.

## Paths and collections

Use `$` path traversal for nested records and numeric list indexes:

```vsh
let name = $.items.0.name
let email = $payload.users.0.email
```

Lists support indexing, slices such as `$items[0:10]`, and mutations:

```vsh
$items += "new"
$items += ["more", "values"]
$items -= "new"
$items[0] = "updated"
$record["status"] = "ready"
```

`slice($items, offset [, length])` creates a live mutable view; setting an element through the slice changes the backing list.

## Files and encodings

Text-mode `read-file` represents file contents as `list[string]` lines. `read-file` and `write-file` accept an optional `encoding:` argument (or `--encoding` in command style):

| Encoding | Behavior |
| --- | --- |
| `utf-8` | Default UTF-8 text. |
| `utf-8-bom` | UTF-8 with BOM handling. |
| `utf-16le`, `utf-16be` | UTF-16 little- or big-endian text. |
| `latin1` | ISO-8859-1 text. |
| `ascii` | Strict 7-bit ASCII. |
| `binary` | Raw `binary` bytes rather than text lines. |
