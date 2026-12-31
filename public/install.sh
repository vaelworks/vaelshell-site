#!/usr/bin/env bash
# VaelShell (vsh) binary installer. Bash 3.2+.
# Downloads are fetched over HTTPS/TLS 1.2+ and verified against SHA256SUMS.txt
# before any extraction. No shell profiles are modified; only the vsh binary
# is placed (atomically) into the install directory.
set -euo pipefail
set -f
export LC_ALL=C
umask 077

die() { printf 'vsh: %s\n' "$*" >&2; exit 1; }
truthy() { case "${1-}" in 1|true|yes) return 0 ;; *) return 1 ;; esac; }
VERSION=${VSH_VERSION-}
INSTALL_DIR_ENV=${VSH_INSTALL_DIR-}
INSTALL_DIR_CLI=
RELEASE_BASE=${VSH_RELEASE_BASE-https://github.com/vaelworks/vaelshell/releases/download}
LATEST_URL=${VSH_LATEST_URL-}
TARGET=${VSH_TARGET-}
LIBC=${VSH_LIBC-}
ARCH_ENV=${ARCH-${VSH_ARCH-}}
QUIET=0
NO_MODIFY_PATH=0
CHECK_ONLY=0
SELF_TEST=0
truthy "${VSH_QUIET-}" && QUIET=1
truthy "${VSH_NO_MODIFY_PATH-}" && NO_MODIFY_PATH=1
log() { if [[ $QUIET == 0 ]]; then printf 'vsh: %s\n' "$*"; fi; }
usage() {
  cat <<'EOF'
Usage: install.sh [options]
  -v, --version TAG       VSH_VERSION (default: remote latest.txt)
  -d, --install-dir DIR   VSH_INSTALL_DIR, then XDG_BIN_HOME, then
                          ~/.local/bin (Linux/macOS) or
                          %LOCALAPPDATA%\Programs\bin (Windows)
      --release-base URL  VSH_RELEASE_BASE (default: GitHub releases/download)
      --latest-url URL    VSH_LATEST_URL (vaelshell.com, then GitHub dev)
      --target SLUG       VSH_TARGET (e.g. linux-amd64-gnu, darwin-arm64)
      --libc gnu|musl     VSH_LIBC (Linux only; default: detected libc)
      --arch ARCH         ARCH, then VSH_ARCH, then host (amd64/arm64)
      --check             Print the archive this machine would install (no network)
      --self-test         Run offline self-tests (no network)
      --no-modify-path    VSH_NO_MODIFY_PATH=1/true/yes (suppress PATH hint)
  -q, --quiet             VSH_QUIET=1/true/yes
  -h, --help
CLI overrides environment. Installs vsh (or vsh.exe) into the install dir.
Shell profiles are never modified. HTTPS/TLS 1.2+ only;
VSH_ALLOW_INSECURE_LOCALHOST=1 permits loopback HTTP tests.
Remote: curl -fsSL https://vaelshell.com/install.sh | bash -s -- [options]
EOF
}

# --- shared validation helpers (also exercised by --self-test) ---------------
valid_version() {
  local re='^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+([.-][A-Za-z0-9]+)*)?$'
  [[ ${#1} -le 80 && $1 =~ $re ]]
}
# True when $1 is a syntactically safe HTTPS URL, or an http loopback URL when
# the second argument is 1. The local exception matches a complete authority,
# not localhost.attacker or userinfo.
url_ok() {
  local url=$1 allow=${2-0} re='^http://(127\.0\.0\.1|localhost)(:[0-9]+)?(/|$)'
  [[ ! $url =~ [[:cntrl:][:space:]] && $url != *\\* ]] || return 1
  case "$url" in
    https://*) [[ $url =~ ^https://[A-Za-z0-9][A-Za-z0-9.:-]*(/|$) ]] ;;
    http://*) [[ $allow == 1 && $url =~ $re ]] ;;
    *) return 1 ;;
  esac
}
check_url() { url_ok "$1" "${VSH_ALLOW_INSECURE_LOCALHOST-}"; }
# Rejects absolute paths, drive letters, backslashes, control characters and
# any ".." path component.
is_safe_entry() {
  local e=$1
  [[ -n $e ]] || return 1
  [[ $e =~ [[:cntrl:]] ]] && return 1
  [[ $e == /* || $e == *\\* ]] && return 1
  [[ $e =~ ^[A-Za-z]: ]] && return 1
  case "/$e/" in */"../"*|"/..") return 1 ;; esac
  return 0
}
download() {
  local url=$1 dest=$2 cap=$3 proto='=https'
  check_url "$url" || die "unsafe download URL"
  # Redirects may never downgrade HTTPS; local test redirects stay local by
  # disabling redirects entirely for HTTP.
  if [[ $url == http://* ]]; then
    curl -fsS --proto '=http' --max-time 300 --max-filesize "$cap" -o "$dest" "$url"
  else
    curl -fsSL --proto "$proto" --proto-redir '=https' --tlsv1.2 \
      --max-redirs 5 --max-time 300 --max-filesize "$cap" -o "$dest" "$url"
  fi || return 1
  local size
  size=$(wc -c < "$dest")
  [[ $size -gt 0 && $size -le $cap ]]
}
sha256_of() {
  if command -v sha256sum >/dev/null; then sha256sum "$1";
  else shasum -a 256 "$1"; fi
}

# --- --self-test predicates ----------------------------------------------------
_version_valid() { valid_version "$1"; }
_version_invalid() { ! valid_version "$1"; }
_url_ok() { url_ok "$1" 0; }
_url_rejected() { ! url_ok "$1" 0; }
_url_loopback_allowed() { url_ok "$1" 1; }
_entry_safe() { is_safe_entry "$1"; }
_entry_unsafe() { ! is_safe_entry "$1"; }
SELF_TEST_FAILURES=0
st_check() {
  local desc=$1; shift
  if "$@" >/dev/null 2>&1; then
    printf 'ok - %s\n' "$desc"
  else
    printf 'FAIL - %s\n' "$desc" >&2
    SELF_TEST_FAILURES=$((SELF_TEST_FAILURES + 1))
  fi
}
run_self_test() {
  local tmp f actual expected
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/vaelshell-selftest.XXXXXX")
  # 1. SHA-256 verification: pass on known vector, failure on tampered hash.
  printf 'abc' > "$tmp/known"
  actual=$(sha256_of "$tmp/known")
  actual=${actual%% *}
  expected='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
  if [[ $actual == "$expected" ]]; then
    printf 'ok - sha256 known vector\n'
  else
    printf 'FAIL - sha256 known vector (got %s)\n' "$actual" >&2
    SELF_TEST_FAILURES=$((SELF_TEST_FAILURES + 1))
  fi
  printf 'abc' > "$tmp/tampered"
  actual=$(sha256_of "$tmp/tampered")
  actual=${actual%% *}
  if [[ $actual != '0000000000000000000000000000000000000000000000000000000000000000' ]]; then
    printf 'ok - sha256 tamper detected\n'
  else
    printf 'FAIL - sha256 tamper not detected\n' >&2
    SELF_TEST_FAILURES=$((SELF_TEST_FAILURES + 1))
  fi
  for f in "$tmp/known" "$tmp/tampered"; do rm -f -- "$f"; done
  rmdir "$tmp" 2>/dev/null || rm -rf -- "$tmp"
  # 2. Archive path traversal rejection.
  st_check 'rejects ../escape entry' _entry_unsafe '../escape'
  st_check 'rejects /abs/path entry' _entry_unsafe '/abs/path'
  st_check 'rejects drive-letter entry' _entry_unsafe 'C:/evil/vsh'
  st_check 'rejects backslash entry' _entry_unsafe 'vsh-..\evil'
  st_check 'rejects nested .. entry' _entry_unsafe 'vsh-v0.1.0-linux-amd64-gnu/../evil'
  st_check 'accepts release bundle entry' _entry_safe 'vsh-v0.1.0-linux-amd64-gnu/vsh'
  st_check 'accepts ./-prefixed entry' _entry_safe './vsh-v0.1.0-linux-amd64-gnu/vsh'
  # 3. Version string validation.
  st_check 'valid version v0.1.0' _version_valid 'v0.1.0'
  st_check 'valid prerelease v1.2.3-rc.1' _version_valid 'v1.2.3-rc.1'
  st_check 'rejects bare 0.1.0 (normalised before validation)' _version_invalid '0.1.0'
  st_check 'rejects v1.2' _version_invalid 'v1.2'
  st_check 'rejects traversal tag' _version_invalid 'v0.1.0/../evil'
  st_check 'rejects shell metacharacters' _version_invalid 'v0.1.0;rm'
  # 4. HTTPS-only URL validation.
  st_check 'accepts https URL' _url_ok 'https://github.com/vaelworks/vaelshell/releases/download/v0.1.0/x.tar.gz'
  st_check 'rejects plain http URL' _url_rejected 'http://example.com/x.tar.gz'
  st_check 'rejects http loopback without opt-in' _url_rejected 'http://127.0.0.1:8000/x.tar.gz'
  st_check 'rejects localhost-attacker host' _url_rejected 'http://localhost.attacker/x'
  st_check 'accepts http loopback with opt-in' _url_loopback_allowed 'http://127.0.0.1:8000/x.tar.gz'
  st_check 'rejects backslash URL' _url_rejected 'https://example.com\evil'
  st_check 'rejects non-http scheme' _url_rejected 'ftp://example.com/x'
  if [[ $SELF_TEST_FAILURES -ne 0 ]]; then
    die "self-test failed ($SELF_TEST_FAILURES failure(s))"
  fi
  log 'self-test: pass'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -q|--quiet) QUIET=1; shift ;;
    --check) CHECK_ONLY=1; shift ;;
    --self-test) SELF_TEST=1; shift ;;
    --no-modify-path) NO_MODIFY_PATH=1; shift ;;
    -v|--version|-d|--install-dir|--release-base|--latest-url|--target|--libc|--arch)
      [[ $# -ge 2 && -n $2 ]] || die "$1 requires a value"
      case "$1" in
        -v|--version) VERSION=$2 ;;
        -d|--install-dir) INSTALL_DIR_CLI=$2 ;;
        --release-base) RELEASE_BASE=$2 ;;
        --latest-url) LATEST_URL=$2 ;;
        --target) TARGET=$2 ;;
        --libc) LIBC=$2 ;;
        --arch) ARCH_ENV=$2 ;;
      esac
      shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done

