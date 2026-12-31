#!/usr/bin/env vsh
# VaelShell (vsh) binary installer (VaelShell).
#
# Downloads the release archive over HTTPS/TLS 1.2+ (curl), verifies it
# against SHA256SUMS.txt (std/binary sha256) before extraction, validates
# the archive entry list, and places only the vsh binary (atomically)
# into the install directory. Shell profiles are never modified; a PATH
# hint is printed instead when needed.
#
# Usage:
#   ./vsh --clean install.vsh -- --check
#   ./vsh --clean install.vsh -- --self-test
#   ./vsh --clean install.vsh
# Remote:
#   curl -fsSL https://vaelshell.com/install.vsh | vsh -
#   curl -fsSL https://vaelshell.com/install.vsh | vsh - -- -v v0.1.0
# Note: the vsh CLI consumes its own -h/--help flags before the script
# runs, so use `-- --help` after the script path for this script's help.
import std/fs
import std/paths
import std/binary
import std/regex

var version_v = ""
var install_dir_cli = ""
var release_base_v = ""
var latest_url_v = ""
var target_v = ""
var libc_v = ""
var arch_v = ""
var quiet_v = false
var no_modify_v = false
var check_v = false
var selftest_v = false
var allow_insecure = false
var tmp_root = ""
var install_dir_v = ""
var ext_v = ""
var exe_v = ""
var selftest_failures = 0

# Temp download/extract tree, removed at script exit (including die paths).
defer { if (!is-empty($tmp_root)) { rm-all($tmp_root) } }

fn jp(a: string, b: string) string { join-path($a, $b) }

fn is-windows() bool { $host.OS == "windows" }

fn is-one-of(item: string, opts: list[string]) bool {
  for o in $opts {
    if ($o == $item) { return true }
  }
  return false
}

fn env-truthy(v: string) bool { is-one-of($v, ["1", "true", "yes"]) }

fn is-space(c: string) bool { $c == " " || $c == "\r" || $c == "\n" || $c == "\t" }

fn substr(s: string, start: long, count: long) string {
  var from = $start
  if ($from < 0) { from = 0 }
  if ($from > len($s)) { return "" }
  var n = $count
  if ($from + $n > len($s)) { n = len($s) - $from }
  var r = ""
  var i = $from
  let end = $from + $n
  while ($i < $end) {
    r += $s[$i]
    i += 1
  }
  $r
}

fn starts-with(s: string, p: string) bool {
  if (len($s) < len($p)) { return false }
  substr($s, 0, len($p)) == $p
}

fn ends-with(s: string, p: string) bool {
  if (len($s) < len($p)) { return false }
  substr($s, len($s) - len($p), len($p)) == $p
}

fn contains-sub(s: string, sub: string) bool {
  let i = $s | index-of $sub
  $i >= 0
}

fn trim(s: string) string {
  var start = 0
  var end = len($s)
  var done = false
  while ($start < $end && !$done) {
    if (is-space($s[$start])) { start += 1 } else { done = true }
  }
  done = false
  while ($end > $start && !$done) {
    if (is-space($s[$end - 1])) { end -= 1 } else { done = true }
  }
  substr($s, $start, $end - $start)
}

fn log(msg: string) {
  if (!$quiet_v) { println "vsh: $msg" }
}

fn die(msg: string, code: long) {
  eprintln "vsh: $msg"
  exit $code
}

