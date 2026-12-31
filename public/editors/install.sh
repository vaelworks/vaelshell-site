#!/usr/bin/env bash
# VaelShell (.vsh/.vshm) editor integrations installer (Bash).
#
# Installs the in-tree editor files from this repository checkout into
# per-editor config/extension directories (XDG / OS-native paths).
# It NEVER touches shell profiles (.bashrc, .zshrc, .profile, ...) and
# uninstall only removes the VaelShell files/directories it installed.
#
# Usage:
#   editors/install.sh --list
#   editors/install.sh --dry-run vscode vim nano
#   editors/install.sh vscode vim nano fresh neovim
#   editors/install.sh --all
#   editors/install.sh --uninstall vscode vim nano
#   editors/install.sh --force vscode
#
# Remote (piped) usage — no checkout needed; when the sibling editors/
# sources are absent the script shallow-clones this repo (branch/tag from
# $VSH_REF, default "dev") into a temp dir that is removed on exit:
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | bash -s -- vscode vim
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | bash -s -- --all
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | VSH_REF=dev bash -s -- --dry-run vscode
# (VSH_REF must be on the bash side of the pipe — or exported first — to reach the installer.)
#
# Bash 3.2+ compatible (no associative arrays / mapfile / ${,,}).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# $0 may be a bare name when run via PATH; fall back to the cwd copy.
if [ ! -d "$SCRIPT_DIR/vscode" ] && [ ! -d "$SCRIPT_DIR/vim" ] && [ -d "./editors/vscode" ]; then
  SCRIPT_DIR="$(pwd)/editors"
fi

# --- remote / piped self-bootstrap detection ---------------------------------
# When fetched remotely (curl ... | bash -s -- ...), $0 is "bash"/"sh" and
# ${BASH_SOURCE[0]:-} is empty, and there is no sibling editors/ tree to
# install from. ensure_sources() (called below, after --list/--help have
# returned and for non-uninstall runs only) shallow-clones this repository
# into a mktemp -d directory and points SCRIPT_DIR at its editors/ tree;
# the EXIT trap removes the clone again. A standalone copy downloaded to
# e.g. /tmp/install.sh is detected the same way via its missing sources.
IS_PIPED=0
case "$0" in
  bash|sh|-bash|-sh) IS_PIPED=1 ;;
esac
set +u
_bs_src="${BASH_SOURCE[0]:-}"
set -u
case "$_bs_src" in
  ""|bash|sh|-bash|-sh) IS_PIPED=1 ;;
esac
unset _bs_src

TMP_CLONE=""
cleanup_remote_clone() {
  if [ -n "$TMP_CLONE" ] && [ -d "$TMP_CLONE" ]; then
    rm -rf "$TMP_CLONE" || true
  fi
}
trap cleanup_remote_clone EXIT

ensure_sources() {
  # Fast local path: a real checkout (this script beside vim/, nano/, ...)
  # run as a file needs no clone.
  if [ "$IS_PIPED" -eq 0 ] && [ -f "$SCRIPT_DIR/vim/syntax/vaelshell.vim" ]; then
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    die "git is required to fetch VaelShell editor sources remotely, but was not found on PATH" 1
  fi
  local _ref="${VSH_REF:-dev}"
  TMP_CLONE="$(mktemp -d)"
  printf 'vaelshell editors installer: fetching sources (git clone --depth 1 --branch %s https://github.com/vaelworks/vaelshell.git)\n' "$_ref" >&2
  if ! git clone --depth 1 --branch "$_ref" --recurse-submodules --shallow-submodules https://github.com/vaelworks/vaelshell.git "$TMP_CLONE/repo"; then
    die "failed to fetch VaelShell sources (git clone of branch/tag '$_ref' failed) — check network access, that git is installed, and that VSH_REF names a valid branch or tag" 1
  fi
  SCRIPT_DIR="$TMP_CLONE/repo/editors"
  if [ ! -f "$SCRIPT_DIR/vim/syntax/vaelshell.vim" ]; then
    die "remote clone did not contain editors/vim/syntax/vaelshell.vim — cannot install from it" 1
  fi
}