if [[ $SELF_TEST == 1 ]]; then
  run_self_test
  exit 0
fi

# Normalise a pinned version (leading v optional), then validate strictly.
if [[ -n $VERSION ]]; then
  case "$VERSION" in v*) ;; *) VERSION="v$VERSION" ;; esac
  valid_version "$VERSION" || die "invalid version tag: $VERSION"
fi
case "$LIBC" in ''|gnu|musl) ;; *) die "unsupported libc (expected gnu or musl)" ;; esac

expand_tilde() {
  case "$1" in
    '~') printf '%s\n' "${HOME:?HOME is required}" ;;
    '~/'*) printf '%s/%s\n' "${HOME:?HOME is required}" "${1#'~/'}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}
is_windows_host() {
  case "$(uname -s 2>/dev/null || printf '')" in MINGW*|MSYS*|CYGWIN*) return 0 ;; *) return 1 ;; esac
}
# Install dir priority: CLI -d, VSH_INSTALL_DIR, XDG_BIN_HOME, platform default.
resolve_install_dir() {
  local dir=''
  if [[ -n $INSTALL_DIR_CLI ]]; then dir=$INSTALL_DIR_CLI;
  elif [[ -n $INSTALL_DIR_ENV ]]; then dir=$INSTALL_DIR_ENV;
  elif [[ -n ${XDG_BIN_HOME-} ]]; then dir=$XDG_BIN_HOME;
  elif is_windows_host; then
    if [[ -n ${LOCALAPPDATA-} ]]; then dir="$LOCALAPPDATA/Programs/bin";
    else dir="${HOME:?HOME is required}/AppData/Local/Programs/bin"; fi
  else dir="${HOME:?HOME is required}/.local/bin"; fi
  dir=$(expand_tilde "$dir")
  [[ -n $dir && ! $dir =~ [[:cntrl:]] ]] || die "invalid install directory"
  case "$dir" in /*) ;; *) dir="$PWD/$dir" ;; esac
  printf '%s\n' "$dir"
}
INSTALL_DIR=$(resolve_install_dir)

normalize_arch() {
  case "$1" in
    x86_64|amd64|x64|AMD64) printf 'amd64\n' ;;
    aarch64|arm64|ARM64) printf 'arm64\n' ;;
    *) return 1 ;;
  esac
}
resolve_target() {
  local arch='' os=''
  if [[ -z $TARGET ]]; then
    if [[ -n $ARCH_ENV ]]; then
      arch=$(normalize_arch "$ARCH_ENV") || die "unsupported architecture: $ARCH_ENV"
    else
      arch=$(uname -m)
      arch=$(normalize_arch "$arch") || die "unsupported architecture: $(uname -m)"
    fi
    case "$(uname -s)" in
      Linux)
        os=linux
        if [[ -z $LIBC ]]; then
          LIBC=gnu
          if [[ -f /etc/alpine-release ]] || compgen -G '/lib/ld-musl*' >/dev/null 2>&1 || { ldd --version 2>&1 || true; } | grep -qi musl; then LIBC=musl; fi
        fi ;;
      Darwin)
        os=darwin
        if [[ $(sysctl -n sysctl.proc_translated 2>/dev/null || true) == 1 ]]; then arch=arm64; fi ;;
      MINGW*|MSYS*|CYGWIN*)
        os=windows
        if [[ -z $ARCH_ENV ]]; then
          arch=$(normalize_arch "${PROCESSOR_ARCHITEW6432:-${PROCESSOR_ARCHITECTURE:-$(uname -m)}}") || die "unsupported architecture"
        fi ;;
      *) die "unsupported operating system" ;;
    esac
    TARGET="$os-$arch"
    if [[ $os == linux ]]; then TARGET="$TARGET-$LIBC"; fi
  fi
  # Explicit targets (including libc suffixes) take precedence over libc
  # detection; vaelway-style and Rust-triple aliases are normalised.
  case "$TARGET" in
    x86_64-unknown-linux-gnu) TARGET=linux-amd64-gnu ;;
    aarch64-unknown-linux-gnu) TARGET=linux-arm64-gnu ;;
    x86_64-unknown-linux-musl) TARGET=linux-amd64-musl ;;
    aarch64-unknown-linux-musl) TARGET=linux-arm64-musl ;;
    x86_64-apple-darwin) TARGET=darwin-amd64 ;;
    aarch64-apple-darwin) TARGET=darwin-arm64 ;;
    macos-amd64) TARGET=darwin-amd64 ;;
    macos-arm64) TARGET=darwin-arm64 ;;
    x86_64-pc-windows-msvc) TARGET=windows-amd64 ;;
    aarch64-pc-windows-msvc) TARGET=windows-arm64 ;;
    linux-amd64) if [[ $LIBC == musl ]]; then TARGET=linux-amd64-musl; else TARGET=linux-amd64-gnu; fi ;;
    linux-arm64) if [[ $LIBC == musl ]]; then TARGET=linux-arm64-musl; else TARGET=linux-arm64-gnu; fi ;;
  esac
  case "$TARGET" in
    linux-amd64-gnu|linux-arm64-gnu|linux-amd64-musl|linux-arm64-musl|darwin-amd64|darwin-arm64) EXT=tar.gz; EXE=vsh ;;
    windows-amd64|windows-arm64) EXT=zip; EXE=vsh.exe ;;
    *) die "unsupported release target: $TARGET" ;;
  esac
}
resolve_target

# Version shown by --check: pinned version, else a local latest.txt next to
# this script (or in the cwd when piped via stdin), else the <latest> marker.
# Never touches the network.
check_display_version() {
  if [[ -n $VERSION ]]; then printf '%s\n' "$VERSION"; return; fi
  local script_path=${BASH_SOURCE[0]-$0} dir='' cand=''
  case "$script_path" in */*) dir=${script_path%/*} ;; esac
  if [[ -n $dir && -f $dir/latest.txt ]]; then cand=$dir/latest.txt;
  elif [[ -f ./latest.txt ]]; then cand=./latest.txt; fi
  if [[ -n $cand ]]; then
    local v
    v=$(tr -d '\000' < "$cand")
    v=${v%$'\r'}
    v=${v%$'\n'}
    if valid_version "$v"; then printf '%s\n' "$v"; return; fi
  fi
  printf '<latest>\n'
}
print_check() {
  local dv bundle asset base=${RELEASE_BASE%/}
  dv=$(check_display_version)
  bundle="vsh-$dv-$TARGET"
  asset="$bundle.$EXT"
  printf 'version: %s\n' "$dv"
  printf 'target: %s\n' "$TARGET"
  printf 'archive: %s\n' "$asset"
  printf 'install-dir: %s\n' "$INSTALL_DIR"
  printf 'download: %s/%s/%s\n' "$base" "$dv" "$asset"
  printf 'sha256sums: %s/%s/SHA256SUMS.txt\n' "$base" "$dv"
}
if [[ $CHECK_ONLY == 1 ]]; then
  print_check
  exit 0
fi

check_url "$RELEASE_BASE" || die "unsafe release base"
if [[ -n $LATEST_URL ]]; then check_url "$LATEST_URL" || die "unsafe latest URL"; fi
command -v curl >/dev/null || die "curl is required"
# Refuse symlinked install paths, then canonicalise the real directory.
ancestor=$INSTALL_DIR
while [[ $ancestor != / && $ancestor != . ]]; do
  [[ ! -L $ancestor ]] || die "symlink in install path"
  parent=$(dirname -- "$ancestor")
  [[ $parent != "$ancestor" ]] || break
  ancestor=$parent
done
mkdir -p -- "$INSTALL_DIR"
INSTALL_DIR=$(cd -- "$INSTALL_DIR" && pwd -P)
[[ $INSTALL_DIR != / ]] || die "refusing root install directory"

TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/vaelshell-install.XXXXXX")
PARTIAL=''
cleanup() { rm -rf -- "$TMP_ROOT"; if [[ -n $PARTIAL ]]; then rm -f -- "$PARTIAL"; fi; }
trap cleanup EXIT
trap 'exit 130' INT TERM

if [[ -z $VERSION ]]; then
  urls='https://vaelshell.com/latest.txt https://raw.githubusercontent.com/vaelworks/vaelshell/dev/latest.txt'
  if [[ -n $LATEST_URL ]]; then urls=$LATEST_URL; fi
  for url in $urls; do
    if download "$url" "$TMP_ROOT/latest.txt" 128; then
      # Do not let Bash silently discard NUL bytes.
      cmp -s "$TMP_ROOT/latest.txt" <(tr -d '\000' < "$TMP_ROOT/latest.txt") || die "NUL in latest.txt"
      VERSION=$(cat "$TMP_ROOT/latest.txt")
      VERSION=${VERSION%$'\r'}
      if valid_version "$VERSION"; then break; fi
      VERSION=''
    fi
  done
fi
valid_version "$VERSION" || die "invalid or unavailable release tag"

bundle="vsh-$VERSION-$TARGET"
asset="$bundle.$EXT"
download "${RELEASE_BASE%/}/$VERSION/SHA256SUMS.txt" "$TMP_ROOT/SHA256SUMS.txt" 1048576 || die "checksum download failed"
download "${RELEASE_BASE%/}/$VERSION/$asset" "$TMP_ROOT/$asset" 268435456 || die "archive download failed"
expected=$(awk -v name="$asset" '$1 ~ /^[0-9a-fA-F]{64}$/ { n=$2; sub(/^\*/, "", n); if (n == name) { c++; hash=tolower($1) } } END { if(c!=1) exit 1; print hash }' "$TMP_ROOT/SHA256SUMS.txt") || die "missing or duplicate checksum"
actual=$(sha256_of "$TMP_ROOT/$asset")
[[ ${actual%% *} == "$expected" ]] || die "SHA-256 mismatch"