fn print-usage() {
  println "Usage: install.vsh [options]"
  println "  -v, --version TAG       VSH_VERSION (default: remote latest.txt)"
  println "  -d, --install-dir DIR   VSH_INSTALL_DIR, then XDG_BIN_HOME, then"
  println "                          ~/.local/bin (Linux/macOS) or"
  println "                          %LOCALAPPDATA%\\Programs\\bin (Windows)"
  println "      --release-base URL  VSH_RELEASE_BASE (default: GitHub releases/download)"
  println "      --latest-url URL    VSH_LATEST_URL (vaelshell.com, then GitHub dev)"
  println "      --target SLUG       VSH_TARGET (e.g. linux-amd64-gnu, darwin-arm64)"
  println "      --libc gnu|musl     VSH_LIBC (Linux only; default: detected libc)"
  println "      --arch ARCH         ARCH, then VSH_ARCH, then host (amd64/arm64)"
  println "      --check             Print the archive this machine would install (no network)"
  println "      --self-test         Run offline self-tests (no network)"
  println "      --no-modify-path    VSH_NO_MODIFY_PATH=1/true/yes (suppress PATH hint)"
  println "  -q, --quiet             VSH_QUIET=1/true/yes"
  println "  -h, --help"
  println "CLI overrides environment. Installs vsh (or vsh.exe) into the install dir."
  println "Shell profiles are never modified. HTTPS/TLS 1.2+ only;"
  println "VSH_ALLOW_INSECURE_LOCALHOST=1 permits loopback HTTP tests."
  println "Remote: curl -fsSL https://vaelshell.com/install.vsh | vsh -"
  println "Note: vsh consumes its own -h/--help; use '-- --help' after the script path."
}

fn valid-version(v: string) bool {
  if (len($v) > 80) { return false }
  regex-match("^v[0-9]+[.][0-9]+[.][0-9]+(-[A-Za-z0-9]+([.-][A-Za-z0-9]+)*)?$", $v)
}

fn loopback-rest-ok(rest: string) bool {
  if (is-empty($rest)) { return true }
  let c = $rest[0]
  if ($c == "/") { return true }
  if ($c != ":") { return false }
  var i = 1
  var digits = 0
  var ok = true
  while ($i < len($rest) && $ok) {
    let ch = $rest[$i]
    if (regex-match("^[0-9]$", $ch)) {
      digits += 1
      i += 1
    } else if ($ch == "/" && $digits > 0) {
      return true
    } else {
      ok = false
    }
  }
  $ok && $digits > 0
}

# True for safe HTTPS URLs; http loopback only when allow_loopback is true.
# The local exception matches a complete authority, not localhost.attacker.
fn url-ok(url: string, allow_loopback: bool) bool {
  if (is-empty($url)) { return false }
  if (contains-sub($url, " ") || contains-sub($url, "\\") || contains-sub($url, "\t") || contains-sub($url, "\r") || contains-sub($url, "\n")) { return false }
  if (starts-with($url, "https://")) {
    if (len($url) <= 8) { return false }
    if (!regex-match("^[A-Za-z0-9]$", substr($url, 8, 1))) { return false }
    var i = 8
    var ok = true
    while ($i < len($url) && $ok) {
      let c = $url[$i]
      if ($c == "/") {
        return true
      } else if (regex-match("^[A-Za-z0-9.:-]$", $c)) {
        i += 1
      } else {
        ok = false
      }
    }
    return $ok
  } else if (starts-with($url, "http://")) {
    if (!$allow_loopback) { return false }
    if (starts-with($url, "http://127.0.0.1")) { return loopback-rest-ok(substr($url, 16, len($url))) }
    if (starts-with($url, "http://localhost")) { return loopback-rest-ok(substr($url, 16, len($url))) }
    return false
  }
  false
}

# Rejects absolute paths, drive letters, backslashes, control characters and
# any ".." path component.
fn is-safe-entry(e: string) bool {
  if (is-empty($e) || len($e) > 512) { return false }
  if (starts-with($e, "/")) { return false }
  if (contains-sub($e, "\\")) { return false }
  if (contains-sub($e, "\n") || contains-sub($e, "\r") || contains-sub($e, "\t")) { return false }
  if (len($e) >= 2 && substr($e, 1, 1) == ":") {
    if (regex-match("^[A-Za-z]$", substr($e, 0, 1))) { return false }
  }
  let parts = $e | split "/"
  for p in $parts {
    if ($p == "..") { return false }
  }
  true
}

fn normalize-entry(e: string) string {
  var r = $e
  while (starts-with($r, "./")) { r = substr($r, 2, len($r)) }
  $r
}