ALL_EDITORS="vscode cursor windsurf vscodium visual-studio neovim vim nano fresh ttt helix sublime bat emacs zed jetbrains"

DRY_RUN=0
UNINSTALL=0
FORCE=0
WANT_ALL=0
WANT_LIST=0
WANT_HELP=0
TARGETS=""

usage() {
  cat <<'EOF'
Usage: editors/install.sh [options] <editor>...

Install VaelShell editor integrations from this checkout.

Editors:
  vscode          VS Code extension (~/.vscode/extensions/vaelshell)
  cursor          Cursor extension (~/.cursor/extensions/vaelshell)
  windsurf        Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)
  vscodium        VSCodium extension (~/.vscode-oss/extensions/vaelshell)
  visual-studio   Visual Studio TextMate bundle (Windows; ~/.vs/Extensions/vaelshell elsewhere)
  neovim          Neovim ftdetect/syntax/ftplugin ($XDG_CONFIG_HOME/nvim)
  vim             Classic Vim files (~/.vim, ~/vimfiles on Windows)
  nano            GNU Nano syntax (~/.nano/vaelshell.nanorc; prints include reminder)
  fresh           Fresh language package ($XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)
  ttt             TTT TextMate grammar ($XDG_CONFIG_HOME/ttt/grammars/...)
  helix           Helix highlight queries ($XDG_CONFIG_HOME/helix/runtime/queries/vaelshell/...)
  sublime         Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)
  bat             bat/delta syntax ($XDG_CONFIG_HOME/bat/syntaxes/vaelshell.sublime-syntax)
  emacs           Emacs treesit mode ($XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)
  zed             Zed extension work dir ($XDG_CONFIG_HOME/zed/extensions/work/vaelshell)
  jetbrains       JetBrains TextMate bundle ($XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)

Options:
  --list          List all supported editor targets
  --help, -h      Show this help
  --all           Install all applicable editors (visual-studio is Windows-only)
  --dry-run, -n   Log planned operations without modifying disk
  --uninstall     Remove only the installed VaelShell files
  --force         Overwrite existing installed VaelShell files

This installer never edits shell profiles (.bashrc, .zshrc, .profile, ...).

Remote (piped) install — no checkout needed (requires git; VSH_REF pins the
branch/tag to clone, default "dev"; --list/--help/--uninstall never clone):
  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | bash -s -- vscode vim
  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | bash -s -- --all
  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh | VSH_REF=dev bash -s -- --dry-run vscode
(VSH_REF must be on the bash side of the pipe — or exported first — to reach the installer.)
EOF
}

print_list() {
  printf '%s\n' "Supported editor targets:"
  printf '%s\n' "  vscode         VS Code extension (~/.vscode/extensions/vaelshell)"
  printf '%s\n' "  cursor         Cursor extension (~/.cursor/extensions/vaelshell)"
  printf '%s\n' "  windsurf       Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)"
  printf '%s\n' "  vscodium       VSCodium extension (~/.vscode-oss/extensions/vaelshell)"
  printf '%s\n' "  visual-studio  Visual Studio TextMate bundle (Windows only for --all)"
  printf '%s\n' "  neovim         Neovim ftdetect/syntax/ftplugin (\$XDG_CONFIG_HOME/nvim)"
  printf '%s\n' "  vim            Classic Vim files (~/.vim, ~/vimfiles on Windows)"
  printf '%s\n' "  nano           GNU Nano syntax (~/.nano/vaelshell.nanorc)"
  printf '%s\n' "  fresh          Fresh language package (\$XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)"
  printf '%s\n' "  ttt            TTT TextMate grammar (\$XDG_CONFIG_HOME/ttt/grammars/...)"
  printf '%s\n' "  helix          Helix highlight queries + languages.toml merge hint"
  printf '%s\n' "  sublime        Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)"
  printf '%s\n' "  bat            bat/delta syntax (\$XDG_CONFIG_HOME/bat/syntaxes/...)"
  printf '%s\n' "  emacs          Emacs treesit mode (\$XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)"
  printf '%s\n' "  zed            Zed extension work dir (\$XDG_CONFIG_HOME/zed/extensions/work/vaelshell)"
  printf '%s\n' "  jetbrains      JetBrains TextMate bundle (\$XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)"
}

