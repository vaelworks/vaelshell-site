---
title: Release Targets and Alpine Docker
description: The 8-target cross-build matrix (GNU, musl, macOS, Windows) and the Alpine musl Docker image.
---

One Linux x86_64 host cross-builds all **8 release targets** via `eng/build-target.sh`
(Blood IR shards + every `native-src:` C FFI file compiled with the target toolchain and
linked alongside). Linux GNU targets use Zig; musl targets are fully static.

| Slug | Target | Notes |
| --- | --- | --- |
| `linux-amd64-gnu` | `x86_64-linux-gnu.2.28` | glibc ≥ 2.28 floor verified |
| `linux-arm64-gnu` | `aarch64-linux-gnu.2.28` | glibc ≥ 2.28 floor verified |
| `linux-amd64-musl` | `x86_64-linux-musl` | fully static (`-static -s`), no `DT_NEEDED` |
| `linux-arm64-musl` | `aarch64-linux-musl` | fully static (`-static -s`), no `DT_NEEDED` |
| `darwin-amd64` | `x86_64-macos.14.0` | `llvm-link` merge + zig cc |
| `darwin-arm64` | `aarch64-macos.14.0` | `llvm-link` merge + zig cc |
| `windows-amd64` | `x86_64-pc-windows-msvc` | `lld-link` + xwin sysroot (`XWIN_DIR`) |
| `windows-arm64` | `aarch64-pc-windows-msvc` | `lld-link` + xwin sysroot (`XWIN_DIR`) |

```sh
./eng/build-target.sh linux-amd64-musl vaelshell.cli.main /tmp/vsh-musl
./eng/build-target.sh linux-amd64-musl vaelshell.e2e.main /tmp/vsh-e2e-musl
/tmp/vsh-e2e-musl /tmp/vsh-musl   # standalone E2E suite, no Blood needed
```

`cmd/vsh-e2e` (`vaelshell.e2e.main`) is a prebuilt test binary: pass the packaged `vsh`
path as its first argument (or `$VSH_BIN`). It spawns that binary across version/help,
`-c` language features, `std/json|yaml|binary|regex|fs`, `protect`/`unprotect`,
`check`/`inspect`/`test`/`complete` JSON surfaces, `--no-exec`/`--readonly-fs`
sandboxing, and untrusted `.vshrc` handling — exiting 0 iff all checks pass. Tagged
releases build all 8 archives plus `vsh-e2e` per target, run E2E natively (GNU, macOS,
Windows) and inside `alpine:3.21` (musl), then publish `SHA256SUMS.txt` with the GitHub
Release.

## Alpine Docker

The Alpine image (`alpine:3.21`, prebuilt static musl `vsh`, no compiler) runs the
static musl binary with no `DT_NEEDED` dependencies:

```sh
./eng/build-target.sh linux-amd64-musl vaelshell.cli.main /tmp/vsh-musl
cp /tmp/vsh-musl ./vsh
docker build -t vsh .
docker run --rm vsh --version
```