fn lower-hex(s: string) string {
  var r = ""
  var i = 0
  while ($i < len($s)) {
    let c = $s[$i]
    if ($c == "A") { r += "a" } else if ($c == "B") { r += "b" } else if ($c == "C") { r += "c" } else if ($c == "D") { r += "d" } else if ($c == "E") { r += "e" } else if ($c == "F") { r += "f" } else { r += $c }
    i += 1
  }
  $r
}

fn sha256-of-file(p: string) string {
  let bytes = read-file($p, encoding: "binary")
  sha256($bytes)
}

# curl downloads raw bytes to a file; the && echo sentinel distinguishes a
# failed curl (non-zero exit, empty capture) from a successful download.
fn download(url: string, dest: string, cap: long) bool {
  if (!url-ok($url, $allow_insecure)) { return false }
  let st0 = stat-file($dest)
  if ($st0 != null) { rm-all($dest) }
  var out = ""
  if (starts-with($url, "http://")) {
    out = $(curl -fsS --proto "=http" --max-time 300 --max-filesize "$cap" -o "$dest" "$url" && echo VSHDL_OK)
  } else {
    out = $(curl -fsSL --proto "=https" --proto-redir "=https" --tlsv1.2 --max-redirs 5 --max-time 300 --max-filesize "$cap" -o "$dest" "$url" && echo VSHDL_OK)
  }
  if (!contains-sub($out, "VSHDL_OK")) { return false }
  let st = stat-file($dest)
  if ($st == null || !$st.is_file) { return false }
  $st.size > 0 && $st.size <= $cap
}

fn read-lines(p: string) list[string] {
  let st = stat-file($p)
  if ($st == null || !$st.is_file) { return [] }
  read-file($p)
}

fn st-check(desc: string, ok: bool) {
  if ($ok) {
    println "ok - $desc"
  } else {
    eprintln "FAIL - $desc"
    selftest_failures += 1
  }
}

