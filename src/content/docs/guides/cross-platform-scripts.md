---
title: Cross-Platform Scripts
description: Use VaelShell host and path APIs to write scripts for Linux, macOS, and Windows.
---

# Write portable scripts

Prefer VaelShell's host metadata and path helpers to shell-specific assumptions.
This recipe inspects the platform, adds a tool directory to `PATH`, handles a
Windows-only registry setting, and reads/writes text with an explicit encoding.

## 1. Inspect the host and build an executable name

```vsh
#!/usr/bin/env vsh
import std/paths

println "OS=$host.OS ARCH=$host.ARCH family=$host.OS_FAMILY"
println "path separator=$host.PATH_SEP executable suffix=$host.EXE_SUFFIX"

let tool_name = "worker$host.EXE_SUFFIX"
let tool_dir = join-path $SCRIPT_DIR "bin"
let tool_path = join-path $tool_dir $tool_name
println "candidate: $tool_path"
```

`$host.OS`, `$host.ARCH`, `$host.OS_FAMILY`, `$host.EXE_SUFFIX`, and
`$host.PATH_SEP` are read-only host values. Use `EXE_SUFFIX` when forming an
executable filename and `PATH_SEP` only when a format specifically needs the
platform path-list delimiter.

## 2. Resolve and add a path portably

```vsh
import std/paths

let source_dir = resolve-path $SCRIPT_DIR
let cache_dir = join-path $source_dir "cache"

if (!has-path $cache_dir) {
  add-path $cache_dir --prepend
}
println "PATH entry: $cache_dir"
```

`join-path` joins path components; `resolve-path` resolves a path against the
current evaluator directory; `has-path` checks whether a directory is already
in `PATH`; `add-path` updates the current evaluator's `PATH`. The change does
not update the calling shell after the script exits.

## 3. Gate privileged and Windows-only operations

Check elevation before attempting a task that needs administrator/root
permissions. Import `std/winreg` only in a Windows branch; registry functions
fail on non-Windows hosts.

```vsh
if (is-elevated) {
  println "Running with elevated privileges"
} else {
  println "Running without elevation"
}

if ($host.OS_FAMILY == "windows") {
  import std/winreg
  let current = reg-get "HKCU\\Software\\Acme\\Tool" --name "InstallDir"
  println "Install directory: $current"
}
```

`reg-get` returns `null` when the requested key/value is not found. Registry
reads and writes are Windows-only; keep the rest of the script independent of
that branch.

## 4. Read and write text with a known encoding

Text-mode `read-file` returns a list of lines. `write-file` accepts an
`encoding:` option; choose one explicitly when exchanging files with a system
that does not use UTF-8.

```vsh
let lines = read-file "input.txt" --encoding "utf-8"
write-file "output.txt" $lines --encoding "utf-8"

let legacy = read-file "legacy.txt" --encoding "latin1"
write-file "converted.txt" $legacy --encoding "utf-8"
```

Supported text encodings include `utf-8` (the default), `utf-8-bom`,
`utf-16le`, `utf-16be`, `latin1`/`iso-8859-1`, and strict 7-bit `ascii`.
`binary` reads and writes raw bytes rather than text lines.

## 5. Decide whether POSIX fallback commands are appropriate

On Unix, POSIX fallback commands are disabled by default; Windows enables them
by default. Opt in when a script intentionally uses the built-in fallback set
and you need consistent availability on a minimal host:

```sh
vsh --posix-fallbacks run portable.vsh
```

Fallbacks do not replace real executables on Unix. For portable scripts, prefer
VaelShell builtins and standard-library functions when available, and treat
external command availability as an explicit dependency.

## 6. Reach for the top-level OS modules

Branch on `$host.OS_FAMILY` and import the matching platform module — commands fail
cleanly without their import and with a platform error on the wrong OS:

```vsh
import std/keychain
import std/fs

if ($host.OS_FAMILY == "windows") {
  import win/scheduler
  import win/acl
} else if ($host.OS == "linux") {
  import linux/mounts
  import linux/systemd
  let root = mount-find "/"
  println "root fs: $root.fstype"
} else if ($host.OS == "darwin") {
  import darwin/launchd
  import darwin/plists
}
let tok = keychain-get "git.example.com" "ted"   // std/keychain dispatches per-OS
let logs = glob("**/*.log", --dir $SCRIPT_DIR)   // std/fs, recursive **
```

`win/registry` (also `std/winreg`), `win/accounts`, `win/creds`, `linux/libsecret`
(FFI), and `darwin/keychain` round out the set — see [OS Modules](/stdlib/os-modules/).
