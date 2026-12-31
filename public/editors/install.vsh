#!/usr/bin/env vsh
# VaelShell (.vsh/.vshm) editor integrations installer (VaelShell).
#
# Installs the in-tree editor files from this repository checkout into
# per-editor config/extension directories (XDG / OS-native paths).
# It NEVER touches shell profiles (.bashrc, .zshrc, .profile, ...) and
# uninstall only removes the VaelShell files/directories it installed.
#
# Usage:
#   ./vsh --clean editors/install.vsh --list
#   ./vsh --clean editors/install.vsh --dry-run vscode vim nano
#   ./vsh --clean editors/install.vsh vscode vim nano fresh neovim
#   ./vsh --clean editors/install.vsh --all
#   ./vsh --clean editors/install.vsh --uninstall vscode vim nano
#   ./vsh --clean editors/install.vsh --force vscode
#
# Remote (standalone) usage — no checkout needed; when no sibling editors/
# sources sit beside $SCRIPT_DIR (e.g. downloaded to /tmp), the script
# shallow-clones this repo (branch/tag from $env.VSH_REF, default "dev")
# into a mktemp --dir directory removed by the top-level defer below:
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh -o /tmp/vsh-install.vsh
#   vsh --clean /tmp/vsh-install.vsh vscode neovim
# Piped via stdin (`vsh -` / `vsh -s`): $SCRIPT_DIR is the cwd rather than
# the script's directory, so a local editors/ tree under the cwd is used
# when present and otherwise the same shallow clone bootstraps sources:
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh | vsh - vscode neovim vim
#   curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh | vsh -s -- --dry-run vscode
#
# Works from any cwd: sources are located via $SCRIPT_DIR.
# Note: the vsh CLI consumes its own --dry-run (sandbox) and -h/--help
# flags before the script runs, so use `-- --dry-run` / `-- --help`
# after the script path for this script's own dry-run/help output.
# (A plain --dry-run still prevents all writes via the vsh sandbox.)
import std/fs
import std/paths

var flag_dry_run = false
var flag_uninstall = false
var flag_force = false
var flag_all = false
var flag_list = false
var flag_help = false
var targets: list[string] = []
var home_dir_v = ""
var config_dir_v = ""
var data_dir_v = ""
var nano_dst = ""
var emacs_dst = ""
var jetbrains_dst = ""
# Source tree to install from: normally $SCRIPT_DIR (this script's own
# editors/ directory); the remote self-bootstrap below repoints it at a
# temp clone's editors/ when no sibling sources are present.
var editors_base = ""
var tmp_clone_v = ""

editors_base = $SCRIPT_DIR
# Cleanup for the remote clone (tmp_clone_v stays "" on the local fast
# path). Registered at the top level so it runs at script exit — including
# exit()/die() paths — after all installs are done.
defer { if (!is-empty($tmp_clone_v)) { rm-all($tmp_clone_v) } }

let all_editors = ["vscode", "cursor", "windsurf", "vscodium", "visual-studio", "neovim", "vim", "nano", "fresh", "ttt", "helix", "sublime", "bat", "emacs", "zed", "jetbrains"]

fn jp(a: string, b: string) string { join-path($a, $b) }

fn is-windows() bool { $host.OS == "windows" }

fn is-darwin() bool { $host.OS == "darwin" }

fn is-one-of(item: string, opts: list[string]) bool {
  for o in $opts {
    if ($o == $item) { return true }
  }
  return false
}

fn starts-dash(s: string) bool {
  if (len($s) == 0) { return false }
  let first = $s[0]
  $first == "-"
}

fn home-dir() string {
  let h = $env.HOME
  if (!is-empty($h)) { return $h }
  let up = $env.USERPROFILE
  if (!is-empty($up)) { return $up }
  return ""
}

fn localappdata-dir() string {
  let v = $env.LOCALAPPDATA
  if (!is-empty($v)) { return $v }
  return ""
}

fn appdata-dir() string {
  let v = $env.APPDATA
  if (!is-empty($v)) { return $v }
  return ""
}

