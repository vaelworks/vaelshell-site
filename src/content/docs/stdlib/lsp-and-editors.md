---
title: LSP and Editors
description: Run the VaelShell language server and highlighting in every editor integration — VS Code and forks, Fresh, TTT, GNU Nano, Neovim, classic Vim/vi, Zed, JetBrains IDEs, Visual Studio, Helix, Sublime Text, OpenIDEA, Emacs, and the standalone Tree-sitter grammar, including remote one-liner editor installers.
---

`vsh lsp` runs a Language Server Protocol server over stdio using JSON-RPC 2.0
`Content-Length`-framed messages. Editors launch it as a subprocess; it is not a terminal REPL.

The server provides checker diagnostics, completion, hover information, and document symbols.
Diagnostics are published as documents open/change/save; completion includes language keywords,
attributes, standard modules, builtins, and functions in the document.

VaelShell ships fourteen editor packages under `editors/` in the source checkout, covering
`.vsh`, `.vash`, and `.vshm` files (scripts use `.vsh` or `.vash` — `.vash` avoids collisions
with shader files and V scripts — and modules use `.vshm`). Build and install
`vsh` so it is on `PATH` first:

```sh
blood build vaelshell.cli.main -o ./vsh
install -m755 ./vsh ~/.local/bin/vsh
```

GNU Nano is highlighting-only (and the installer's Visual Studio copy is too — the full
VSIX gives `vsh lsp`); the other packages wire up `vsh lsp` (where the editor has an LSP
client, or an optional LSP plugin you add yourself, as with classic Vim).

## Host-app LSP packs (`vsh-host.json`)

Host applications that embed VaelShell — such as `vaelget`, `vaelhearth`, and `vaelflow` —
ship a `vsh-host.json` pack declaring the files they own, the ambient globals they inject
(e.g. `$ctx`), and stub sources for any virtual modules. `vsh lsp` auto-discovers these packs,
so all fourteen editor integrations automatically get diagnostics, completions, and hover for
host files with zero per-editor duplication: embedders never edit an editor plugin; they just
ship (or install) a pack.

Discovery paths, highest precedence first:

- **Workspace-local:** `<workspace>/.vael/lsp-hosts/<app>/vsh-host.json` — overrides any
  user-wide pack with the same `app` name. The workspace root comes from the LSP
  `rootUri`, `rootPath`, or `workspaceFolders[0].uri`, in that order.
- **User-wide:** `$XDG_DATA_HOME/vael/lsp-hosts/<app>/vsh-host.json` (default
  `~/.local/share/vael/lsp-hosts/<app>/vsh-host.json` on Linux/macOS;
  `%LOCALAPPDATA%\vael\lsp-hosts\<app>\vsh-host.json` on Windows).

A minimal pack is just `app`, activation `files` globs, and `globals`:

```json
{
  "app": "vaelget",
  "files": ["vpkg.{vsh,vash}", "vaelenv.{vsh,vash}", ".vaelenv.{vsh,vash}", "scripts/{install,uninstall}.{vsh,vash}"],
  "globals": ["ctx"]
}
```

`files` entries are matched case-insensitively and support brace expansion and wildcards.
`globals` may also be a typed map whose entries carry hover docs and nested `fields`, which
enables `$ctx.<field>` completions and hover docs (and suppresses undefined-variable
diagnostics for the declared names):

```json
{
  "globals": {
    "ctx": {
      "doc": "Vaelget package-build context injected by the host.",
      "fields": {
        "name": { "doc": "Name of the package being built." },
        "version": { "doc": "Version of the package being built." }
      }
    }
  }
}
```

`virtual_modules` maps a module name to one of three stub forms — a relative `.vsh` stub
path (traversal-checked under the pack directory), inline source, or a declarative
`doc`/`functions` description:

```json
{
  "virtual_modules": {
    "vaelget/config": "stubs/config.vsh",
    "vaelget/inline": { "source": "export fn define-config(cfg) {\n  $cfg\n}\n" },
    "vaelget/api": {
      "doc": "Vaelget package-definition API.",
      "functions": [
        { "name": "define-config", "signature": "fn define-config(cfg)", "doc": "Declare a Vaelget package manifest." }
      ]
    }
  }
}
```