die() {
  printf 'error: %s\n' "$1" >&2
  exit "${2:-1}"
}

is_windows() {
  case "${OS:-}" in
    Windows_NT) return 0 ;;
  esac
  case "${OSTYPE:-}" in
    msys*|cygwin*) return 0 ;;
  esac
  return 1
}

is_darwin() {
  case "${OSTYPE:-}" in
    darwin*) return 0 ;;
  esac
  return 1
}

# Print a path with backslashes converted to forward slashes (Git Bash/Windows).
fwd() {
  printf '%s' "$1" | tr '\\' '/'
}

home_dir() {
  if [ -n "${HOME:-}" ]; then
    printf '%s' "$HOME"
  elif [ -n "${USERPROFILE:-}" ]; then
    if is_windows; then fwd "$USERPROFILE"; else printf '%s' "$USERPROFILE"; fi
  else
    printf '%s' ""
  fi
}

env_dir() {
  # $1 = env var name; prints its value (fwd-converted on Windows) or "".
  local _v=""
  eval "_v=\"\${$1:-}\""
  if [ -n "$_v" ]; then
    if is_windows; then fwd "$_v"; else printf '%s' "$_v"; fi
  else
    printf '%s' ""
  fi
}

config_home() {
  # $XDG_CONFIG_HOME wins on every platform when set.
  local _x="" _la="" _ad=""
  _x="$(env_dir XDG_CONFIG_HOME)"
  if [ -n "$_x" ]; then printf '%s' "$_x"; return; fi
  if is_windows; then
    _la="$(env_dir LOCALAPPDATA)"
    if [ -n "$_la" ]; then printf '%s' "$_la"; return; fi
    _ad="$(env_dir APPDATA)"
    if [ -n "$_ad" ]; then printf '%s' "$_ad"; return; fi
  fi
  printf '%s/.config' "$HOME_DIR"
}

data_home() {
  local _x="" _la=""
  _x="$(env_dir XDG_DATA_HOME)"
  if [ -n "$_x" ]; then printf '%s' "$_x"; return; fi
  if is_windows; then
    _la="$(env_dir LOCALAPPDATA)"
    if [ -n "$_la" ]; then printf '%s' "$_la"; return; fi
  fi
  printf '%s/.local/share' "$HOME_DIR"
}

sublime_user_dir() {
  local _ad=""
  if is_windows; then
    _ad="$(env_dir APPDATA)"
    if [ -n "$_ad" ]; then printf '%s/Sublime Text/Packages/User' "$_ad"; return; fi
  fi
  if is_darwin; then
    printf '%s/Library/Application Support/Sublime Text/Packages/User' "$HOME_DIR"
    return
  fi
  printf '%s/sublime-text/Packages/User' "$(config_home)"
}

is_supported() {
  case " $ALL_EDITORS " in
    *" $1 "*) return 0 ;;
  esac
  return 1
}

add_target() {
  case " $TARGETS " in
    *" $1 "*) return 0 ;;
  esac
  if [ -z "$TARGETS" ]; then TARGETS="$1"; else TARGETS="$TARGETS $1"; fi
}

all_targets() {
  local _t=""
  for _t in $ALL_EDITORS; do
    if [ "$_t" = "visual-studio" ] && ! is_windows; then
      continue
    fi
    printf '%s\n' "$_t"
  done
}