fn xdg-config-dir(home: string) string {
  let x = $env.XDG_CONFIG_HOME
  if (!is-empty($x)) { return $x }
  if (is-windows()) {
    let la = localappdata-dir()
    if (!is-empty($la)) { return $la }
    let ad = appdata-dir()
    if (!is-empty($ad)) { return $ad }
  }
  return join-path($home, ".config")
}

fn xdg-data-dir(home: string) string {
  let x = $env.XDG_DATA_HOME
  if (!is-empty($x)) { return $x }
  if (is-windows()) {
    let la = localappdata-dir()
    if (!is-empty($la)) { return $la }
  }
  return join-path(join-path($home, ".local"), "share")
}

fn sublime-user-dir(home: string, cfg: string) string {
  if (is-windows()) {
    let ad = appdata-dir()
    if (!is-empty($ad)) { return jp(jp(jp($ad, "Sublime Text"), "Packages"), "User") }
  }
  if (is-darwin()) {
    return jp(jp(jp(jp($home, "Library"), "Application Support"), "Sublime Text"), "Packages/User")
  }
  return jp(jp(jp($cfg, "sublime-text"), "Packages"), "User")
}

fn path-exists(p: string) bool {
  let st = stat-file($p)
  $st != null
}

fn dir-nonempty(p: string) bool {
  if (!path-exists($p)) { return false }
  let st = stat-file($p)
  if (!$st.is_dir) { return false }
  let entries = list-dir($p)
  len($entries) > 0
}

fn die(msg: string, code: long) {
  eprintln "error: $msg"
  exit $code
}

fn print-usage() {
  println "Usage: vsh editors/install.vsh [options] <editor>..."
  println ""
  println "Install VaelShell editor integrations from this checkout."
  println ""
  println "Editors:"
  println "  vscode          VS Code extension (~/.vscode/extensions/vaelshell)"
  println "  cursor          Cursor extension (~/.cursor/extensions/vaelshell)"
  println "  windsurf        Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)"
  println "  vscodium        VSCodium extension (~/.vscode-oss/extensions/vaelshell)"
  println "  visual-studio   Visual Studio TextMate bundle (Windows; ~/.vs/Extensions/vaelshell elsewhere)"
  println "  neovim          Neovim ftdetect/syntax/ftplugin (\$XDG_CONFIG_HOME/nvim)"
  println "  vim             Classic Vim files (~/.vim, ~/vimfiles on Windows)"
  println "  nano            GNU Nano syntax (~/.nano/vaelshell.nanorc; prints include reminder)"
  println "  fresh           Fresh language package (\$XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)"
  println "  ttt             TTT TextMate grammar (\$XDG_CONFIG_HOME/ttt/grammars/...)"
  println "  helix           Helix highlight queries (\$XDG_CONFIG_HOME/helix/runtime/queries/vaelshell/...)"
  println "  sublime         Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)"
  println "  bat             bat/delta syntax (\$XDG_CONFIG_HOME/bat/syntaxes/vaelshell.sublime-syntax)"
  println "  emacs           Emacs treesit mode (\$XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)"
  println "  zed             Zed extension work dir (\$XDG_CONFIG_HOME/zed/extensions/work/vaelshell)"
  println "  jetbrains       JetBrains TextMate bundle (\$XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)"
  println ""
  println "Options:"
  println "  --list          List all supported editor targets"
  println "  --help, -h      Show this help"
  println "  --all           Install all applicable editors (visual-studio is Windows-only)"
  println "  --dry-run, -n   Log planned operations without modifying disk"
  println "  --uninstall     Remove only the installed VaelShell files"
  println "  --force         Overwrite existing installed VaelShell files"
  println ""
  println "This installer never edits shell profiles (.bashrc, .zshrc, .profile, ...)."
  println ""
  println "Remote (standalone) install — no checkout needed (requires git; \$env.VSH_REF pins"
  println "the branch/tag to clone, default \"dev\"; --list/--help/--uninstall never clone):"
  println "  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh -o /tmp/vsh-install.vsh"
  println "  vsh --clean /tmp/vsh-install.vsh vscode neovim"
  println "  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh | vsh - vscode neovim vim"
  println "  curl -fsSL https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.vsh | vsh -s -- --dry-run vscode"
  println "Note: vsh consumes its own --dry-run/-h/--help before the script runs;"
  println "use '-- --dry-run' or '-- --help' after the script path for this output."
}

