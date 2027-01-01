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
let tool_dir = path-join $SCRIPT_DIR "bin"
let tool_path = path-join $tool_dir $tool_name
println "candidate: $tool_path"
```

`$host.OS`, `$host.ARCH`, `$host.OS_FAMILY`, `$host.EXE_SUFFIX`, and
`$host.PATH_SEP` are read-only host values. Use `EXE_SUFFIX` when forming an
executable filename and `PATH_SEP` only when a format specifically needs the
platform path-list delimiter.

> **Note:** `$host.OS` is always normalized to `"windows"`, `"linux"`, or
> `"darwin"` — unlike the raw `$env.OS` inherited from Windows, which is
> `"Windows_NT"`. Branch on `$host.OS` for a specific platform (for example
> `$host.OS == "windows"`); use `$host.OS_FAMILY` (`"windows"` vs `"unix"`)
> only for broader family checks.

## 2. Resolve and add a path portably

```vsh
import std/paths

let source_dir = path-resolve $SCRIPT_DIR
let cache_dir = path-join $source_dir "cache"

if (!path-has $cache_dir) {
  path-add $cache_dir --prepend
}
println "PATH entry: $cache_dir"
```

`path-join` joins path components; `path-resolve` resolves a path against the
current evaluator directory; `path-has` checks whether a directory is already
in `PATH`; `path-add` updates the current evaluator's `PATH`. The change does
not update the calling shell after the script exits. (These are the canonical
`area-verb` names; the legacy verb-first spellings such as `join-path` and
`add-path` remain working aliases.)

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

if ($host.OS == "windows") {
  import std/winreg
  let current = winreg-get "HKCU/Software/Acme/Tool" --name "InstallDir"
  println "Install directory: $current"
}
```

`winreg-get` returns `null` when the requested key/value is not found (the
legacy `reg-get` spelling remains a working alias). Registry key paths use
forward slashes (for example `winreg-get "HKCU/Environment" --name "PATH"`).
Registry reads and writes are Windows-only; keep the rest of the script
independent of that branch.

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

Branch on `$host.OS` and import the matching platform module — commands fail
cleanly without their import and with a platform error on the wrong OS:

```vsh
import std/keychain
import std/fs

if ($host.OS == "windows") {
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

> **Note:** OS-specific `win/*`, `linux/*`, and `darwin/*` modules can be imported
> unconditionally at the top of a cross-platform script — importing always succeeds on
> every OS. Only *calling* a function from such a module on a non-matching OS throws a
> platform error, so branch on `$host.OS` around the calls. See
> [OS Modules](/stdlib/os-modules/).
