---
title: Editor Setup and LSP
description: Connect VS Code and forks, Fresh, TTT, GNU Nano, Neovim, classic Vim/vi, Zed, JetBrains IDEs, Visual Studio, Helix, Sublime Text, OpenIDEA, and Emacs to vsh lsp — including remote one-liner editor installers and the standalone Tree-sitter, Sublime-syntax, and TextMate grammars.
---

# Configure editor support

The language server is the `vsh lsp` stdio process. VaelShell ships fourteen editor packages
under `editors/` in the source checkout: VS Code and forks, Fresh, TTT, GNU Nano, Neovim,
classic Vim, Zed, JetBrains IDEs, Visual Studio, Helix, Sublime Text, OpenIDEA, and Emacs (plus the
standalone Tree-sitter grammar they reuse). Make sure the `vsh` executable is on the editor's
`PATH` (or configure its absolute path), then associate `.vsh`, `.vash`, and `.vshm` files with the
VaelShell language. GNU Nano is highlighting-only (and the installer's Visual Studio copy is
too — the full VSIX gives `vsh lsp`); the other packages also wire up `vsh lsp` (or, for
classic Vim, an optional LSP plugin you add yourself).

Eight packages live in standalone `vaelworks/*` repos, vendored into the main checkout as git
submodules:

| Standalone repo | In-tree path | What it provides |
| --- | --- | --- |
| [`vaelworks/vaelshell-vscode-plugin`](https://github.com/vaelworks/vaelshell-vscode-plugin) | `editors/vscode` | VS Code, Cursor, Windsurf, and VSCodium language & LSP extension and reusable TextMate grammar; bundle reused by JetBrains and Visual Studio |
| [`vaelworks/vaelshell-vs-plugin`](https://github.com/vaelworks/vaelshell-vs-plugin) | `editors/visual-studio` | Visual Studio 2022/2026 (Windows): C# VSIX extension (`ILanguageClient` spawning `vsh lsp`) with the bundled TextMate grammar |
| [`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) | `editors/tree-sitter` | Tree-sitter grammar (`grammar.js`, committed `src/parser.c`, `queries/highlights.scm`) pinned by Zed and reusable from Neovim, Helix, and Emacs |
| [`vaelworks/vaelshell.nvim`](https://github.com/vaelworks/vaelshell.nvim) | `editors/neovim` | Neovim plugin (`ftdetect`, syntax, `ftplugin` starting `vsh lsp`) |
| [`vaelworks/zed-vaelshell`](https://github.com/vaelworks/zed-vaelshell) | `editors/zed` | Zed dev extension registering `vaelshell` + `vaelshell-lsp` |
| [`vaelworks/fresh-vaelshell`](https://github.com/vaelworks/fresh-vaelshell) | `editors/fresh` | Fresh language pack (Sublime-syntax grammar, `vsh lsp` with `autoStart`) |
| [`vaelworks/sublime-vaelshell`](https://github.com/vaelworks/sublime-vaelshell) | `editors/sublime` | Sublime Text package (standalone repo): Sublime-syntax grammar at the repo root (`vaelshell.sublime-syntax`, also driving `bat`/`delta`) plus `vsh lsp` via the LSP package |
| [`vaelworks/openidea-vaelshell`](https://github.com/vaelworks/openidea-vaelshell) | `editors/openidea` | OpenIDEA plugin: `.vsh`/`.vash`/`.vshm` language definition, snippets, file templates, and `vsh lsp` (optional `process:vsh` capability) |

Clone with `git clone --recursive` (or run `git submodule update --init` after a plain clone)
to populate the submodules — or clone a standalone repo directly and point your editor at that
checkout instead. The remaining `editors/*` integrations (TTT, GNU Nano, classic Vim,
JetBrains, Helix, and Emacs) are lightweight in-tree configs reusing the existing
TextMate, Sublime Syntax, and Tree-sitter grammars plus `vsh lsp`.

## Install everything with one command — locally or remotely

Four equivalent installers live in `editors/` — pick whichever runtime you already have. All
four share the same flags (`--list`, `--help`/`-h`, `<editor>...`, `--all`, `--dry-run`/`-n`,
`--uninstall`, `--force`), never touch shell profiles (`.bashrc`, `.zshrc`, `.profile`, …),
install into XDG / OS-native config paths, and fail cleanly when a required submodule is empty:

```sh
editors/install.sh vscode vim nano fresh neovim            # Bash 3.2+ (macOS/Linux, Git Bash)
.\editors\install.ps1 vscode vim nano fresh neovim        # PowerShell 5.1+ / pwsh 7+
vjs editors/install.vjs vscode vim nano fresh neovim       # VaelJS (vjs 0.0.0-alpha.28+)
./vsh --clean editors/install.vsh vscode vim nano fresh neovim   # VaelShell, any cwd via $SCRIPT_DIR
```

All four also work remotely — no checkout needed. When piped from stdin or run standalone
with no sibling `editors/` sources, they shallow-clone this repo
(`git clone --depth 1 --branch <ref> --recurse-submodules --shallow-submodules`, ref from
`VSH_REF`, default `dev` — set it to a tag to pin a version) into a temp directory, install
from the clone, and remove it on exit. Requires `git` on `PATH` and network access;
`--list`/`--help`/`--uninstall` never clone, so they work offline even when piped. The
one-liners below lead with the short hosted URLs at `https://vaelshell.com/editors/install.sh`,
`https://vaelshell.com/editors/install.ps1`, `https://vaelshell.com/editors/install.vjs`, and
`https://vaelshell.com/editors/install.vsh`; they mirror
`raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.*` (i.e.
`https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh` and siblings),
served from the `dev` branch of `vaelworks/vaelshell`:

```sh
# Bash (Linux / macOS) — targets are passed after `bash -s --`
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- --all
curl -fsSL https://vaelshell.com/editors/install.sh | VSH_REF=dev bash -s -- vscode   # pin branch/tag

# VaelJS (vjs) — direct zero-curl one-liner (--allow-remote fetches the URL;
# --allow-all grants the fs/env/sys/run access needed for the git clone):
vjs --allow-remote --allow-all https://vaelshell.com/editors/install.vjs vscode neovim vim
VSH_REF=dev vjs --allow-remote --allow-all https://vaelshell.com/editors/install.vjs vscode   # pin branch/tag
# Fallback (download first, then run the local copy):
curl -fsSL https://vaelshell.com/editors/install.vjs -o /tmp/vsh-install.vjs
vjs --allow-all /tmp/vsh-install.vjs vscode neovim

# VaelShell (vsh):
curl -fsSL https://vaelshell.com/editors/install.vsh -o /tmp/vsh-install.vsh
vsh --clean /tmp/vsh-install.vsh vscode neovim
# Or piped straight into `vsh -` / `vsh -s` (stdin script execution; args after `--` are the script's):
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh - vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh -s -- --dry-run vscode
```

```powershell
# PowerShell (Windows / cross-platform) — `irm | iex` cannot take positional
# arguments, so pass targets via $env:VSH_EDITORS (comma/space separated;
# flags such as --dry-run/--force work there too):
$env:VSH_EDITORS = 'vscode,visual-studio'
irm https://vaelshell.com/editors/install.ps1 | iex
# Pin a branch/tag in the same session:  $env:VSH_REF = 'dev'
# Or download & run, which accepts flags directly:
irm https://vaelshell.com/editors/install.ps1 -OutFile install-editors.ps1
.\install-editors.ps1 vscode visual-studio --dry-run
```

Without `--force`, an already-installed destination is skipped (not overwritten) and
reported; `--uninstall` removes only what the installer put there. Note the `vsh` CLI
consumes its own flags before the script sees its arguments (`--dry-run`, `-h`), so pass the
installer's own planning flag after `--`: `./vsh --clean editors/install.vsh -- --dry-run vscode vim nano`.

## 1. Verify the server executable

Build VaelShell using the source repository's documented build command, then install it on
`PATH` and check that the executable can be found:

```sh
blood build vaelshell.cli.main -o ./vsh
install -m755 ./vsh ~/.local/bin/vsh
vsh --help
```

`vsh lsp` waits for LSP JSON-RPC messages on stdin/stdout. Do not launch it as an ordinary
interactive terminal command and expect a prompt; editor clients own the protocol connection.

## 2. VS Code, Cursor, Windsurf & VSCodium (`editors/vscode`)

The bundled extension provides the language configuration, TextMate grammar, and LSP client. It
works in VS Code and its forks — Cursor, Windsurf, and VSCodium. It lives in the standalone
[`vaelworks/vaelshell-vscode-plugin`](https://github.com/vaelworks/vaelshell-vscode-plugin)
repo, vendored here as the `editors/vscode` submodule. From the VaelShell source checkout:

```sh
cd editors/vscode
npm install
ln -s "$(pwd)" ~/.vscode/extensions/vaelshell
```

For Cursor use `~/.cursor/extensions/vaelshell`, for Windsurf
`~/.windsurf/extensions/vaelshell`, and for VSCodium `~/.vscode-oss/extensions/vaelshell`.
Restart or reload the editor after adding the symlink.

To package an installable extension instead:

```sh
cd editors/vscode
npm install
npx @vscode/vsce package
code --install-extension vaelshell-0.1.0.vsix
```

Configure the LSP client when `vsh` is not on the editor's `PATH`:

```json
{
  "vaelshell.lsp.enable": true,
  "vaelshell.lsp.path": "/absolute/path/to/vsh",
  "vaelshell.lsp.args": ["lsp"]
}
```

`vaelshell.lsp.enable` defaults to `true`, `vaelshell.lsp.path` to `"vsh"`, and
`vaelshell.lsp.args` to `["lsp"]`.

## 3. Fresh (`editors/fresh`, sinelaw/fresh)

The Fresh language pack registers the `vaelshell` Sublime-syntax grammar
(`grammars/vaelshell.sublime-syntax` — shebangs, comments, heredocs, strings/interpolations,
attributes, keywords, types, reserved globals/`$vars`, numbers/durations, flags, and
pipes/redirects), the `//` comment/indent language rules, and `vsh lsp` with
`autoStart: true`:

```sh
mkdir -p ~/.config/fresh/packages
cp -r editors/fresh ~/.config/fresh/packages/vaelshell-fresh
# or, during development:
ln -s "$PWD/editors/fresh" ~/.config/fresh/packages/vaelshell-fresh
```

Restart Fresh and open a `.vsh`, `.vash`, or `.vshm` file (or a file starting with
`#!/usr/bin/env vsh`); the server starts automatically. The manifest entries that matter are
`fresh.grammar` → `grammars/vaelshell.sublime-syntax`, `fresh.language`, and `fresh.lsp` →
`{ "command": "vsh", "args": ["lsp"], "autoStart": true }`.

## 4. TTT (`editors/ttt`, eugenioenko/ttt)

TTT reuses a synced copy of the TextMate grammar (`vaelshell.tmLanguage.json`,
`scopeName: "source.vsh"`, `fileTypes: ["vsh", "vash", "vshm"]`). Copy or symlink it into TTT's
grammars directory:

```sh
cp editors/ttt/vaelshell.tmLanguage.json ~/.config/ttt/grammars/
# or symlink during development:
ln -s "$PWD/editors/ttt/vaelshell.tmLanguage.json" ~/.config/ttt/grammars/vaelshell.tmLanguage.json
```

Or reference it by path in TTT's language/grammar registration (`"language": "vaelshell"`,
`"scopeName": "source.vsh"`, `"extensions": ["vsh", "vash", "vshm"]`). Then register the language
server named `vaelshell-lsp` (always the `vsh` binary with the `lsp` argument):

```json
{
  "languageServers": {
    "vaelshell-lsp": {
      "command": "vsh",
      "args": ["lsp"],
      "languages": ["vaelshell"]
    }
  }
}
```

Adapt the exact key names to your TTT version's settings schema if they differ. Restart TTT
and open a `.vsh`/`.vash` file to verify highlighting, diagnostics, completion, hover, and symbols.

## 5. GNU Nano (`editors/nano`)

Highlighting only (Nano has no LSP client). Copy `vaelshell.nanorc` and include it from
`~/.nanorc`:

```sh
mkdir -p ~/.nano
cp editors/nano/vaelshell.nanorc ~/.nano/vaelshell.nanorc
printf '%s\n' 'include "~/.nano/vaelshell.nanorc"' >> ~/.nanorc
```

The syntax covers `.vsh`/`.vash`/`.vshm` files and `#!/usr/bin/env vsh` shebangs: keywords, types,
attributes (`@help`, `@example`, `@alias`, `@index`, `@in`, `@desc`, `@tab`), reserved globals,
`$vars`, numbers/durations, operators, flags, strings, heredoc openers, and comments. Then
open a script with `nano script.vsh`.

## 6. Neovim (`editors/neovim`)

The package provides `ftdetect/vaelshell.lua` (`.vsh`/`.vash`/`.vshm` and the `vsh` shebang →
`vaelshell` filetype), a full `syntax/vaelshell.vim`, and `ftplugin/vaelshell.lua`
(`commentstring = "// %s"`, 2-space `shiftwidth`/`tabstop`, and `vim.lsp.start` for `vsh lsp`
with `module.vshm`/`.git` as the project root). With lazy.nvim:

```lua
{
  dir = "~/work/vaelshell/editors/neovim", -- or wherever you cloned vaelshell
  ft = { "vaelshell" },
}
```

Or with native packages / manual copy:

```sh
mkdir -p ~/.local/share/nvim/site/pack/vaelshell/start
ln -s "$PWD/editors/neovim" ~/.local/share/nvim/site/pack/vaelshell/start/vaelshell
# or copy ftdetect/, syntax/, and ftplugin/ into ~/.config/nvim/
```

The equivalent inline snippet, if you prefer configuring the built-in LSP client yourself:

```lua
vim.filetype.add({
  extension = {
    vsh = "vaelshell",
    vash = "vaelshell",
    vshm = "vaelshell",
  },
})

vim.api.nvim_create_autocmd("FileType", {
  pattern = "vaelshell",
  callback = function(args)
    vim.lsp.start({
      name = "vaelshell-lsp",
      cmd = { "vsh", "lsp" },
      root_dir = vim.fs.root(args.buf, { "module.vshm", ".git" }),
    })
  end,
})
```

If your executable is not on `PATH`, replace `"vsh"` with its absolute path.

## 7. Classic Vim / vi (`editors/vim`)

Classic Vim gets pure-Vimscript (no Lua) support from `editors/vim/`: `ftdetect` mapping
`*.vsh`/`*.vash`/`*.vshm` and the `^#!.*\bvsh\b` shebang (written in Vimscript regex as
`^#!.*\<vsh\>`, since `\b` means a literal backspace in Vim) to the `vaelshell` filetype
via `autocmd BufRead,BufNewFile … setfiletype vaelshell`, the same full
`syntax/vaelshell.vim` as Neovim (a verbatim copy — keep the two in sync:
`cp ../neovim/syntax/vaelshell.vim syntax/vaelshell.vim`), and an `ftplugin` setting
`commentstring=// %s`, `shiftwidth=2`, `tabstop=2`, `softtabstop=2`, and `expandtab`, with a
matching `b:undo_ftplugin`. Install into `~/.vim/` on Unix/macOS (`~/vimfiles/` on Windows):

```sh
mkdir -p ~/.vim/ftdetect ~/.vim/syntax ~/.vim/ftplugin
cp editors/vim/ftdetect/vaelshell.vim ~/.vim/ftdetect/
cp editors/vim/syntax/vaelshell.vim    ~/.vim/syntax/
cp editors/vim/ftplugin/vaelshell.vim  ~/.vim/ftplugin/
# or: editors/install.sh vim   (preview first with: editors/install.sh --dry-run vim)
```

Restart Vim and open a `.vsh`/`.vash`/`.vshm` file (or a `#!/usr/bin/env vsh` script) to verify. To
uninstall, delete the three `vaelshell.vim` files again, or run
`editors/install.sh --uninstall vim`.

Classic Vim has no built-in LSP client (unlike Neovim's `vim.lsp.start`), so the ftplugin
deliberately does not start `vsh lsp`. With an LSP plugin installed, register the server
yourself. With [yegappan/lsp](https://github.com/yegappan/lsp) (in `~/.vimrc`, after the
plugin loads):

```vim
if executable('vsh')
  call LspAddServer([#{
    \   name: 'vaelshell-lsp',
    \   filetype: 'vaelshell',
    \   path: 'vsh',
    \   args: ['lsp'],
    \ }])
endif
```

With [prabirshrestha/vim-lsp](https://github.com/prabirshrestha/vim-lsp):

```vim
if executable('vsh')
  augroup VaelShellLsp
    autocmd!
    autocmd User lsp_setup call lsp#register_server({
          \ 'name': 'vaelshell-lsp',
          \ 'filetype': 'vaelshell',
          \ 'path': 'vsh',
          \ 'args': ['lsp'],
          \ 'root_uri': { info -> lsp#utils#find_nearest_parent_file_directory(lsp#utils#get_buffer_path(), 'module.vshm') . '/' },
          \ })
  augroup END
endif
```

Either way the server spawned is `vsh lsp` (so `vsh` must be on your `PATH`), providing
diagnostics, completions, hover, and document symbols.

Strict POSIX `vi`/`nvi`/BusyBox `vi` has no syntax highlighting engine at all — there is no
`syntax/`/`ftplugin/` mechanism to load, so these files cannot give such editors
highlighting, and there is nothing to install for them. On systems where `vi` is a symlink to
Vim (the common case on modern Linux distributions and macOS), `vi` **is** Vim and the
`~/.vim/` install works out of the box.

## 8. Zed (`editors/zed`)

The package is a Zed dev extension: `extension.toml` registers the `vaelshell` language and
the `vaelshell-lsp` server, and `languages/vaelshell/config.toml` declares the `vsh`/`vash`/`vshm`
path suffixes, the `^#!.*\bvsh\b` first-line pattern, `//` line comments, brackets, and
autoclose rules. Install it as a dev extension:

```sh
mkdir -p ~/.local/share/zed/extensions/dev
ln -s "$PWD/editors/zed" ~/.local/share/zed/extensions/dev/vaelshell
```

Then run `zed: install dev extension` (command palette / Extensions panel → "Install Dev
Extension") and select the `editors/zed` directory. Wire up `vsh lsp` in Zed `settings.json`
(`~/.config/zed/settings.json`):

```json
{
  "lsp": {
    "vaelshell-lsp": {
      "binary": {
        "path": "vsh",
        "arguments": ["lsp"]
      }
    }
  },
  "languages": {
    "vaelshell": {
      "language_servers": ["vaelshell-lsp"]
    }
  }
}
```

If your Zed version uses the older `language_servers` settings shape, use
`{ "language_servers": { "vaelshell-lsp": { "command": "vsh", "args": ["lsp"] } } }` instead.
Either way the server started is `vsh lsp` (no TCP port); restart Zed and open a `.vsh`/`.vash` file
to verify.

## 9. JetBrains IDEs (`editors/jetbrains`)

For IntelliJ IDEA, Rider, WebStorm, CLion, GoLand, RustRover, and PyCharm (identical steps in
each; only the IDE name and some settings labels differ):

1. **Highlighting — built-in TextMate Bundles.** Enable the TextMate Bundles plugin if needed
   (**Settings/Preferences → Plugins → Installed → TextMate Bundles**), then
   **Settings/Preferences → Editor → TextMate Bundles → `+`/Add…** and select the
   `editors/vscode/` directory (the folder containing `package.json`, not `syntaxes/` and not
   the grammar file). **Apply/OK** and restart (or reopen the file). That bundle's
   `package.json` already declares the `vaelshell` language (`.vsh`/`.vash`/`.vshm`,
   `firstLine: "^#!.*\\bvsh\\b"`) and grammar `syntaxes/vaelshell.tmLanguage.json`
   (`scopeName: "source.vsh"`).
2. **LSP — LSP4IJ.** Install **LSP4IJ** (by Red Hat) from the Marketplace, then register a
   generic language server under **Settings/Preferences → Languages & Frameworks → Language
   Servers → `+`**: name it e.g. `vaelshell-lsp`, set the command to `vsh lsp` (or the
   absolute path to `vsh`/`vsh.exe` plus `lsp` if `vsh` is not on the IDE's `PATH`), leave
   the working directory at `$ProjectFileDir$`, and add the file-extension mappings `vsh`,
   `vash`, and `vshm`. Open a `.vsh`/`.vash` file to verify diagnostics, completions, hover, and symbols.

## 10. Visual Studio 2022/2026 (`editors/visual-studio`)

Visual Studio 2022/2026 (Windows) support lives in the standalone
[`vaelworks/vaelshell-vs-plugin`](https://github.com/vaelworks/vaelshell-vs-plugin) repo,
vendored here as the `editors/visual-studio` submodule: a C# VSIX extension
(`ILanguageClient` spawning `vsh lsp`, or `%VSH_LSP_PATH%` when set) with the bundled
TextMate grammar (`Grammars/vaelshell.tmLanguage.json` + `language-configuration.json`,
registered via `vaelshell.pkgdef`) — the full VSIX gives `vsh lsp`.

There is also a zero-build, highlighting-only fallback via Visual Studio's native TextMate
grammar support reusing the VS Code bundle. From the repo root on Windows, copy
`editors/vscode/` into `%USERPROFILE%\.vs\Extensions\vaelshell\` and restart Visual
Studio — for example in PowerShell (this is the copy the cross-platform installer makes):

```powershell
$dest = "$env:USERPROFILE\.vs\Extensions\vaelshell"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Recurse -Force .\editors\vscode\* $dest
```

Equivalent one-liners: in cmd, `xcopy /E /Y /I editors\vscode\* %USERPROFILE%\.vs\Extensions\vaelshell\`;
in `vsh`, `cp-all("editors/vscode", "$host.HOME/.vs/Extensions/vaelshell")` after
`import std/fs`. Highlighting then comes from the bundle's `package.json` (`vaelshell`
language, `.vsh`/`.vash`/`.vshm`, `firstLine: "^#!.*\\bvsh\\b"`, grammar
`syntaxes/vaelshell.tmLanguage.json`, scope `source.vsh`). The TextMate-only copy does not
start `vsh lsp` via Visual Studio's native TextMate support — use the VSIX above (or VS
Code or another editor) for diagnostics/completion.
To update, re-run the copy and restart; to remove, delete
`%USERPROFILE%\.vs\Extensions\vaelshell\` and restart.

## 11. Helix (`editors/helix`)

Helix uses the ready-to-merge `editors/helix/languages.toml`. Append it to
`~/.config/helix/languages.toml` (merge by hand if you already have `vaelshell` entries),
then fetch/build the grammar and install the highlight queries from the Tree-sitter grammar:

```sh
mkdir -p ~/.config/helix
cat editors/helix/languages.toml >> ~/.config/helix/languages.toml
hx --grammar fetch && hx --grammar build
mkdir -p ~/.config/helix/runtime/queries/vaelshell
cp editors/tree-sitter/queries/highlights.scm ~/.config/helix/runtime/queries/vaelshell/highlights.scm
```

The merged entries are:

```toml
[language-server.vaelshell-lsp]
command = "vsh"
args = ["lsp"]

[[language]]
name = "vaelshell"
scope = "source.vsh"
file-types = ["vsh", "vash", "vshm"]
shebangs = ["vsh"]
comment-token = "//"
grammar = "vaelshell"
language-servers = ["vaelshell-lsp"]

[[grammar]]
name = "vaelshell"
source = { git = "https://github.com/vaelworks/tree-sitter-vaelshell", rev = "3860f06c699d2eafa66b967ecfacea210a6c7c4a" }
```

Restart Helix and open a `.vsh`/`.vash`/`.vshm` file to verify; `vsh lsp` then provides diagnostics,
completions, hover, and document symbols. To move to a newer grammar rev, bump `rev`,
re-run `hx --grammar fetch && hx --grammar build`, and re-copy `highlights.scm`.

## 12. Sublime Text, `bat` & `delta` (`editors/sublime`)

Sublime Text support lives in the standalone
[`vaelworks/sublime-vaelshell`](https://github.com/vaelworks/sublime-vaelshell) repo,
vendored here as the `editors/sublime` submodule (the syntax file sits at that repo's root,
ready for Sublime Package Control). Copy `editors/sublime/vaelshell.sublime-syntax` (a
verbatim copy of `editors/fresh/grammars/vaelshell.sublime-syntax`;
`file_extensions: [vsh, vash, vshm]`, `scope: source.vsh`) into `Packages/User/` — via
**Preferences → Browse Packages…** — or clone the standalone repo and copy from there, e.g.
on Linux:

```sh
cp editors/sublime/vaelshell.sublime-syntax \
  ~/.config/sublime-text/Packages/User/
```

Restart Sublime Text (or reopen the file) and open a `.vsh`/`.vash`/`.vshm` file. For LSP, install
the **LSP** package from Package Control and add to **Preferences → Package Settings → LSP →
Settings** (`LSP.sublime-settings`):

```json
{
    "clients": {
        "vaelshell-lsp": {
            "command": ["vsh", "lsp"],
            "selector": "source.vsh",
            "enabled": true
        }
    }
}
```

The same grammar file also drives `bat` (and tools using bat's asset cache, such as
`delta`):

```sh
mkdir -p "$(bat --config-dir)/syntaxes"
cp editors/sublime/vaelshell.sublime-syntax "$(bat --config-dir)/syntaxes/"
bat cache --build
bat --language=VaelShell demo.vsh
```

## 13. Emacs 29+ (`editors/emacs`)

Requires Emacs 29.1+ built with Tree-sitter support. Copy or symlink
`editors/emacs/vaelshell-ts-mode.el` onto your `load-path` and load it:

```sh
mkdir -p ~/.config/emacs/lisp
cp editors/emacs/vaelshell-ts-mode.el ~/.config/emacs/lisp/
# or, during development:
ln -s "$PWD/editors/emacs/vaelshell-ts-mode.el" ~/.config/emacs/lisp/vaelshell-ts-mode.el
```

```elisp
(add-to-list 'load-path "~/.config/emacs/lisp")
(require 'vaelshell-ts-mode)
```

Opening a `.vsh`/`.vash`/`.vshm` file (or an extensionless `#!/usr/bin/env vsh` script, via
`interpreter-mode-alist`) activates `vaelshell-ts-mode` (`//` line comments,
`/* ... */` block comments). The mode registers the `vaelshell` Tree-sitter grammar source
in `treesit-language-source-alist` (pinned to the same rev as Helix):

```elisp
(vaelshell "https://github.com/vaelworks/tree-sitter-vaelshell"
           "3860f06c699d2eafa66b967ecfacea210a6c7c4a")
```

Install it with `M-x treesit-install-language-grammar RET vaelshell RET` (a C compiler and
Tree-sitter development headers are needed), then reopen the buffer to switch from the
mode's regexp font-lock fallback to Tree-sitter highlighting. For LSP, loading the file
teaches the built-in `eglot` client to start `("vsh" "lsp")` for the mode once `eglot` is
loaded; start it automatically with:

```elisp
(require 'eglot)
(add-hook 'vaelshell-ts-mode-hook #'eglot-ensure)
```

## 14. OpenIDEA (`editors/openidea`)

OpenIDEA support lives in the standalone
[`vaelworks/openidea-vaelshell`](https://github.com/vaelworks/openidea-vaelshell) repo,
vendored here as the `editors/openidea` submodule: a data-only plugin providing a
`.vsh`/`.vash`/`.vshm` language definition (`languages/vaelshell.toml`, including
extensionless `#!/usr/bin/env vsh` shebangs), snippets, file templates (**New › VaelShell
Script** / **New › VaelShell Module**), and `vsh lsp` integration (diagnostics, completion,
hover, document symbols; the server is rooted at `.vshrc` or `.git`). The plugin asks for one
optional capability, `process:vsh`, which starts `vsh lsp`; approve it under
**Settings › Plugins › VaelShell** (without it you keep file detection, snippets, and
templates). To link it for local testing, install the `openidea-plugin` tool and run
`openidea-plugin link` from the plugin repo root (then refresh under
**Settings › Plugins**), or validate the package with `openidea-plugin check .`.

## The TextMate and Tree-sitter grammars

`editors/vscode/syntaxes/vaelshell.tmLanguage.json` is a standard JSON TextMate grammar with
scope name `source.vsh`, also reused by the TTT package and by TextMate-compatible highlighters
such as Shiki and Bat; grammar integration is separate from LSP diagnostics and completion.
The current grammar highlights heredocs (`<<EOF`, `<<'EOF'`, `<<"EOF"`, `<<-EOF`), module paths
(`std/…`, `win/…`, `linux/…`, `darwin/…`), `$IS_INTERACTIVE`, the `@tab` parameter-completion
attributes, and the `defer` keyword (alongside
`@help`/`@example`/`@alias`/`@index`/`@in`/`@desc`). Keep the grammar file in sync with the
VaelShell source checkout when updating the language syntax.

Separately, the standalone Tree-sitter grammar
([`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell),
vendored at `editors/tree-sitter`) provides `grammar.js`, a committed generated
`src/parser.c`, `queries/highlights.scm`, and corpus tests for `source.vsh` / `vsh`/`vash`/`vshm`;
it is pinned by Zed and reused by Helix and Emacs above (and by Neovim via nvim-treesitter).