fn print-list() {
  println "Supported editor targets:"
  println "  vscode         VS Code extension (~/.vscode/extensions/vaelshell)"
  println "  cursor         Cursor extension (~/.cursor/extensions/vaelshell)"
  println "  windsurf       Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)"
  println "  vscodium       VSCodium extension (~/.vscode-oss/extensions/vaelshell)"
  println "  visual-studio  Visual Studio TextMate bundle (Windows only for --all)"
  println "  neovim         Neovim ftdetect/syntax/ftplugin (\$XDG_CONFIG_HOME/nvim)"
  println "  vim            Classic Vim files (~/.vim, ~/vimfiles on Windows)"
  println "  nano           GNU Nano syntax (~/.nano/vaelshell.nanorc)"
  println "  fresh          Fresh language package (\$XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)"
  println "  ttt            TTT TextMate grammar (\$XDG_CONFIG_HOME/ttt/grammars/...)"
  println "  helix          Helix highlight queries + languages.toml merge hint"
  println "  sublime        Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)"
  println "  bat            bat/delta syntax (\$XDG_CONFIG_HOME/bat/syntaxes/...)"
  println "  emacs          Emacs treesit mode (\$XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)"
  println "  zed            Zed extension work dir (\$XDG_CONFIG_HOME/zed/extensions/work/vaelshell)"
  println "  jetbrains      JetBrains TextMate bundle (\$XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)"
}

fn local-sources-present() bool {
  let st = stat-file(jp(jp(jp($editors_base, "vim"), "syntax"), "vaelshell.vim"))
  $st != null && $st.is_file
}

fn require-dir(p: string) {
  if (!dir-nonempty($p)) {
    die("required source directory '$p' is missing or empty — run 'git submodule update --init --recursive' (or clone with --recursive) and retry", 1)
  }
}

fn require-file(p: string) {
  let st = stat-file($p)
  if ($st == null) {
    die("required source file '$p' is missing — if this checkout is missing submodules, run 'git submodule update --init --recursive' and retry", 1)
  } else if (!$st.is_file) {
    die("required source file '$p' is missing — if this checkout is missing submodules, run 'git submodule update --init --recursive' and retry", 1)
  }
}

fn validate-editor(editor: string) {
  let base = $editors_base
  if (is-one-of($editor, ["vscode", "cursor", "windsurf", "vscodium", "visual-studio", "jetbrains"])) {
    require-dir(join-path($base, "vscode"))
    require-file(jp(jp(join-path($base, "vscode"), "syntaxes"), "vaelshell.tmLanguage.json"))
  } else if ($editor == "neovim") {
    require-dir(jp($base, "neovim"))
    require-file(jp(jp(jp($base, "neovim"), "ftdetect"), "vaelshell.lua"))
    require-file(jp(jp(jp($base, "neovim"), "syntax"), "vaelshell.vim"))
    require-file(jp(jp(jp($base, "neovim"), "ftplugin"), "vaelshell.lua"))
  } else if ($editor == "vim") {
    require-dir(jp($base, "vim"))
    require-file(jp(jp(jp($base, "vim"), "ftdetect"), "vaelshell.vim"))
    require-file(jp(jp(jp($base, "vim"), "syntax"), "vaelshell.vim"))
    require-file(jp(jp(jp($base, "vim"), "ftplugin"), "vaelshell.vim"))
  } else if ($editor == "nano") {
    require-file(jp(jp($base, "nano"), "vaelshell.nanorc"))
  } else if ($editor == "fresh") {
    require-dir(jp($base, "fresh"))
  } else if ($editor == "ttt") {
    require-file(jp(jp($base, "ttt"), "vaelshell.tmLanguage.json"))
  } else if ($editor == "helix") {
    require-dir(jp($base, "tree-sitter"))
    require-file(jp(jp(jp($base, "tree-sitter"), "queries"), "highlights.scm"))
    require-file(jp(jp($base, "helix"), "languages.toml"))
  } else if ($editor == "sublime") {
    require-file(jp(jp($base, "sublime"), "vaelshell.sublime-syntax"))
  } else if ($editor == "bat") {
    require-file(jp(jp($base, "sublime"), "vaelshell.sublime-syntax"))
  } else if ($editor == "emacs") {
    require-file(jp(jp($base, "emacs"), "vaelshell-ts-mode.el"))
  } else if ($editor == "zed") {
    require-dir(jp($base, "zed"))
  } else {
    die("unknown editor: $editor", 2)
  }
}