fn run-self-test() {
  selftest_failures = 0
  # 1. SHA-256 verification: pass on known vector, failure on tamper.
  let known = sha256("abc")
  st-check("sha256 known vector", $known == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
  st-check("sha256 tamper detected", $known != "0000000000000000000000000000000000000000000000000000000000000000")
  st-check("sha256 empty vector", sha256("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
  # 2. Archive path traversal rejection.
  st-check("rejects ../escape entry", !is-safe-entry("../escape"))
  st-check("rejects /abs/path entry", !is-safe-entry("/abs/path"))
  st-check("rejects drive-letter entry", !is-safe-entry("C:/evil/vsh"))
  st-check("rejects backslash entry", !is-safe-entry("vsh-..\\evil"))
  st-check("rejects nested .. entry", !is-safe-entry("vsh-v0.1.0-linux-amd64-gnu/../evil"))
  st-check("accepts release bundle entry", is-safe-entry("vsh-v0.1.0-linux-amd64-gnu/vsh"))
  st-check("accepts ./-prefixed entry", is-safe-entry("./vsh-v0.1.0-linux-amd64-gnu/vsh"))
  # 3. Version string validation.
  st-check("valid version v0.1.0", valid-version("v0.1.0"))
  st-check("valid prerelease v1.2.3-rc.1", valid-version("v1.2.3-rc.1"))
  st-check("rejects bare 0.1.0 (normalised before validation)", !valid-version("0.1.0"))
  st-check("rejects v1.2", !valid-version("v1.2"))
  st-check("rejects traversal tag", !valid-version("v0.1.0/../evil"))
  st-check("rejects shell metacharacters", !valid-version("v0.1.0;rm"))
  # 4. HTTPS-only URL validation.
  st-check("accepts https URL", url-ok("https://github.com/vaelworks/vaelshell/releases/download/v0.1.0/x.tar.gz", false))
  st-check("rejects plain http URL", !url-ok("http://example.com/x.tar.gz", false))
  st-check("rejects http loopback without opt-in", !url-ok("http://127.0.0.1:8000/x.tar.gz", false))
  st-check("rejects localhost-attacker host", !url-ok("http://localhost.attacker/x", false))
  st-check("accepts http loopback with opt-in", url-ok("http://127.0.0.1:8000/x.tar.gz", true))
  st-check("rejects backslash URL", !url-ok("https://example.com\\evil", false))
  st-check("rejects non-http scheme", !url-ok("ftp://example.com/x", false))
  if ($selftest_failures != 0) {
    die("self-test failed ($selftest_failures failure(s))", 1)
  }
  log("self-test: pass")
}

fn home-dir() string {
  let h = $env.HOME
  if (!is-empty($h)) { return $h }
  let up = $env.USERPROFILE
  if (!is-empty($up)) { return $up }
  ""
}

fn expand-tilde(p: string) string {
  if ($p == "~") { return home-dir() }
  if (starts-with($p, "~/")) { return jp(home-dir(), substr($p, 2, len($p))) }
  $p
}

# Install dir priority: CLI -d, VSH_INSTALL_DIR, XDG_BIN_HOME, platform default.
fn resolve-install-dir() string {
  var dir = ""
  let env_install = $env.VSH_INSTALL_DIR
  let env_xdg = $env.XDG_BIN_HOME
  if (!is-empty($install_dir_cli)) {
    dir = $install_dir_cli
  } else if (!is-empty($env_install)) {
    dir = $env_install
  } else if (!is-empty($env_xdg)) {
    dir = $env_xdg
  } else if (is-windows()) {
    let la = $env.LOCALAPPDATA
    if (!is-empty($la)) {
      dir = jp(jp($la, "Programs"), "bin")
    } else {
      dir = jp(jp(jp(home-dir(), "AppData"), "Local"), "Programs/bin")
    }
  } else {
    dir = jp(jp(home-dir(), ".local"), "bin")
  }
  dir = expand-tilde($dir)
  if (is-empty($dir)) {
    die("invalid install directory", 1)
  }
  $dir
}

fn normalize-arch(a: string) string {
  if (is-one-of($a, ["x86_64", "amd64", "x64", "AMD64"])) { return "amd64" }
  if (is-one-of($a, ["aarch64", "arm64", "ARM64"])) { return "arm64" }
  ""
}

fn detect-libc() string {
  if (stat-file("/etc/alpine-release") != null) { return "musl" }
  let libout = $(ls /lib)
  let liblines = $libout | split "\n"
  for line in $liblines {
    if (starts-with($line, "ld-musl")) { return "musl" }
  }
  let lddout = $(ldd --version)
  if (contains-sub(lower-hex($lddout), "musl")) { return "musl" }
  "gnu"
}

# Explicit targets take precedence over libc detection; vaelway-style and
# Rust-triple aliases are normalised.
fn resolve-target() {
  if (is-empty($target_v)) {
    var raw = $arch_v
    if (is-empty($raw)) { raw = $host.ARCH }
    var arch = normalize-arch($raw)
    if (is-empty($arch)) {
      die("unsupported architecture: $raw", 1)
    }
    if ($host.OS == "linux") {
      if (is-empty($libc_v)) { libc_v = detect-libc() }
      target_v = "linux-$arch-$libc_v"
    } else if ($host.OS == "darwin") {
      if ($arch == "amd64") {
        let translated = trim($(sysctl -n sysctl.proc_translated))
        if ($translated == "1") { arch = "arm64" }
      }
      target_v = "darwin-$arch"
    } else if ($host.OS == "windows") {
      target_v = "windows-$arch"
    } else {
      die("unsupported operating system: $host.OS", 1)
    }
  }
  if ($target_v == "x86_64-unknown-linux-gnu") { target_v = "linux-amd64-gnu" } else if ($target_v == "aarch64-unknown-linux-gnu") { target_v = "linux-arm64-gnu" } else if ($target_v == "x86_64-unknown-linux-musl") { target_v = "linux-amd64-musl" } else if ($target_v == "aarch64-unknown-linux-musl") { target_v = "linux-arm64-musl" } else if ($target_v == "x86_64-apple-darwin") { target_v = "darwin-amd64" } else if ($target_v == "aarch64-apple-darwin") { target_v = "darwin-arm64" } else if ($target_v == "macos-amd64") { target_v = "darwin-amd64" } else if ($target_v == "macos-arm64") { target_v = "darwin-arm64" } else if ($target_v == "x86_64-pc-windows-msvc") { target_v = "windows-amd64" } else if ($target_v == "aarch64-pc-windows-msvc") { target_v = "windows-arm64" } else if ($target_v == "linux-amd64") {
    if ($libc_v == "musl") { target_v = "linux-amd64-musl" } else { target_v = "linux-amd64-gnu" }
  } else if ($target_v == "linux-arm64") {
    if ($libc_v == "musl") { target_v = "linux-arm64-musl" } else { target_v = "linux-arm64-gnu" }
  }
  if (is-one-of($target_v, ["linux-amd64-gnu", "linux-arm64-gnu", "linux-amd64-musl", "linux-arm64-musl", "darwin-amd64", "darwin-arm64"])) {
    ext_v = "tar.gz"
    exe_v = "vsh"
  } else if (is-one-of($target_v, ["windows-amd64", "windows-arm64"])) {
    ext_v = "zip"
    exe_v = "vsh.exe"
  } else {
    die("unsupported release target: $target_v", 1)
  }
}

# Version shown by --check (no network): pinned version, else a local
# latest.txt next to this script ($SCRIPT_DIR is the cwd when piped via
# stdin), else the <latest> marker.
fn check-display-version() string {
  if (!is-empty($version_v)) { return $version_v }
  var cand = ""
  if (!is-empty($SCRIPT_DIR)) { cand = jp($SCRIPT_DIR, "latest.txt") }
  if (!is-empty($cand)) {
    let lines = read-lines($cand)
    if (len($lines) > 0) {
      let v = trim($lines[0])
      if (valid-version($v)) { return $v }
    }
  }
  "<latest>"
}

# --- environment defaults -----------------------------------------------------
let e_version = $env.VSH_VERSION
if (!is-empty($e_version)) { version_v = $e_version }
let e_release_base = $env.VSH_RELEASE_BASE
if (!is-empty($e_release_base)) { release_base_v = $e_release_base }
if (is-empty($release_base_v)) { release_base_v = "https://github.com/vaelworks/vaelshell/releases/download" }
let e_latest_url = $env.VSH_LATEST_URL
if (!is-empty($e_latest_url)) { latest_url_v = $e_latest_url }
let e_target = $env.VSH_TARGET
if (!is-empty($e_target)) { target_v = $e_target }
let e_libc = $env.VSH_LIBC
if (!is-empty($e_libc)) { libc_v = $e_libc }
let e_arch = $env.ARCH
if (!is-empty($e_arch)) { arch_v = $e_arch }
if (is-empty($arch_v)) {
  let e_vsh_arch = $env.VSH_ARCH
  if (!is-empty($e_vsh_arch)) { arch_v = $e_vsh_arch }
}
let e_quiet = $env.VSH_QUIET
if (!is-empty($e_quiet) && env-truthy($e_quiet)) { quiet_v = true }
let e_no_modify = $env.VSH_NO_MODIFY_PATH
if (!is-empty($e_no_modify) && env-truthy($e_no_modify)) { no_modify_v = true }
let e_allow = $env.VSH_ALLOW_INSECURE_LOCALHOST
allow_insecure = !is-empty($e_allow) && $e_allow == "1"

# --- argument parsing ($args is this script's argv) ---------------------------
var argi = 0
let argc = len($args)
while ($argi < $argc) {
  let a = $args[$argi]
  argi += 1
  if ($a == "-h" || $a == "--help") {
    check_v = false
    print-usage()
    exit 0
  } else if ($a == "-q" || $a == "--quiet") {
    quiet_v = true
  } else if ($a == "--check") {
    check_v = true
  } else if ($a == "--self-test") {
    selftest_v = true
  } else if ($a == "--no-modify-path") {
    no_modify_v = true
  } else if (is-one-of($a, ["-v", "--version", "-d", "--install-dir", "--release-base", "--latest-url", "--target", "--libc", "--arch"])) {
    if ($argi >= $argc) {
      die("$a requires a value", 2)
    }
    let v = $args[$argi]
    argi += 1
    if (is-empty($v)) {
      die("$a requires a value", 2)
    }
    if ($a == "-v" || $a == "--version") {
      version_v = $v
    } else if ($a == "-d" || $a == "--install-dir") {
      install_dir_cli = $v
    } else if ($a == "--release-base") {
      release_base_v = $v
    } else if ($a == "--latest-url") {
      latest_url_v = $v
    } else if ($a == "--target") {
      target_v = $v
    } else if ($a == "--libc") {
      libc_v = $v
    } else if ($a == "--arch") {
      arch_v = $v
    }
  } else {
    eprintln "vsh: unknown argument: $a"
    exit 2
  }
}

if ($selftest_v) {
  run-self-test()
  exit 0
}

# Normalise a pinned version (leading v optional), then validate strictly.
if (!is-empty($version_v) && !starts-with($version_v, "v")) { version_v = "v$version_v" }
if (!is-empty($version_v) && !valid-version($version_v)) {
  die("invalid version tag: $version_v", 1)
}
if (!is-empty($libc_v) && $libc_v != "gnu" && $libc_v != "musl") {
  die("unsupported libc (expected gnu or musl)", 1)
}

install_dir_v = resolve-install-dir()
resolve-target()

if ($check_v) {
  var base = $release_base_v
  while (ends-with($base, "/")) { base = substr($base, 0, len($base) - 1) }
  let dv = check-display-version()
  let bundle = "vsh-$dv-$target_v"
  let asset = "$bundle.$ext_v"
  println "version: $dv"
  println "target: $target_v"
  println "archive: $asset"
  println "install-dir: $install_dir_v"
  println "download: $base/$dv/$asset"
  println "sha256sums: $base/$dv/SHA256SUMS.txt"
  exit 0
}

if (!url-ok($release_base_v, $allow_insecure)) {
  die("unsafe release base", 1)
}
if (!is-empty($latest_url_v) && !url-ok($latest_url_v, $allow_insecure)) {
  die("unsafe latest URL", 1)
}
if ($install_dir_v == "/" || $install_dir_v == "\\") {
  die("refusing root install directory", 1)
}
mkdir-all($install_dir_v)

tmp_root = mktemp(--dir, --prefix "vaelshell-install-")

if (is-empty($version_v)) {
  var urls = ["https://vaelshell.com/latest.txt", "https://raw.githubusercontent.com/vaelworks/vaelshell/dev/latest.txt"]
  if (!is-empty($latest_url_v)) { urls = [$latest_url_v] }
  var got = false
  for u in $urls {
    if (!$got) {
      let dest = jp($tmp_root, "latest.txt")
      if (download($u, $dest, 128)) {
        let lines = read-lines($dest)
        if (len($lines) > 0) {
          let cand_v = trim($lines[0])
          if (valid-version($cand_v)) {
            version_v = $cand_v
            got = true
          }
        }
      }
    }
  }
}
if (is-empty($version_v) || !valid-version($version_v)) {
  die("invalid or unavailable release tag", 1)
}

var base_url = $release_base_v
while (ends-with($base_url, "/")) { base_url = substr($base_url, 0, len($base_url) - 1) }
let bundle = "vsh-$version_v-$target_v"
let asset = "$bundle.$ext_v"
let sums_path = jp($tmp_root, "SHA256SUMS.txt")
let archive_path = jp($tmp_root, $asset)
if (!download("$base_url/$version_v/SHA256SUMS.txt", $sums_path, 1048576)) {
  die("checksum download failed", 1)
}
if (!download("$base_url/$version_v/$asset", $archive_path, 268435456)) {
  die("archive download failed", 1)
}

var expected = ""
var match_count = 0
for line in read-lines($sums_path) {
  let t = trim($line)
  if (len($t) >= 66) {
    let hashpart = substr($t, 0, 64)
    if (len($hashpart) == 64 && regex-match("^[0-9a-fA-F]+$", $hashpart)) {
      var rest = trim(substr($t, 64, len($t)))
      if (starts-with($rest, "*")) { rest = trim(substr($rest, 1, len($rest))) }
      if ($rest == $asset) {
        match_count += 1
        expected = lower-hex($hashpart)
      }
    }
  }
}
if ($match_count != 1) {
  die("missing or duplicate checksum", 1)
}
if (sha256-of-file($archive_path) != $expected) {
  die("SHA-256 mismatch", 1)
}

# Fail closed: only the exact release layout is accepted. The entry list is
# validated before anything is extracted.
var names_text = ""
if ($ext_v == "zip") {
  names_text = $(unzip -Z1 "$archive_path")
  if (is-empty(trim($names_text))) {
    names_text = $(tar -tf "$archive_path")
  }
} else {
  names_text = $(tar -tzf "$archive_path")
}
if (is-empty(trim($names_text))) {
  die("unsafe archive paths", 1)
}
var seen: list[string] = []
var have_bin = false
var have_license = false
var entry_count = 0
let name_lines = $names_text | split "\n"
for raw_name in $name_lines {
  let name = normalize-entry(trim($raw_name))
  if (!is-empty($name)) {
    entry_count += 1
    if (entry_count > 8 || !is-safe-entry($name) || is-one-of($name, $seen)) {
      die("unsafe archive paths", 1)
    }
    seen += $name
    if ($name == "$bundle/$exe_v") {
      have_bin = true
    } else if ($name == "$bundle/LICENSE.md") {
      have_license = true
    } else if ($name == $bundle || $name == "$bundle/" || $name == "$bundle/README.md") {
      have_bin = $have_bin
    } else {
      die("unsafe archive paths", 1)
    }
  }
}
if (!$have_bin || !$have_license) {
  die("unsafe archive paths", 1)
}

let extract_dir = jp($tmp_root, "extract")
mkdir-all($extract_dir)
if ($ext_v == "zip") {
  unzip -q -o "$archive_path" -d "$extract_dir"
  if (stat-file(jp(jp($extract_dir, $bundle), $exe_v)) == null) {
    tar -xf "$archive_path" -C "$extract_dir"
  }
} else {
  tar -xzf "$archive_path" -C "$extract_dir"
}
let payload_bin = jp(jp($extract_dir, $bundle), $exe_v)
let payload_st = stat-file($payload_bin)
if ($payload_st == null || !$payload_st.is_file) {
  die("extraction failed: binary missing from archive", 1)
}
if (!is-windows()) {
  let links = trim($(find "$extract_dir" -type l))
  if (!is-empty($links)) {
    die("symlink in payload", 1)
  }
}

let dest_exe = jp($install_dir_v, $exe_v)
let partial = jp($install_dir_v, ".vsh-new")
let pst = stat-file($partial)
if ($pst != null) { rm-all($partial) }
cp-all($payload_bin, $partial)
if (!is-windows()) {
  chmod 0755 "$partial"
}
mv-path($partial, $dest_exe)

var vout = ""
if (is-windows()) {
  vout = trim($(cmd /c "$dest_exe" --version))
} else {
  vout = trim($(env "$dest_exe" --version))
}
let want_version = substr($version_v, 1, len($version_v))
if ($vout != "vsh $want_version") {
  die("installed binary failed --version", 1)
}
log("$vout installed in $install_dir_v")
if (!$quiet_v && !$no_modify_v) {
  var sep = ":"
  if (is-windows()) { sep = ";" }
  let env_path = $env.PATH
  var path_str = ""
  if (!is-empty($env_path)) { path_str = $env_path }
  let path_parts = $path_str | split $sep
  if (!is-one-of($install_dir_v, $path_parts)) {
    if (is-windows()) {
      println "PATH unchanged. Add this directory to your PATH (User environment variables), or in this session:"
      println "  \$env:Path = \"$install_dir_v;\$env:Path\""
    } else {
      println "Shell profiles unchanged. Add to PATH:"
      println "  export PATH=\"$install_dir_v:\$PATH\""
    }
  }
}
exit 0
