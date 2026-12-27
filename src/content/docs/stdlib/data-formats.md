---
title: Data Formats
description: Parse and emit JSON, YAML, TOML, INI, CSV, TSV, and semantic versions.
---

Format modules convert text to VaelShell values (`record`, `list`, and scalars) and back. Import
only the modules a script uses:

```vsh
import std/json
import std/csv
let config = read-file "config.json" | join "\n" | parse-json
let text = $config | emit-json --indent 2
let rows = read-file "people.csv" | join "\n" | parse-csv
```

## JSON, YAML, TOML, and INI

| Module | Parse | Emit | Notes |
| --- | --- | --- | --- |
| `std/json` | `parse-json` | `emit-json --indent N` | Indent defaults to compact output |
| `std/yaml` | `parse-yaml` | `emit-yaml` | Parses one YAML document |
| `std/toml` | `parse-toml` | `emit-toml` | Tables become records |
| `std/ini` | `parse-ini` | `emit-ini` | Sections become nested records; values remain strings |

Malformed JSON, YAML, or TOML input fails with a runtime error. INI parsing is line-oriented: blank
lines and `#`/`;` comments are ignored, section headers create nested records, and `key=value`
values remain strings. JSON serialization maps missing/void-like values to `null`; runtime-only
values may be represented as textual placeholders, so it is not lossless for closures or secrets.

## CSV and TSV

`std/csv` provides `parse-csv`, `parse-tsv`, `emit-csv`, and `emit-tsv`. Parsers use headers by
default and return a list of records. `--no-headers` avoids consuming the first row as field names;
without explicit columns, the result is a list of string lists. `--columns` supplies names when
needed, and `--delimiter` overrides the separator.

```vsh
let rows = $text | parse-csv
let tsv = $rows | emit-tsv --columns ["name", "team"]
```

Duplicate headers and rows wider than the header set fail. Missing row cells become empty strings.
Quoted fields support embedded delimiters, newlines, and doubled quotes. For emitters, `--columns`
controls record field order; `--no-headers` omits the header row.

## Semantic versions

`std/semver` provides `parse-semver`, `emit-semver`, `bump-semver`, and `semver-satisfies`.
`parse-semver` creates a semantic-version value; `emit-semver` renders it, and `bump-semver`
increments the requested component.

`semver-satisfies version range` accepts exact versions and ranges including comparator sets such
as `>=1.0.0 <2.0.0`, caret (`^1.0.0`), tilde (`~1.2.0`), `1.x`, wildcard `*`, and `||`
alternatives. Use it for compatibility checks rather than lexical string comparisons.

## Tables

`format-table value [--columns mapping]` renders records as a readable table. `--columns` may
provide a field list or a header-to-field mapping:

```vsh
let display = $rows | format-table --columns { "Person": "name", "Group": "team" }
```

Keep table formatting at the presentation boundary; use records and lists for data processing.