fn copy-tree(src: string, dst: string) {
  mkdir-all($dst)
  let entries = list-dir($src)
  for e in $entries {
    if ($e.name == ".git") { continue }
    let s = join-path($src, $e.name)
    let d = join-path($dst, $e.name)
    if ($e.is_dir) { copy-tree($s, $d) } else { cp-all($s, $d) }
  }
}

fn install-file(src: string, dst: string) {
  if ($flag_dry_run) {
    if (path-exists($dst) && !$flag_force) {
      println "[dry-run] skip $dst (exists; use --force to overwrite)"
    } else {
      println "[dry-run] install-file $src -> $dst"
    }
  } else if (path-exists($dst) && !$flag_force) {
    println "skip $dst (exists; use --force to overwrite)"
  } else {
    mkdir-all(pop-path($dst))
    cp-all($src, $dst)
    println "installed $dst"
  }
}

fn install-dir(src: string, dst: string) {
  if ($flag_dry_run) {
    if (path-exists($dst) && !$flag_force) {
      println "[dry-run] skip $dst (exists; use --force to overwrite)"
    } else {
      println "[dry-run] install-dir $src -> $dst"
    }
  } else if (path-exists($dst) && !$flag_force) {
    println "skip $dst (exists; use --force to overwrite)"
  } else {
    if (path-exists($dst) && $flag_force) { rm-all($dst) }
    copy-tree($src, $dst)
    println "installed $dst"
  }
}

fn uninstall-path(p: string) {
  if ($flag_dry_run) {
    println "[dry-run] remove $p"
  } else if (path-exists($p)) {
    rm-all($p)
    println "removed $p"
  } else {
    println "not installed (nothing to remove): $p"
  }
}

fn uninstall-file(p: string) {
  if ($flag_dry_run) {
    println "[dry-run] remove $p"
  } else if (path-exists($p)) {
    rm-all($p)
    println "removed $p"
  } else {
    println "not installed (nothing to remove): $p"
  }
}

fn print-hint(editor: string) {
  let base = $editors_base
  if ($editor == "nano") {
    println "nano: add this line to ~/.nanorc yourself (the installer does not edit it):"
    println "  include \"$nano_dst\""
  } else if ($editor == "helix") {
    println "helix: merge the language config (not done automatically):"
    println "  cat \"$(jp(jp($base, "helix"), "languages.toml"))\" >> \"$(jp(jp($config_dir_v, "helix"), "languages.toml"))\""
    println "  hx --grammar fetch && hx --grammar build"
  } else if ($editor == "bat") {
    println "bat: rebuild the syntax cache:"
    println "  bat cache --build"
  } else if ($editor == "jetbrains") {
    println "jetbrains: in Settings/Preferences -> Editor -> TextMate Bundles, click + and add this exact path:"
    println "  $jetbrains_dst"
  } else if ($editor == "zed") {
    println "zed: if the copied work directory is not picked up, use the command palette 'zed: install dev extension' (Extensions panel -> Install Dev Extension) and select:"
    println "  $(jp($base, "zed"))"
  } else if ($editor == "emacs") {
    println "emacs: add to your init file:"
    println "  (add-to-list 'load-path \"$(pop-path($emacs_dst))\")"
    println "  (require 'vaelshell-ts-mode)"
  } else if (is-one-of($editor, ["vscode", "cursor", "windsurf", "vscodium"])) {
    println "$editor: restart the editor (or reload the window) to pick up the extension."
  } else if ($editor == "visual-studio") {
    println "visual-studio: restart Visual Studio to pick up the TextMate bundle."
  } else if ($editor == "sublime") {
    println "sublime: restart Sublime Text (or reopen the file) to pick up the syntax."
  } else if ($editor == "fresh") {
    println "fresh: restart Fresh to pick up the vaelshell-fresh language package."
  } else if ($editor == "neovim") {
    println "neovim: restart neovim (or reopen the file) to pick up filetype/syntax detection."
  } else if ($editor == "vim") {
    println "vim: restart vim (or reopen the file) to pick up filetype/syntax detection."
  } else if ($editor == "ttt") {
    println "ttt: restart TTT and reopen a .vsh/.vshm file to verify highlighting."
  }
}

