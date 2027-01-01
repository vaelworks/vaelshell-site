---
title: Data Formats
description: Parse and emit JSON, YAML, TOML, INI, CSV, TSV, dotenv, and semantic versions, using canonical area-verb names.
---

Format modules convert text to VaelShell values (`record`, `list`, and scalars) and back. Import
only the modules a script uses.

**Canonical names are `area-verb`** — `json-parse`/`json-emit`, `yaml-parse`/`yaml-emit`,
and so on. The `*-stringify` spellings (`json-stringify`, `yaml-stringify`, …) remain supported
as aliases alongside the legacy verb-first spellings (`parse-json`, `emit-json`, `to-json`, …
and the two-word `parse json` / `emit json` pipeline forms) in call, command, and pipeline
forms, and all spellings appear in `list-functions` / tab completion. Prefer the
canonical `area-verb` names in new code:

```vsh
import std/json
import std/csv
let config = read-file "config.json" | join "\n" | json-parse
let text = $config | json-emit --indent 2
let rows = read-file "people.csv" | join "\n" | csv-parse
```

## JSON, YAML, TOML, and INI

| Module | Canonical parse / emit | Legacy aliases (still supported) | Notes |
| --- | --- | --- | --- |
| `std/json` | `json-parse` / `json-emit --indent N` | `parse-json`, `emit-json`, `to-json`, `json-stringify` (also `parse json` / `emit json`) | Indent defaults to compact output |
| `std/yaml` | `yaml-parse` / `yaml-emit` | `parse-yaml`, `emit-yaml`, `to-yaml`, `yaml-stringify` | Parses one YAML document |
| `std/toml` | `toml-parse` / `toml-emit` | `parse-toml`, `emit-toml`, `to-toml`, `toml-stringify` | Tables become records |
| `std/ini` | `ini-parse` / `ini-emit` | `parse-ini`, `emit-ini`, `to-ini`, `ini-stringify` | Sections become nested records; values remain strings |

Malformed JSON, YAML, or TOML input fails with a runtime error. INI parsing is line-oriented: blank
lines and `#`/`;` comments are ignored, section headers create nested records, and `key=value`
values remain strings. JSON serialization maps missing/void-like values to `null`; runtime-only
values may be represented as textual placeholders, so it is not lossless for closures or secrets.

## CSV and TSV

`std/csv` provides the canonical `csv-parse`/`csv-emit` and `tsv-parse`/`tsv-emit`
(`tsv` is also importable from `std/csv`); the legacy `parse-csv`, `emit-csv`, `to-csv`,
`parse-tsv`, `emit-tsv`, and `to-tsv` remain supported as aliases, and `csv-stringify` /
`tsv-stringify` are aliases alongside `emit-*` / `to-*`. Parsers use headers by
default and return a list of records. `--no-headers` avoids consuming the first row as field names;
without explicit columns, the result is a list of string lists. `--columns` supplies names when
needed, and `--delimiter` overrides the separator.

```vsh
let rows = $text | csv-parse
let tsv = $rows | tsv-emit --columns ["name", "team"]
```

## dotenv

`std/dotenv` provides the canonical `dotenv-parse` / `dotenv-emit` (legacy aliases
`parse-dotenv`, `emit-dotenv`, and `to-dotenv` remain supported, and `dotenv-stringify` is an
alias alongside `emit-*` / `to-*`) for flat `KEY=value` records.
Parsing handles `export ` prefixes, comments, and quoted values; `dotenv-emit` quotes values
containing whitespace, `#`, `=`, quotes, or newlines.

```vsh
import std/dotenv
let vars = read-file ".env" | join "\n" | dotenv-parse
let text = $vars | dotenv-emit
```

Duplicate headers and rows wider than the header set fail. Missing row cells become empty strings.
Quoted fields support embedded delimiters, newlines, and doubled quotes. For emitters, `--columns`
controls record field order; `--no-headers` omits the header row.

## Semantic versions

`std/semver` provides `semver-parse`, `semver-emit`, `semver-bump`, and `semver-satisfies`.
`semver-parse` creates a semantic-version value; `semver-emit` renders it, and `semver-bump`
increments the requested component. The legacy verb-first spellings (`parse-semver`,
`emit-semver`, `bump-semver`) remain working aliases, and `semver-stringify` is an alias
alongside `emit-*` / `to-*`.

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