## Standalone repos & git submodules

Eight of the editor packages live in standalone `vaelworks/*` repositories and are vendored
into the main checkout as git submodules under `editors/`:

| Standalone repo | In-tree path | What it provides |
| --- | --- | --- |
| [`vaelworks/vaelshell-vscode-plugin`](https://github.com/vaelworks/vaelshell-vscode-plugin) | `editors/vscode` | VS Code, Cursor, Windsurf, and VSCodium language & LSP extension and reusable TextMate grammar (`syntaxes/vaelshell.tmLanguage.json`); bundle reused by JetBrains and Visual Studio |
| [`vaelworks/vaelshell-vs-plugin`](https://github.com/vaelworks/vaelshell-vs-plugin) | `editors/visual-studio` | Visual Studio 2022/2026 (Windows): C# VSIX extension (`ILanguageClient` spawning `vsh lsp`) with the bundled TextMate grammar |
| [`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) | `editors/tree-sitter` | Standalone Tree-sitter grammar (`grammar.js`, committed generated `src/parser.c`, `queries/highlights.scm`, corpus tests), pinned by Zed and reusable from Neovim, Helix, and Emacs |
| [`vaelworks/vaelshell.nvim`](https://github.com/vaelworks/vaelshell.nvim) | `editors/neovim` | Neovim plugin: `ftdetect`, `syntax/vaelshell.vim`, and `ftplugin` starting `vsh lsp` |
| [`vaelworks/zed-vaelshell`](https://github.com/vaelworks/zed-vaelshell) | `editors/zed` | Zed dev extension registering `vaelshell` + `vaelshell-lsp` |
| [`vaelworks/fresh-vaelshell`](https://github.com/vaelworks/fresh-vaelshell) | `editors/fresh` | Fresh language pack: Sublime-syntax grammar, comment/indent rules, and `vsh lsp` (`autoStart`) |
| [`vaelworks/sublime-vaelshell`](https://github.com/vaelworks/sublime-vaelshell) | `editors/sublime` | Sublime Text package (standalone repo): Sublime-syntax grammar at the repo root (`vaelshell.sublime-syntax`, also driving `bat`/`delta`) plus `vsh lsp` via the LSP package |
| [`vaelworks/openidea-vaelshell`](https://github.com/vaelworks/openidea-vaelshell) | `editors/openidea` | OpenIDEA plugin: `.vsh`/`.vash`/`.vshm` language definition, snippets, file templates, and `vsh lsp` (optional `process:vsh` capability) |

Clone with `git clone --recursive` (or run `git submodule update --init` after a plain clone)
to populate the submodules. You can also clone any standalone repo directly and point your
editor at that checkout instead of the in-tree copy. The remaining `editors/*` integrations
(TTT, GNU Nano, classic Vim, JetBrains, Helix, and Emacs) are lightweight
in-tree configs reusing the existing TextMate, Sublime Syntax, and Tree-sitter grammars plus
`vsh lsp`.

## Install everything with one command — locally or remotely

Four equivalent installers live in `editors/` — pick whichever runtime you already have. All
four share the same flags (`--list`, `--help`/`-h`, `<editor>...`, `--all`, `--dry-run`/`-n`,
`--uninstall`, `--force`), never touch shell profiles (`.bashrc`, `.zshrc`, `.profile`, …),
install into XDG / OS-native config paths, and fail cleanly when a required submodule is empty:

```sh
# Bash (macOS/Linux, Git Bash on Windows) — Bash 3.2+
editors/install.sh vscode vim nano fresh neovim

# PowerShell 5.1+ / pwsh 7+ (Windows PowerShell or PowerShell 7)
.\editors\install.ps1 vscode vim nano fresh neovim

# VaelJS (vjs 0.0.0-alpha.28+) — see the permissions note below
vjs editors/install.vjs vscode vim nano fresh neovim

# VaelShell itself — works from any cwd via $SCRIPT_DIR
./vsh --clean editors/install.vsh vscode vim nano fresh neovim
```

### Or install remotely — no checkout needed (piped one-liners)

All four installers also work when fetched/piped remotely: when run from stdin
(`curl … | bash -s -- …`, `curl … | vsh - …`, `irm … | iex`) or as a standalone download
with no sibling `editors/` sources beside the script, they shallow-clone this repository —
`git clone --depth 1 --branch <ref> --recurse-submodules --shallow-submodules` — into a temp
directory, install from the clone's `editors/` tree, and remove the temp directory on exit
(Bash `trap … EXIT`, PowerShell `finally`, VaelJS `finally`, VaelShell `defer`). Requires
`git` on `PATH` and network access. `--list`, `--help`, and `--uninstall` never clone (they
need no sources, so they work offline even when piped). The cloned branch/tag is pinned with
`VSH_REF` (default `dev`; set it to a release tag to pin an exact version):

The one-liners below lead with the short hosted URLs at
`https://vaelshell.com/editors/install.sh`, `https://vaelshell.com/editors/install.ps1`,
`https://vaelshell.com/editors/install.vjs`, and `https://vaelshell.com/editors/install.vsh`;
they mirror `raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.*`
(i.e. `https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.sh` and
siblings), served from the `dev` branch of `vaelworks/vaelshell`:

```sh
# Bash (Linux / macOS) — targets are passed after `bash -s --`
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- --all
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- --dry-run vscode
curl -fsSL https://vaelshell.com/editors/install.sh | bash -s -- --uninstall vscode
# Pin a branch/tag (VSH_REF must be on the bash side of the pipe, or exported first):
curl -fsSL https://vaelshell.com/editors/install.sh | VSH_REF=dev bash -s -- vscode
```

```powershell
# PowerShell (Windows / cross-platform) — `irm | iex` cannot take positional
# arguments, so pass targets via $env:VSH_EDITORS (comma/space separated;
# flags such as --dry-run/--force work there too):
$env:VSH_EDITORS = 'vscode,visual-studio'
irm https://vaelshell.com/editors/install.ps1 | iex
# Pin a branch/tag in the same session:
$env:VSH_REF = 'dev'
# Or download & run, which accepts flags directly:
irm https://vaelshell.com/editors/install.ps1 -OutFile install-editors.ps1
.\install-editors.ps1 vscode visual-studio --dry-run
```

```sh
# VaelJS (vjs) — direct zero-curl one-liner: --allow-remote lets vjs fetch
# and run the script from the https:// URL, and --allow-all grants the
# fs/env/sys/run access it needs (the run grant drives the `git clone`
# bootstrap; see editors/vael.jsonc):
vjs --allow-remote --allow-all https://vaelshell.com/editors/install.vjs vscode neovim vim
VSH_REF=dev vjs --allow-remote --allow-all https://vaelshell.com/editors/install.vjs vscode   # pin a branch/tag
# Fallback (download first, then run the local copy):
curl -fsSL https://vaelshell.com/editors/install.vjs -o /tmp/vsh-install.vjs
vjs --allow-all /tmp/vsh-install.vjs vscode neovim

# VaelShell (vsh):
curl -fsSL https://vaelshell.com/editors/install.vsh -o /tmp/vsh-install.vsh
vsh --clean /tmp/vsh-install.vsh vscode neovim
VSH_REF=dev vsh --clean /tmp/vsh-install.vsh vscode       # pin a branch/tag
# Or piped straight into `vsh -` / `vsh -s` (stdin script execution; args after `--` are the script's):
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh - vscode neovim vim
curl -fsSL https://vaelshell.com/editors/install.vsh | vsh -s -- --dry-run vscode
```

Without `--force`, an already-installed destination is skipped (not overwritten) and
reported. Uninstall removes only what the installer put there — e.g. for Neovim/Vim it
deletes the three `vaelshell.*` files and leaves the rest of your config untouched; for Nano
it never edits `~/.nanorc` (it only prints the one-line `include` reminder). Note that the
`vsh` CLI consumes its own flags before the script sees its arguments (`--dry-run`, `-h`), so
pass the installer's own planning flag after `--`:
`./vsh --clean editors/install.vsh -- --dry-run vscode vim nano`.

## VS Code, Cursor, Windsurf & VSCodium (`editors/vscode`)

The extension works in VS Code and its forks — Cursor, Windsurf, and VSCodium (plus other VS Code
forks that accept VSIX/side-loaded extensions). It lives in the standalone
[`vaelworks/vaelshell-vscode-plugin`](https://github.com/vaelworks/vaelshell-vscode-plugin)
repo, vendored here as the `editors/vscode` submodule. From a checkout of `editors/vscode`, install
dependencies and symlink the extension:

```sh
cd editors/vscode
npm install
ln -s "$(pwd)" ~/.vscode/extensions/vaelshell
```

For Cursor use `~/.cursor/extensions/vaelshell`, for Windsurf
`~/.windsurf/extensions/vaelshell`, and for VSCodium `~/.vscode-oss/extensions/vaelshell`.
To package and install a VSIX instead:

```sh
npm install
npx @vscode/vsce package
code --install-extension vaelshell-0.1.0.vsix
```

| Setting | Default | Purpose |
| --- | --- | --- |
| `vaelshell.lsp.enable` | `true` | Enable or disable the server |
| `vaelshell.lsp.path` | `"vsh"` | Executable path |
| `vaelshell.lsp.args` | `["lsp"]` | Arguments passed to the executable |

## Fresh (`editors/fresh`, sinelaw/fresh)

The Fresh language pack registers the `vaelshell` Sublime-syntax grammar
(`grammars/vaelshell.sublime-syntax`), the `//` comment/indent rules, and `vsh lsp` with
`autoStart: true`:

```sh
mkdir -p ~/.config/fresh/packages
cp -r editors/fresh ~/.config/fresh/packages/vaelshell-fresh
# or, during development:
ln -s "$PWD/editors/fresh" ~/.config/fresh/packages/vaelshell-fresh
```

Restart Fresh and open a `.vsh`/`.vash`/`.vshm` file; the `vsh lsp` server starts automatically. The
manifest entries that matter are `fresh.grammar` → `grammars/vaelshell.sublime-syntax`,
`fresh.language`, and `fresh.lsp` → `{ "command": "vsh", "args": ["lsp"], "autoStart": true }`.

## TTT (`editors/ttt`, eugenioenko/ttt)

TTT reuses a synced copy of the TextMate grammar (`vaelshell.tmLanguage.json`, `scopeName:
"source.vsh"`). Copy or symlink it into TTT's grammars directory:

```sh
cp editors/ttt/vaelshell.tmLanguage.json ~/.config/ttt/grammars/
# or symlink during development:
ln -s "$PWD/editors/ttt/vaelshell.tmLanguage.json" ~/.config/ttt/grammars/vaelshell.tmLanguage.json
```

Then register the `vaelshell-lsp` language server (the server is always `vsh` + `lsp`):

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

(Adapt the exact key names to your TTT version's settings schema if they differ.)

## GNU Nano (`editors/nano`)

Highlighting only — Nano has no LSP client. Copy the syntax file and include it from `~/.nanorc`:

```sh
mkdir -p ~/.nano
cp editors/nano/vaelshell.nanorc ~/.nano/vaelshell.nanorc
printf '%s\n' 'include "~/.nano/vaelshell.nanorc"' >> ~/.nanorc
```

The `vaelshell.nanorc` rules cover `.vsh`/`.vash`/`.vshm` files and `#!/usr/bin/env vsh` shebangs:
keywords, types, attributes, reserved globals, `$vars`, numbers/durations, operators, flags,
strings, heredoc openers, and `//` comments.

## Neovim (`editors/neovim`)

The `editors/neovim` package provides `ftdetect` (`.vsh`/`.vash`/`.vshm` and the `vsh` shebang →
`vaelshell` filetype), a full `syntax/vaelshell.vim`, and an `ftplugin` that sets
`commentstring = "// %s"` with 2-space indent and starts `vsh lsp` via `vim.lsp.start`.
With lazy.nvim, point a spec at your checkout:

```lua
{
  dir = "~/work/vaelshell/editors/neovim", -- or wherever you cloned vaelshell
  ft = { "vaelshell" },
}
```

Or use native packages / copy the three directories into your config:

```sh
mkdir -p ~/.local/share/nvim/site/pack/vaelshell/start
ln -s "$PWD/editors/neovim" ~/.local/share/nvim/site/pack/vaelshell/start/vaelshell
# or: cp -r editors/neovim/ftdetect editors/neovim/syntax editors/neovim/ftplugin ~/.config/nvim/
```

The equivalent inline snippet (built-in LSP client, `module.vshm`/`.git` as project root):

```lua
vim.filetype.add({ extension = { vsh = "vaelshell", vash = "vaelshell", vshm = "vaelshell" } })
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

## Classic Vim / vi (`editors/vim`)

Classic Vim gets pure-Vimscript (no Lua) support from `editors/vim/`: `ftdetect` mapping
`*.vsh`/`*.vash`/`*.vshm` and the `^#!.*\bvsh\b` shebang (written in Vimscript regex as
`^#!.*\<vsh\>`, since `\b` means a literal backspace in Vim) to the `vaelshell` filetype, the
same full `syntax/vaelshell.vim` as Neovim (a verbatim copy — keep the two in sync), and an
`ftplugin` setting `commentstring=// %s` with 2-space indent (`shiftwidth`/`tabstop`/
`softtabstop=2`, `expandtab`) and a clean `b:undo_ftplugin`. Install into `~/.vim/` on
Unix/macOS (`~/vimfiles/` on Windows):

```sh
mkdir -p ~/.vim/ftdetect ~/.vim/syntax ~/.vim/ftplugin
cp editors/vim/ftdetect/vaelshell.vim ~/.vim/ftdetect/
cp editors/vim/syntax/vaelshell.vim    ~/.vim/syntax/
cp editors/vim/ftplugin/vaelshell.vim  ~/.vim/ftplugin/
# or: editors/install.sh vim   (preview first with: editors/install.sh --dry-run vim)
```

Classic Vim has no built-in LSP client (unlike Neovim's `vim.lsp.start`), so the ftplugin
deliberately does not start `vsh lsp`; with an LSP plugin installed, register the server
yourself — yegappan/lsp (`LspAddServer([{ name: 'vaelshell-lsp', filetype: 'vaelshell',
path: 'vsh', args: ['lsp'] }])`) or prabirshrestha/vim-lsp (`lsp#register_server({ 'name':
'vaelshell-lsp', 'filetype': 'vaelshell', 'path': 'vsh', 'args': ['lsp'] })`; see
`editors/vim/README.md` for the full snippets). Strict POSIX `vi`/`nvi`/BusyBox `vi` has no
syntax engine at all — there is nothing to install for it — but on systems where `vi` is a
symlink to Vim (the common case on modern Linux distributions and macOS), `vi` **is** Vim and
the `~/.vim/` install works out of the box.

## Zed (`editors/zed`)

The Zed package is a dev extension (`extension.toml` registering the `vaelshell` language and
the `vaelshell-lsp` server, plus `languages/vaelshell/config.toml` with `vsh`/`vash`/`vshm` suffixes,
the `^#!.*\bvsh\b` shebang pattern, `//` comments, brackets, and autoclose rules). Install it
as a dev extension:

```sh
mkdir -p ~/.local/share/zed/extensions/dev
ln -s "$PWD/editors/zed" ~/.local/share/zed/extensions/dev/vaelshell
```

Then run `zed: install dev extension` (command palette / Extensions panel) and select the
`editors/zed` directory. Wire up `vsh lsp` in Zed `settings.json`
(`~/.config/zed/settings.json`):

```json
{
  "lsp": {
    "vaelshell-lsp": {
      "binary": { "path": "vsh", "arguments": ["lsp"] }
    }
  },
  "languages": {
    "vaelshell": { "language_servers": ["vaelshell-lsp"] }
  }
}
```

On Zed versions with the older `language_servers` settings shape, use
`{ "language_servers": { "vaelshell-lsp": { "command": "vsh", "args": ["lsp"] } } }` instead.

## JetBrains IDEs (`editors/jetbrains`)

Works in IntelliJ IDEA, Rider, WebStorm, CLion, GoLand, RustRover, and PyCharm — the steps
are identical in each; only the IDE name and some settings labels differ by version. No
JetBrains-specific grammar or server is needed:

- **Highlighting** comes from the IDE's built-in **TextMate Bundles** plugin, pointed at
  `editors/vscode/` (the folder containing `package.json` — not the `syntaxes/` folder and
  not the grammar file itself): **Settings/Preferences → Editor → TextMate Bundles → `+`**.
  That bundle's `package.json` already declares the `vaelshell` language (`.vsh`/`.vash`/`.vshm`,
  `firstLine: "^#!.*\\bvsh\\b"`) and its grammar at
  `syntaxes/vaelshell.tmLanguage.json` (`scopeName: "source.vsh"`), so JetBrains reads it
  directly.
- **LSP** comes from the **LSP4IJ** plugin (by Red Hat, from the Marketplace): register a
  generic language server named e.g. `vaelshell-lsp` with command `vsh lsp` (or the absolute
  path to `vsh`/`vsh.exe` plus the `lsp` argument if `vsh` is not on the IDE's `PATH`),
  working directory `$ProjectFileDir$`, and file-extension mappings `vsh`, `vash`, and `vshm`.

`vsh lsp` then provides diagnostics, completions, hover, and document symbols for
`.vsh`/`.vash`/`.vshm` files.

## Visual Studio (`editors/visual-studio`)

Visual Studio 2022/2026 (Windows) support lives in the standalone
[`vaelworks/vaelshell-vs-plugin`](https://github.com/vaelworks/vaelshell-vs-plugin) repo,
vendored here as the `editors/visual-studio` submodule: a C# VSIX extension
(`ILanguageClient` spawning `vsh lsp`, or `%VSH_LSP_PATH%` when set) with the bundled
TextMate grammar (`Grammars/vaelshell.tmLanguage.json` + `language-configuration.json`) —
the full VSIX gives `vsh lsp`. There is also a zero-build, highlighting-only fallback through
Visual Studio's native TextMate support, reusing the VS Code bundle (no separate grammar is
maintained): copy `editors/vscode/` into `%USERPROFILE%\.vs\Extensions\vaelshell\` and
restart Visual Studio (this is the copy the cross-platform installer makes):

```powershell
$dest = "$env:USERPROFILE\.vs\Extensions\vaelshell"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Recurse -Force .\editors\vscode\* $dest
```

Equivalent one-liners exist for cmd (`xcopy /E /Y /I editors\vscode\* ...`) and for `vsh`
itself (`cp-all("editors/vscode", "$host.HOME/.vs/Extensions/vaelshell")` after
`import std/fs`). Highlighting comes from that bundle's `package.json` (`vaelshell`
language, `.vsh`/`.vash`/`.vshm` extensions, `firstLine: "^#!.*\\bvsh\\b"`, grammar
`syntaxes/vaelshell.tmLanguage.json`, scope `source.vsh`). The TextMate-only copy is
highlighting only: Visual Studio's native TextMate support does not start `vsh lsp` (use
the VSIX for LSP). To update, re-run the
copy and restart; to remove, delete `%USERPROFILE%\.vs\Extensions\vaelshell\` and restart.

## Helix (`editors/helix`)

Helix gets Tree-sitter highlighting and LSP from a ready-to-merge `languages.toml`
(`editors/helix/languages.toml`): append it to `~/.config/helix/languages.toml` (merge by
hand if you already have `vaelshell` entries), then fetch and build the grammar and install
the highlight queries:

```sh
mkdir -p ~/.config/helix
cat editors/helix/languages.toml >> ~/.config/helix/languages.toml
hx --grammar fetch && hx --grammar build
mkdir -p ~/.config/helix/runtime/queries/vaelshell
cp editors/tree-sitter/queries/highlights.scm ~/.config/helix/runtime/queries/vaelshell/highlights.scm
```

The merged entries register the `vaelshell-lsp` server (`vsh lsp`), the `vaelshell`
language (`vsh`/`vash`/`vshm` file-types, `vsh` shebang, `//` comment-token, grammar `vaelshell`),
and the `vaelshell` grammar pinned to
[`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) at
rev `3860f06c699d2eafa66b967ecfacea210a6c7c4a`. To move to a newer grammar rev, bump `rev`,
re-run `hx --grammar fetch && hx --grammar build`, and re-copy `highlights.scm`.

## Sublime Text, `bat` & `delta` (`editors/sublime`)

Sublime Text support lives in the standalone
[`vaelworks/sublime-vaelshell`](https://github.com/vaelworks/sublime-vaelshell) repo,
vendored here as the `editors/sublime` submodule (the syntax file sits at that repo's root,
ready for Sublime Package Control). It reuses the Sublime-syntax grammar at
`editors/sublime/vaelshell.sublime-syntax` (a verbatim copy of
`editors/fresh/grammars/vaelshell.sublime-syntax`; `file_extensions: [vsh, vash, vshm]`,
`scope: source.vsh`). Copy it into `Packages/User/` (via **Preferences → Browse
Packages…**) — or clone the standalone repo and copy from there — e.g. on Linux:

```sh
cp editors/sublime/vaelshell.sublime-syntax \
  ~/.config/sublime-text/Packages/User/
```

For LSP, install the **LSP** package from Package Control and add under
**Preferences → Package Settings → LSP → Settings**:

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
`delta`): copy it into `$(bat --config-dir)/syntaxes/`, run `bat cache --build`, and verify
with `bat --language=VaelShell demo.vsh`.

## OpenIDEA (`editors/openidea`)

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

## Emacs 29+ (`editors/emacs`)

Emacs 29.1+ (built with Tree-sitter support) gets a `treesit`-based major mode,
`editors/emacs/vaelshell-ts-mode.el`, with optional LSP via the built-in `eglot` client.
Copy or symlink it onto your `load-path` and load it:

```sh
mkdir -p ~/.config/emacs/lisp
cp editors/emacs/vaelshell-ts-mode.el ~/.config/emacs/lisp/
```

```elisp
(add-to-list 'load-path "~/.config/emacs/lisp")
(require 'vaelshell-ts-mode)
```

Opening a `.vsh`/`.vash`/`.vshm` file (or an extensionless `#!/usr/bin/env vsh` script, via
`interpreter-mode-alist`) activates `vaelshell-ts-mode` (`//` line comments and
`/* ... */` block comments). The mode registers the `vaelshell` grammar source in
`treesit-language-source-alist` —
`("https://github.com/vaelworks/tree-sitter-vaelshell" "3860f06c699d2eafa66b967ecfacea210a6c7c4a")`,
the same rev as the Helix pin — installable with
`M-x treesit-install-language-grammar RET vaelshell RET`. Until the grammar is installed,
the mode falls back to a small regexp font-lock table. Loading the file also teaches
`eglot` to start `("vsh" "lsp")` for the mode (once `eglot` is loaded); enable it per-buffer
with:

```elisp
(require 'eglot)
(add-hook 'vaelshell-ts-mode-hook #'eglot-ensure)
```

## Tree-sitter grammar

The standalone Tree-sitter grammar
([`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell),
`editors/tree-sitter`) covers `source.vsh` / `vsh`/`vash`/`vshm` file types with `grammar.js`, a
committed generated `src/parser.c` (so editors can compile it directly without the
`tree-sitter` CLI or Node), `queries/highlights.scm`, and corpus tests. It is pinned by
Zed and reusable from Neovim (nvim-treesitter), Helix, and Emacs (`treesit`). The reusable
TextMate grammar is `editors/vscode/syntaxes/vaelshell.tmLanguage.json`, with scope name
`source.vsh` — including heredocs (`<<EOF`, `<<'EOF'`, `<<"EOF"`, `<<-EOF`), module paths
(`std/…`, `win/…`, `linux/…`, `darwin/…`), `$IS_INTERACTIVE`, and the `@tab` attributes; it also
works with Sublime Text, Shiki, TextMate, Bat, and other TextMate-compatible highlighters. A
copy of this grammar also ships with this site as its syntax asset.