fn install-editor(editor: string) {
  let base = $editors_base
  let home = $home_dir_v
  let cfg = $config_dir_v
  let data = $data_dir_v
  if ($editor == "vscode") {
    install-dir(jp($base, "vscode"), jp(jp(jp($home, ".vscode"), "extensions"), "vaelshell"))
  } else if ($editor == "cursor") {
    install-dir(jp($base, "vscode"), jp(jp(jp($home, ".cursor"), "extensions"), "vaelshell"))
  } else if ($editor == "windsurf") {
    install-dir(jp($base, "vscode"), jp(jp(jp(jp($home, ".codeium"), "windsurf"), "extensions"), "vaelshell"))
  } else if ($editor == "vscodium") {
    install-dir(jp($base, "vscode"), jp(jp(jp($home, ".vscode-oss"), "extensions"), "vaelshell"))
  } else if ($editor == "visual-studio") {
    install-dir(jp($base, "vscode"), jp(jp(jp($home, ".vs"), "Extensions"), "vaelshell"))
  } else if ($editor == "neovim") {
    let dst = jp($cfg, "nvim")
    install-file(jp(jp(jp($base, "neovim"), "ftdetect"), "vaelshell.lua"), jp(jp($dst, "ftdetect"), "vaelshell.lua"))
    install-file(jp(jp(jp($base, "neovim"), "syntax"), "vaelshell.vim"), jp(jp($dst, "syntax"), "vaelshell.vim"))
    install-file(jp(jp(jp($base, "neovim"), "ftplugin"), "vaelshell.lua"), jp(jp($dst, "ftplugin"), "vaelshell.lua"))
  } else if ($editor == "vim") {
    var dst = jp($home, ".vim")
    if (is-windows()) { dst = jp($home, "vimfiles") }
    install-file(jp(jp(jp($base, "vim"), "ftdetect"), "vaelshell.vim"), jp(jp($dst, "ftdetect"), "vaelshell.vim"))
    install-file(jp(jp(jp($base, "vim"), "syntax"), "vaelshell.vim"), jp(jp($dst, "syntax"), "vaelshell.vim"))
    install-file(jp(jp(jp($base, "vim"), "ftplugin"), "vaelshell.vim"), jp(jp($dst, "ftplugin"), "vaelshell.vim"))
  } else if ($editor == "nano") {
    nano_dst = jp(jp($home, ".nano"), "vaelshell.nanorc")
    install-file(jp(jp($base, "nano"), "vaelshell.nanorc"), $nano_dst)
  } else if ($editor == "fresh") {
    install-dir(jp($base, "fresh"), jp(jp(jp($cfg, "fresh"), "packages"), "vaelshell-fresh"))
  } else if ($editor == "ttt") {
    install-file(jp(jp($base, "ttt"), "vaelshell.tmLanguage.json"), jp(jp(jp($cfg, "ttt"), "grammars"), "vaelshell.tmLanguage.json"))
  } else if ($editor == "helix") {
    install-file(jp(jp(jp($base, "tree-sitter"), "queries"), "highlights.scm"), jp(jp(jp(jp(jp($cfg, "helix"), "runtime"), "queries"), "vaelshell"), "highlights.scm"))
  } else if ($editor == "sublime") {
    install-file(jp(jp($base, "sublime"), "vaelshell.sublime-syntax"), jp(sublime-user-dir($home, $cfg), "vaelshell.sublime-syntax"))
  } else if ($editor == "bat") {
    install-file(jp(jp($base, "sublime"), "vaelshell.sublime-syntax"), jp(jp(jp($cfg, "bat"), "syntaxes"), "vaelshell.sublime-syntax"))
  } else if ($editor == "emacs") {
    emacs_dst = jp(jp(jp($cfg, "emacs"), "lisp"), "vaelshell-ts-mode.el")
    install-file(jp(jp($base, "emacs"), "vaelshell-ts-mode.el"), $emacs_dst)
  } else if ($editor == "zed") {
    install-dir(jp($base, "zed"), jp(jp(jp(jp($cfg, "zed"), "extensions"), "work"), "vaelshell"))
  } else if ($editor == "jetbrains") {
    jetbrains_dst = jp(jp($data, "vaelshell"), "jetbrains-textmate-bundle")
    install-dir(jp($base, "vscode"), $jetbrains_dst)
  } else {
    die("unknown editor: $editor", 2)
  }
  print-hint($editor)
}