require_dir() {
  # $1 = relative source dir label (for messages), $2 = absolute path
  local _dir="$2"
  if [ ! -d "$_dir" ]; then
    die "required source directory '$_dir' is missing or empty — run 'git submodule update --init --recursive' (or clone with --recursive) and retry" 1
  fi
  # Empty-dir check: any entry at all (including dotfiles)?
  local _found=0 _e=""
  set -- "$_dir"/* "$_dir"/.[!.]* "$_dir"/..?*
  for _e do
    if [ -e "$_e" ] || [ -L "$_e" ]; then _found=1; break; fi
  done
  if [ "$_found" -eq 0 ]; then
    die "required source directory '$_dir' is missing or empty — run 'git submodule update --init --recursive' (or clone with --recursive) and retry" 1
  fi
}

require_file() {
  if [ ! -f "$1" ]; then
    die "required source file '$1' is missing — if this checkout is missing submodules, run 'git submodule update --init --recursive' and retry" 1
  fi
}

validate_editor() {
  case "$1" in
    vscode|cursor|windsurf|vscodium|visual-studio|jetbrains)
      require_dir vscode "$SCRIPT_DIR/vscode"
      require_file "$SCRIPT_DIR/vscode/syntaxes/vaelshell.tmLanguage.json"
      ;;
    neovim)
      require_dir neovim "$SCRIPT_DIR/neovim"
      require_file "$SCRIPT_DIR/neovim/ftdetect/vaelshell.lua"
      require_file "$SCRIPT_DIR/neovim/syntax/vaelshell.vim"
      require_file "$SCRIPT_DIR/neovim/ftplugin/vaelshell.lua"
      ;;
    vim)
      require_dir vim "$SCRIPT_DIR/vim"
      require_file "$SCRIPT_DIR/vim/ftdetect/vaelshell.vim"
      require_file "$SCRIPT_DIR/vim/syntax/vaelshell.vim"
      require_file "$SCRIPT_DIR/vim/ftplugin/vaelshell.vim"
      ;;
    nano)    require_file "$SCRIPT_DIR/nano/vaelshell.nanorc" ;;
    fresh)   require_dir fresh "$SCRIPT_DIR/fresh" ;;
    ttt)     require_file "$SCRIPT_DIR/ttt/vaelshell.tmLanguage.json" ;;
    helix)
      require_dir tree-sitter "$SCRIPT_DIR/tree-sitter"
      require_file "$SCRIPT_DIR/tree-sitter/queries/highlights.scm"
      require_file "$SCRIPT_DIR/helix/languages.toml"
      ;;
    sublime|bat) require_file "$SCRIPT_DIR/sublime/vaelshell.sublime-syntax" ;;
    emacs)   require_file "$SCRIPT_DIR/emacs/vaelshell-ts-mode.el" ;;
    zed)     require_dir zed "$SCRIPT_DIR/zed" ;;
    *) die "unknown editor: $1" 2 ;;
  esac
}

log() {
  printf '%s\n' "$*"
}

copy_tree() {
  # $1 = src dir, $2 = dst dir; recursively copies, skipping any .git entry.
  local _src="$1"
  local _dst="$2"
  local _item _base
  mkdir -p "$_dst"
  for _item in "$_src"/* "$_src"/.[!.]* "$_src"/..?*; do
    [ -e "$_item" ] || [ -L "$_item" ] || continue
    _base="$(basename "$_item")"
    if [ "$_base" = ".git" ]; then continue; fi
    if [ -d "$_item" ]; then
      copy_tree "$_item" "$_dst/$_base"
    else
      cp "$_item" "$_dst/$_base"
    fi
  done
}

install_file() {
  # $1 = src file, $2 = dst file
  local _src="$1"
  local _dst="$2"
  if [ "$DRY_RUN" -eq 1 ]; then
    if [ -e "$_dst" ] && [ "$FORCE" -eq 0 ]; then
      log "[dry-run] skip $_dst (exists; use --force to overwrite)"
    else
      log "[dry-run] install-file $_src -> $_dst"
    fi
    return 0
  fi
  if { [ -e "$_dst" ] || [ -L "$_dst" ]; } && [ "$FORCE" -eq 0 ]; then
    log "skip $_dst (exists; use --force to overwrite)"
    return 0
  fi
  mkdir -p "$(dirname "$_dst")"
  cp "$_src" "$_dst"
  log "installed $_dst"
}

install_dir() {
  # $1 = src dir, $2 = dst dir
  local _src="$1"
  local _dst="$2"
  if [ "$DRY_RUN" -eq 1 ]; then
    if [ -e "$_dst" ] && [ "$FORCE" -eq 0 ]; then
      log "[dry-run] skip $_dst (exists; use --force to overwrite)"
    else
      log "[dry-run] install-dir $_src -> $_dst"
    fi
    return 0
  fi
  if [ -e "$_dst" ] && [ "$FORCE" -eq 0 ]; then
    log "skip $_dst (exists; use --force to overwrite)"
    return 0
  fi
  if [ -e "$_dst" ] && [ "$FORCE" -eq 1 ]; then
    rm -rf "$_dst"
  fi
  copy_tree "$_src" "$_dst"
  log "installed $_dst"
}

remove_path() {
  # $1 = path (file or dir tree belonging to VaelShell)
  local _p="$1"
  if [ "$DRY_RUN" -eq 1 ]; then
    log "[dry-run] remove $_p"
    return 0
  fi
  if [ -e "$_p" ] || [ -L "$_p" ]; then
    rm -rf "$_p"
    log "removed $_p"
  else
    log "not installed (nothing to remove): $_p"
  fi
}

remove_file() {
  local _p="$1"
  if [ "$DRY_RUN" -eq 1 ]; then
    log "[dry-run] remove $_p"
    return 0
  fi
  if [ -e "$_p" ] || [ -L "$_p" ]; then
    rm -f "$_p"
    log "removed $_p"
  else
    log "not installed (nothing to remove): $_p"
  fi
}

print_hint() {
  case "$1" in
    nano)
      log "nano: add this line to ~/.nanorc yourself (the installer does not edit it):"
      log "  include \"$_nano_dst\""
      ;;
    helix)
      log "helix: merge the language config (not done automatically):"
      log "  cat \"$SCRIPT_DIR/helix/languages.toml\" >> \"$(config_home)/helix/languages.toml\""
      log "  hx --grammar fetch && hx --grammar build"
      ;;
    bat)
      log "bat: rebuild the syntax cache:"
      log "  bat cache --build"
      ;;
    jetbrains)
      log "jetbrains: in Settings/Preferences -> Editor -> TextMate Bundles, click + and add this exact path:"
      log "  $_jetbrains_dst"
      ;;
    zed)
      log "zed: if the copied work directory is not picked up, use the command palette 'zed: install dev extension' (Extensions panel -> Install Dev Extension) and select:"
      log "  $SCRIPT_DIR/zed"
      ;;
    emacs)
      log "emacs: add to your init file:"
      log "  (add-to-list 'load-path \"$(dirname "$_emacs_dst")\")"
      log "  (require 'vaelshell-ts-mode)"
      ;;
    vscode|cursor|windsurf|vscodium)
      log "$1: restart the editor (or reload the window) to pick up the extension."
      ;;
    visual-studio)
      log "visual-studio: restart Visual Studio to pick up the TextMate bundle."
      ;;
    sublime)
      log "sublime: restart Sublime Text (or reopen the file) to pick up the syntax."
      ;;
    fresh)
      log "fresh: restart Fresh to pick up the vaelshell-fresh language package."
      ;;
    neovim|vim)
      log "$1: restart $1 (or reopen the file) to pick up filetype/syntax detection."
      ;;
    ttt)
      log "ttt: restart TTT and reopen a .vsh/.vshm file to verify highlighting."
      ;;
  esac
}

install_editor() {
  local _editor="$1"
  local _dst=""
  case "$_editor" in
    vscode)
      install_dir "$SCRIPT_DIR/vscode" "$HOME_DIR/.vscode/extensions/vaelshell" ;;
    cursor)
      install_dir "$SCRIPT_DIR/vscode" "$HOME_DIR/.cursor/extensions/vaelshell" ;;
    windsurf)
      install_dir "$SCRIPT_DIR/vscode" "$HOME_DIR/.codeium/windsurf/extensions/vaelshell" ;;
    vscodium)
      install_dir "$SCRIPT_DIR/vscode" "$HOME_DIR/.vscode-oss/extensions/vaelshell" ;;
    visual-studio)
      install_dir "$SCRIPT_DIR/vscode" "$HOME_DIR/.vs/Extensions/vaelshell" ;;
    neovim)
      _dst="$(config_home)/nvim"
      install_file "$SCRIPT_DIR/neovim/ftdetect/vaelshell.lua" "$_dst/ftdetect/vaelshell.lua"
      install_file "$SCRIPT_DIR/neovim/syntax/vaelshell.vim" "$_dst/syntax/vaelshell.vim"
      install_file "$SCRIPT_DIR/neovim/ftplugin/vaelshell.lua" "$_dst/ftplugin/vaelshell.lua"
      ;;
    vim)
      if is_windows; then _dst="$HOME_DIR/vimfiles"; else _dst="$HOME_DIR/.vim"; fi
      install_file "$SCRIPT_DIR/vim/ftdetect/vaelshell.vim" "$_dst/ftdetect/vaelshell.vim"
      install_file "$SCRIPT_DIR/vim/syntax/vaelshell.vim" "$_dst/syntax/vaelshell.vim"
      install_file "$SCRIPT_DIR/vim/ftplugin/vaelshell.vim" "$_dst/ftplugin/vaelshell.vim"
      ;;
    nano)
      _nano_dst="$HOME_DIR/.nano/vaelshell.nanorc"
      install_file "$SCRIPT_DIR/nano/vaelshell.nanorc" "$_nano_dst"
      ;;
    fresh)
      install_dir "$SCRIPT_DIR/fresh" "$(config_home)/fresh/packages/vaelshell-fresh" ;;
    ttt)
      install_file "$SCRIPT_DIR/ttt/vaelshell.tmLanguage.json" "$(config_home)/ttt/grammars/vaelshell.tmLanguage.json" ;;
    helix)
      install_file "$SCRIPT_DIR/tree-sitter/queries/highlights.scm" "$(config_home)/helix/runtime/queries/vaelshell/highlights.scm" ;;
    sublime)
      install_file "$SCRIPT_DIR/sublime/vaelshell.sublime-syntax" "$(sublime_user_dir)/vaelshell.sublime-syntax" ;;
    bat)
      install_file "$SCRIPT_DIR/sublime/vaelshell.sublime-syntax" "$(config_home)/bat/syntaxes/vaelshell.sublime-syntax" ;;
    emacs)
      _emacs_dst="$(config_home)/emacs/lisp/vaelshell-ts-mode.el"
      install_file "$SCRIPT_DIR/emacs/vaelshell-ts-mode.el" "$_emacs_dst"
      ;;
    zed)
      install_dir "$SCRIPT_DIR/zed" "$(config_home)/zed/extensions/work/vaelshell" ;;
    jetbrains)
      _jetbrains_dst="$(data_home)/vaelshell/jetbrains-textmate-bundle"
      install_dir "$SCRIPT_DIR/vscode" "$_jetbrains_dst"
      ;;
    *) die "unknown editor: $_editor" 2 ;;
  esac
  print_hint "$_editor"
}

uninstall_editor() {
  local _editor="$1"
  local _dst=""
  case "$_editor" in
    vscode)          remove_path "$HOME_DIR/.vscode/extensions/vaelshell" ;;
    cursor)          remove_path "$HOME_DIR/.cursor/extensions/vaelshell" ;;
    windsurf)        remove_path "$HOME_DIR/.codeium/windsurf/extensions/vaelshell" ;;
    vscodium)        remove_path "$HOME_DIR/.vscode-oss/extensions/vaelshell" ;;
    visual-studio)   remove_path "$HOME_DIR/.vs/Extensions/vaelshell" ;;
    neovim)
      _dst="$(config_home)/nvim"
      remove_file "$_dst/ftdetect/vaelshell.lua"
      remove_file "$_dst/syntax/vaelshell.vim"
      remove_file "$_dst/ftplugin/vaelshell.lua"
      ;;
    vim)
      if is_windows; then _dst="$HOME_DIR/vimfiles"; else _dst="$HOME_DIR/.vim"; fi
      remove_file "$_dst/ftdetect/vaelshell.vim"
      remove_file "$_dst/syntax/vaelshell.vim"
      remove_file "$_dst/ftplugin/vaelshell.vim"
      ;;
    nano)            remove_file "$HOME_DIR/.nano/vaelshell.nanorc" ;;
    fresh)           remove_path "$(config_home)/fresh/packages/vaelshell-fresh" ;;
    ttt)             remove_file "$(config_home)/ttt/grammars/vaelshell.tmLanguage.json" ;;
    helix)           remove_file "$(config_home)/helix/runtime/queries/vaelshell/highlights.scm" ;;
    sublime)         remove_file "$(sublime_user_dir)/vaelshell.sublime-syntax" ;;
    bat)             remove_file "$(config_home)/bat/syntaxes/vaelshell.sublime-syntax" ;;
    emacs)           remove_file "$(config_home)/emacs/lisp/vaelshell-ts-mode.el" ;;
    zed)             remove_path "$(config_home)/zed/extensions/work/vaelshell" ;;
    jetbrains)       remove_path "$(data_home)/vaelshell/jetbrains-textmate-bundle" ;;
    *) die "unknown editor: $_editor" 2 ;;
  esac
}

# --- argument parsing -------------------------------------------------------
while [ "$#" -gt 0 ]; do
  case "$1" in
    --list) WANT_LIST=1 ;;
    --help|-h) WANT_HELP=1 ;;
    --all) WANT_ALL=1 ;;
    --dry-run|-n) DRY_RUN=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --force) FORCE=1 ;;
    --*)
      printf 'error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
    -*)
      printf 'error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
    *)
      if ! is_supported "$1"; then
        printf 'error: unknown editor: %s\n' "$1" >&2
        printf 'supported editors: %s\n' "$ALL_EDITORS" >&2
        exit 2
      fi
      add_target "$1"
      ;;
  esac
  shift
done

if [ "$WANT_HELP" -eq 1 ]; then
  usage
  exit 0
fi

if [ "$WANT_LIST" -eq 1 ]; then
  print_list
  exit 0
fi

if [ "$WANT_ALL" -eq 1 ]; then
  for _t in $(all_targets); do
    add_target "$_t"
  done
fi

if [ -z "$TARGETS" ]; then
  printf 'error: no editor specified (use --list, --all, or name one or more editors)\n' >&2
  usage >&2
  exit 2
fi

HOME_DIR="$(home_dir)"
if [ -z "$HOME_DIR" ]; then
  die "cannot determine home directory (HOME/USERPROFILE unset)" 1
fi

# Validate every source up front so a missing submodule fails cleanly
# before anything is installed. Uninstall needs no sources (and never
# clones); --list/--help have already returned above without cloning.
if [ "$UNINSTALL" -eq 0 ]; then
  ensure_sources
  for _editor in $TARGETS; do
    validate_editor "$_editor"
  done
fi

for _editor in $TARGETS; do
  if [ "$UNINSTALL" -eq 1 ]; then
    uninstall_editor "$_editor"
  else
    install_editor "$_editor"
  fi
done

exit 0
