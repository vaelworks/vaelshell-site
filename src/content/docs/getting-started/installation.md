---
title: Installation
description: Build VaelShell from source with Blood, verify vsh, and run scripts by shebang.
---

## Build from source

VaelShell is built with [Blood](https://github.com/anomalyco/blood). From the VaelShell source checkout, check and test the workspace, then build the CLI:

```sh
blood check
blood test
blood build vaelshell.cli.main -o ./vsh
```

The commands above create `./vsh` in the current directory. Run it directly to verify the binary and its host/version globals:

```sh
./vsh --version
./vsh -c 'println "$host.OS $host.version.SEMVER"'
```

`--version` prints the CLI version. The second command executes source supplied on the command line; it prints the operating-system name and engine semantic version.

## Install on `PATH`

Move or copy the built executable to a directory already on your `PATH`, then use `vsh` rather than `./vsh`. For example, on a Unix-like system:

```sh
install -m 755 ./vsh "$HOME/.local/bin/vsh"
```

Ensure `$HOME/.local/bin` is on `PATH`. On Windows, place the executable in a directory on `PATH` using the platform's normal file-management tools.

## Run a script with a shebang

Save a script with a VaelShell shebang and make it executable on Unix-like systems:

```vsh
#!/usr/bin/env vsh
println "running under VaelShell"
```

```sh
chmod +x hello.vsh
./hello.vsh
```

The interpreter accepts a UTF-8 BOM before the first-line `#!` marker. VaelShell shebangs (including `#!/usr/bin/env vsh` and `#!/usr/bin/vsh`) are dispatched to a child VaelShell evaluator across Linux, macOS, and Windows when invoked by path. On Windows, and on Unix when direct execution fails, non-VaelShell shebangs are resolved and dispatched to their named interpreter. This is shebang dispatch, not a promise that arbitrary Bash scripts run as VaelShell.

You can also invoke a script explicitly without relying on executable permissions or OS shebang handling:

```sh
vsh hello.vsh
```

## Release binaries & Alpine Docker

Tagged releases publish all 8 cross-built targets (`linux-{amd64,arm64}-{gnu,musl}` via Zig — musl fully static — plus `darwin-{amd64,arm64}` and `windows-{amd64,arm64}`) with `SHA256SUMS.txt`, and the static musl binary runs in an `alpine:3.21` Docker image with no compiler. See [Release Targets and Alpine Docker](/getting-started/release-targets-and-alpine/).