fn uninstall-editor(editor: string) {
  let home = $home_dir_v
  let cfg = $config_dir_v
  let data = $data_dir_v
  if ($editor == "vscode") {
    uninstall-path(jp(jp(jp($home, ".vscode"), "extensions"), "vaelshell"))
  } else if ($editor == "cursor") {
    uninstall-path(jp(jp(jp($home, ".cursor"), "extensions"), "vaelshell"))
  } else if ($editor == "windsurf") {
    uninstall-path(jp(jp(jp(jp($home, ".codeium"), "windsurf"), "extensions"), "vaelshell"))
  } else if ($editor == "vscodium") {
    uninstall-path(jp(jp(jp($home, ".vscode-oss"), "extensions"), "vaelshell"))
  } else if ($editor == "visual-studio") {
    uninstall-path(jp(jp(jp($home, ".vs"), "Extensions"), "vaelshell"))
  } else if ($editor == "neovim") {
    let dst = jp($cfg, "nvim")
    uninstall-file(jp(jp($dst, "ftdetect"), "vaelshell.lua"))
    uninstall-file(jp(jp($dst, "syntax"), "vaelshell.vim"))
    uninstall-file(jp(jp($dst, "ftplugin"), "vaelshell.lua"))
  } else if ($editor == "vim") {
    var dst = jp($home, ".vim")
    if (is-windows()) { dst = jp($home, "vimfiles") }
    uninstall-file(jp(jp($dst, "ftdetect"), "vaelshell.vim"))
    uninstall-file(jp(jp($dst, "syntax"), "vaelshell.vim"))
    uninstall-file(jp(jp($dst, "ftplugin"), "vaelshell.vim"))
  } else if ($editor == "nano") {
    uninstall-file(jp(jp($home, ".nano"), "vaelshell.nanorc"))
  } else if ($editor == "fresh") {
    uninstall-path(jp(jp(jp($cfg, "fresh"), "packages"), "vaelshell-fresh"))
  } else if ($editor == "ttt") {
    uninstall-file(jp(jp(jp($cfg, "ttt"), "grammars"), "vaelshell.tmLanguage.json"))
  } else if ($editor == "helix") {
    uninstall-file(jp(jp(jp(jp(jp($cfg, "helix"), "runtime"), "queries"), "vaelshell"), "highlights.scm"))
  } else if ($editor == "sublime") {
    uninstall-file(jp(sublime-user-dir($home, $cfg), "vaelshell.sublime-syntax"))
  } else if ($editor == "bat") {
    uninstall-file(jp(jp(jp($cfg, "bat"), "syntaxes"), "vaelshell.sublime-syntax"))
  } else if ($editor == "emacs") {
    uninstall-file(jp(jp(jp($cfg, "emacs"), "lisp"), "vaelshell-ts-mode.el"))
  } else if ($editor == "zed") {
    uninstall-path(jp(jp(jp(jp($cfg, "zed"), "extensions"), "work"), "vaelshell"))
  } else if ($editor == "jetbrains") {
    uninstall-path(jp(jp($data, "vaelshell"), "jetbrains-textmate-bundle"))
  } else {
    die("unknown editor: $editor", 2)
  }
}

