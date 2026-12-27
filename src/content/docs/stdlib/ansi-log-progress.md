---
title: ANSI, Log, and Progress
description: Terminal colors, severity logging, and live progress output.
---

`std/ansi`, `std/log`, and `std/progress` separate terminal styling, severity messages, and
transient status output. Capability detection and `NO_COLOR` let scripts avoid escape sequences in
redirected output.

## ANSI styles

`std/ansi` exposes named colors from `red` through `gray`, style functions `bold`, `dim`, `italic`,
and `underline`, plus `rgb-ansi`, `hex-ansi`, `style({...})`, and `emit-code`.

```vsh
import std/ansi
println "$(bold (green \"ready\"))"
```

Query support with `is-color-enabled`, `color-mode`, and `color-support`; `set-color-mode` sets the
selected mode. `NO_COLOR` and CLI `--no-color` disable color output.

## Logging

Import `std/log` for `log-debug`, `log-info`, `log-success`, `log-warn`, and `log-error`. Use these
for severity-tagged messages rather than manually adding colors. `NO_COLOR` and `--no-color` also
apply to logging; messages remain readable without styling.

## Progress output

`std/progress` provides `status-line`, `clear-line`, `progress-bar`, `spinner-frame`,
`spinner-update`, and `spinner-done`. `progress-bar` accepts width, label, fill, empty, and done
options. `spinner-frame` accepts `line`, `dots`, or `arrows` styles and a label; `spinner-done`
accepts `--fail`.

Live updates use carriage return (`\r`) so successive frames overwrite the current line. They are
best suited to terminals; for logs or redirected output, prefer newline-delimited messages.
`std/progress` is also available through `std/ansi`.
