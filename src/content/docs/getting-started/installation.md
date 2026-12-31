---
title: Installation
description: Install a prebuilt VaelShell binary with the hosted one-liners, or build from source with Blood, verify vsh, and run scripts by shebang.
---

## Install prebuilt binary

The fastest way to get `vsh` is the prebuilt-binary installer hosted at `https://vaelshell.com/`. Pick whichever runtime you already have — all four installers are equivalent:

```sh
# Bash (Linux / macOS; also Git Bash on Windows) — targets/options go after `bash -s --`
curl -fsSL https://vaelshell.com/install.sh | bash -s --
```

```powershell
# PowerShell (Windows PowerShell 5.1+ or pwsh 7+)
irm https://vaelshell.com/install.ps1 | iex
```

```sh
# VaelJS (vjs) — --allow-remote fetches the script from the https:// URL;
# --allow-all grants the fs/env/sys/run access the installer needs
vjs --allow-remote --allow-all https://vaelshell.com/install.vjs
```

```sh
# VaelShell itself
curl -fsSL https://vaelshell.com/install.vsh | vsh -
```

The installers download the release archive for your platform over HTTPS (TLS 1.2+) only, verify its **SHA-256** against `SHA256SUMS.txt` **before extraction**, and place only the `vsh` binary atomically into the install directory. They never mutate shell profiles (no edits to `.bashrc`, `.zshrc`, `.profile`, …) — at most they print a `PATH` hint.

Standard controls (environment variables are overridden by the equivalent CLI flags where present; in PowerShell scripts the switches are `-Check` / `-SelfTest`):

- `VSH_VERSION` — pin an exact release tag (e.g. `v0.1.0`); it beats the hosted `latest.txt` at `https://vaelshell.com/latest.txt`, which is the default version source.
- `VSH_INSTALL_DIR` > `XDG_BIN_HOME` > `~/.local/bin` (Linux/macOS) or `%LOCALAPPDATA%\Programs\bin` (Windows) — where `vsh` is installed.
- `ARCH` > `VSH_ARCH` — force the target architecture (`amd64`/`arm64`); otherwise the host architecture is detected.
- `VSH_LIBC=gnu|musl` — on Linux, choose the glibc (`gnu`) or fully static musl (`musl`) build; otherwise the libc is detected.
- `--check` / `-Check` — print the archive this machine would install, with no network access and no changes.
- `--self-test` / `-SelfTest` — run the installer's offline self-tests (no network), covering the same SHA-256 verification, HTTPS-only, and no-shell-profile-mutation guarantees.

VaelShell scripts use the `.vsh` or `.vash` extension — `.vash` avoids collisions with shader files and V scripts — and modules use `.vshm`.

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