# --- argument parsing (top level: $args is the script's argv here) ----------
for a in $args {
  if ($a == "--list") {
    flag_list = true
  } else if ($a == "--help") {
    flag_help = true
  } else if ($a == "-h") {
    flag_help = true
  } else if ($a == "--all") {
    flag_all = true
  } else if ($a == "--dry-run") {
    flag_dry_run = true
  } else if ($a == "-n") {
    flag_dry_run = true
  } else if ($a == "--uninstall") {
    flag_uninstall = true
  } else if ($a == "--force") {
    flag_force = true
  } else if (is-one-of($a, $all_editors)) {
    if (!is-one-of($a, $targets)) { targets += $a }
  } else if (starts-dash($a)) {
    eprintln "error: unknown option: $a"
    eprintln "Run with --help for usage."
    exit 2
  } else {
    eprintln "error: unknown editor: $a"
    eprintln "supported editors: vscode cursor windsurf vscodium visual-studio neovim vim nano fresh ttt helix sublime bat emacs zed jetbrains"
    exit 2
  }
}

if ($flag_help) {
  print-usage()
  exit 0
}

if ($flag_list) {
  print-list()
  exit 0
}

if ($flag_all) {
  for t in $all_editors {
    if ($t == "visual-studio") {
      if (is-windows()) {
        if (!is-one-of($t, $targets)) { targets += $t }
      }
    } else {
      if (!is-one-of($t, $targets)) { targets += $t }
    }
  }
}

if (len($targets) == 0) {
  eprintln "error: no editor specified (use --list, --all, or name one or more editors)"
  eprintln "Run with --help for usage."
  exit 2
}

home_dir_v = home-dir()
if (is-empty($home_dir_v)) {
  die("cannot determine home directory (HOME/USERPROFILE unset)", 1)
}
config_dir_v = xdg-config-dir($home_dir_v)
data_dir_v = xdg-data-dir($home_dir_v)

# Piped via stdin (`vsh -` / `vsh -s`): there is no script file, so
# $SCRIPT_DIR is the cwd. If the cwd is a checkout root, its editors/ tree
# holds the sources (editors/vim/syntax/vaelshell.vim) — use it directly
# instead of cloning. From anywhere else the check below still fails and
# the clone bootstrap runs as before.
if (!local-sources-present()) {
  let nested_base = jp($SCRIPT_DIR, "editors")
  let nested_st = stat-file(jp(jp(jp($nested_base, "vim"), "syntax"), "vaelshell.vim"))
  if ($nested_st != null && $nested_st.is_file) {
    editors_base = $nested_base
  }
}

# Remote self-bootstrap: a standalone copy (e.g. downloaded to /tmp) has no
# sibling editors/ sources beside $SCRIPT_DIR, so shallow-clone this repo
# into a mktemp --dir directory (removed by the top-level defer above) and
# install from the clone. --list/--help returned earlier and --uninstall
# needs no sources, so neither clones. The URL is quoted: an unquoted //
# would start a vsh comment.
if (!$flag_uninstall && !local-sources-present()) {
  var ref = $env.VSH_REF
  if (is-empty($ref)) { ref = "dev" }
  tmp_clone_v = mktemp(--dir, --prefix "vaelshell-editors-")
  eprintln "vaelshell editors installer: fetching sources (git clone --depth 1 --branch $ref https://github.com/vaelworks/vaelshell.git)"
  git clone --depth 1 --branch "$ref" --recurse-submodules --shallow-submodules "https://github.com/vaelworks/vaelshell.git" "$(jp($tmp_clone_v, "repo"))"
  editors_base = jp(jp($tmp_clone_v, "repo"), "editors")
  if (!local-sources-present()) {
    die("failed to fetch VaelShell sources (git clone of branch/tag '$ref' failed or produced no editors/ tree) — check that git is installed, network is reachable, and \$env.VSH_REF names a valid branch or tag. Note: a plain --dry-run is consumed by the vsh CLI sandbox before this script runs (the clone becomes a no-op); use '-- --dry-run' after the script path for this script's own dry-run output", 1)
  }
}

# Validate every source up front so a missing submodule fails cleanly
# before anything is installed. Uninstall needs no sources.
if (!$flag_uninstall) {
  for e in $targets { validate-editor($e) }
}

for e in $targets {
  if ($flag_uninstall) {
    uninstall-editor($e)
  } else {
    install-editor($e)
  }
}

exit 0