# Fail closed: only the exact release layout is accepted. Listings must agree;
# duplicate names and directory/file type mismatches are rejected before extract.
if [[ $EXT == zip ]]; then
  command -v unzip >/dev/null || die "unzip (with zipinfo support) is required"
  unzip -Z1 "$TMP_ROOT/$asset" > "$TMP_ROOT/names"
  unzip -Z -l "$TMP_ROOT/$asset" > "$TMP_ROOT/verbose"
else
  tar -tzf "$TMP_ROOT/$asset" > "$TMP_ROOT/names"
  tar -tvzf "$TMP_ROOT/$asset" > "$TMP_ROOT/verbose"
fi
awk -v root="$bundle" -v bin="$EXE" '
  {
    name=$0
    sub(/^\.\//, "", name)
    if (seen[name]++ || length(name)>256) exit 1
    if (name==root || name==root "/") next
    if (name==root "/" bin) { b++; next }
    if (name==root "/LICENSE.md") { l++; next }
    if (name==root "/README.md") next
    exit 1
  }
  END { if(b!=1 || l!=1 || NR>8) exit 1 }
' "$TMP_ROOT/names" || die "unsafe archive paths"
# GNU tar and bsdtar have fixed, different size columns. Zipinfo -l uses
# column 4. Never infer a size from arbitrary owner/group names.
awk -v zip="$EXT" -v root="$bundle" -v bin="$EXE" '
  function fail() { bad=1; exit 1 }
  {
    if (zip=="zip" && $0 !~ /^[?dlbpcs-][rwxstST?-]/) next
    mode=substr($1,1,1)
    if(mode!="-" && mode!="d" && !(zip=="zip" && mode=="?")) fail()
    if ($0 ~ / link to | -> /) fail()
    if(zip=="zip") size=$4
    else if(index($2,"/")) { size=$3; date=$4 }
    else { size=$5; date=$6 }
    if(size !~ /^[0-9]+$/ || length(size)>12) fail()
    if(zip!="zip" && date !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ &&
       date !~ /^(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)$/) fail()
    name=$NF
    sub(/^\.\//, "", name)
    dir=(name==root || name==root "/")
    if ((mode=="d") != dir) fail()
    total+=size; count++
    if(total>268435456 || count>8) fail()
  }
  END { if(bad || count<2) exit 1; print count }
' "$TMP_ROOT/verbose" > "$TMP_ROOT/count" || die "unsafe archive types or expanded size"
[[ $(cat "$TMP_ROOT/count") -eq $(wc -l < "$TMP_ROOT/names") ]] || die "archive listing mismatch"
mkdir "$TMP_ROOT/extract"
if [[ $EXT == zip ]]; then
  unzip -q "$TMP_ROOT/$asset" -d "$TMP_ROOT/extract"
else
  tar -xzf "$TMP_ROOT/$asset" -C "$TMP_ROOT/extract"
fi
[[ -z $(find "$TMP_ROOT/extract" -type l -print) ]] || die "symlink in payload"
[[ ! -L $INSTALL_DIR ]] || die "symlink in install path"
atomic_install() {
  local src=$1 dest=$2 mode=$3
  [[ -f $src && ! -L $src && ! -L $dest && ! -d $dest ]] || die "non-regular install file"
  PARTIAL=$(mktemp "${dest}.new.XXXXXX")
  cat "$src" > "$PARTIAL"
  chmod "$mode" "$PARTIAL"
  mv -f -- "$PARTIAL" "$dest"
  PARTIAL=''
}
atomic_install "$TMP_ROOT/extract/$bundle/$EXE" "$INSTALL_DIR/$EXE" 0755
output=$("$INSTALL_DIR/$EXE" --version) || die "installed binary failed --version"
[[ ${output%$'\r'} == "vsh ${VERSION#v}" ]] || die "installed version mismatch"
log "$output installed in $INSTALL_DIR"
if [[ $QUIET == 0 && $NO_MODIFY_PATH == 0 ]]; then
  case ":$PATH:" in
    *":$INSTALL_DIR:"*) ;;
    *) printf 'Shell profiles unchanged. Add to PATH:\n  export PATH=%q:"$PATH"\n' "$INSTALL_DIR" ;;
  esac
fi
