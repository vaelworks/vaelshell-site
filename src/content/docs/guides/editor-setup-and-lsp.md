---
title: Editor Setup and LSP
description: Connect VS Code and forks, Fresh, TTT, GNU Nano, Neovim, Zed, JetBrains IDEs, Visual Studio, Helix, Sublime Text, and Emacs to vsh lsp — including the standalone Tree-sitter, Sublime-syntax, and TextMate grammars.
---

# Configure editor support

The language server is the `vsh lsp` stdio process. VaelShell ships twelve editor packages
under `editors/` in the source checkout: VS Code and forks, Fresh, TTT, GNU Nano, Neovim, Zed,
JetBrains IDEs, Visual Studio, Helix, Sublime Text, and Emacs (plus the standalone Tree-sitter
grammar they reuse). Make sure the `vsh` executable is on the editor's `PATH` (or configure its
absolute path), then associate `.vsh` and `.vshm` files with the VaelShell language. GNU Nano
and Visual Studio are highlighting-only; the other packages also wire up `vsh lsp`.

Four packages live in standalone `vaelworks/*` repos, vendored into the main checkout as git
submodules:

| Standalone repo | In-tree path | What it provides |
| --- | --- | --- |
| [`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) | `editors/tree-sitter` | Tree-sitter grammar (`grammar.js`, committed `src/parser.c`, `queries/highlights.scm`) pinned by Zed and reusable from Neovim, Helix, and Emacs |
| [`vaelworks/vaelshell.nvim`](https://github.com/vaelworks/vaelshell.nvim) | `editors/neovim` | Neovim plugin (`ftdetect`, syntax, `ftplugin` starting `vsh lsp`) |
| [`vaelworks/zed-vaelshell`](https://github.com/vaelworks/zed-vaelshell) | `editors/zed` | Zed dev extension registering `vaelshell` + `vaelshell-lsp` |
| [`vaelworks/fresh-vaelshell`](https://github.com/vaelworks/fresh-vaelshell) | `editors/fresh` | Fresh language pack (Sublime-syntax grammar, `vsh lsp` with `autoStart`) |

Clone with `git clone --recursive` (or run `git submodule update --init` after a plain clone)
to populate the submodules — or clone a standalone repo directly and point your editor at that
checkout instead. The remaining `editors/*` integrations are lightweight in-tree configs
reusing the existing TextMate, Sublime Syntax, and Tree-sitter grammars plus `vsh lsp`.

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
works in VS Code and its forks — Cursor, Windsurf, and VSCodium. From the VaelShell source
checkout:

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

Restart Fresh and open a `.vsh` or `.vshm` file (or a file starting with
`#!/usr/bin/env vsh`); the server starts automatically. The manifest entries that matter are
`fresh.grammar` → `grammars/vaelshell.sublime-syntax`, `fresh.language`, and `fresh.lsp` →
`{ "command": "vsh", "args": ["lsp"], "autoStart": true }`.

## 4. TTT (`editors/ttt`, eugenioenko/ttt)

TTT reuses a synced copy of the TextMate grammar (`vaelshell.tmLanguage.json`,
`scopeName: "source.vsh"`, `fileTypes: ["vsh", "vshm"]`). Copy or symlink it into TTT's
grammars directory:

```sh
cp editors/ttt/vaelshell.tmLanguage.json ~/.config/ttt/grammars/
# or symlink during development:
ln -s "$PWD/editors/ttt/vaelshell.tmLanguage.json" ~/.config/ttt/grammars/vaelshell.tmLanguage.json
```

Or reference it by path in TTT's language/grammar registration (`"language": "vaelshell"`,
`"scopeName": "source.vsh"`, `"extensions": ["vsh", "vshm"]`). Then register the language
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
and open a `.vsh` file to verify highlighting, diagnostics, completion, hover, and symbols.

## 5. GNU Nano (`editors/nano`)

Highlighting only (Nano has no LSP client). Copy `vaelshell.nanorc` and include it from
`~/.nanorc`:

```sh
mkdir -p ~/.nano
cp editors/nano/vaelshell.nanorc ~/.nano/vaelshell.nanorc
printf '%s\n' 'include "~/.nano/vaelshell.nanorc"' >> ~/.nanorc
```

The syntax covers `.vsh`/`.vshm` files and `#!/usr/bin/env vsh` shebangs: keywords, types,
attributes (`@help`, `@example`, `@alias`, `@index`, `@in`, `@desc`, `@tab`), reserved globals,
`$vars`, numbers/durations, operators, flags, strings, heredoc openers, and comments. Then
open a script with `nano script.vsh`.

## 6. Neovim (`editors/neovim`)

The package provides `ftdetect/vaelshell.lua` (`.vsh`/`.vshm` and the `vsh` shebang →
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

## 7. Zed (`editors/zed`)

The package is a Zed dev extension: `extension.toml` registers the `vaelshell` language and
the `vaelshell-lsp` server, and `languages/vaelshell/config.toml` declares the `vsh`/`vshm`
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
Either way the server started is `vsh lsp` (no TCP port); restart Zed and open a `.vsh` file
to verify.

## 8. JetBrains IDEs (`editors/jetbrains`)

For IntelliJ IDEA, Rider, WebStorm, CLion, GoLand, RustRover, and PyCharm (identical steps in
each; only the IDE name and some settings labels differ):

1. **Highlighting — built-in TextMate Bundles.** Enable the TextMate Bundles plugin if needed
   (**Settings/Preferences → Plugins → Installed → TextMate Bundles**), then
   **Settings/Preferences → Editor → TextMate Bundles → `+`/Add…** and select the
   `editors/vscode/` directory (the folder containing `package.json`, not `syntaxes/` and not
   the grammar file). **Apply/OK** and restart (or reopen the file). That bundle's
   `package.json` already declares the `vaelshell` language (`.vsh`/`.vshm`,
   `firstLine: "^#!.*\\bvsh\\b"`) and grammar `syntaxes/vaelshell.tmLanguage.json`
   (`scopeName: "source.vsh"`).
2. **LSP — LSP4IJ.** Install **LSP4IJ** (by Red Hat) from the Marketplace, then register a
   generic language server under **Settings/Preferences → Languages & Frameworks → Language
   Servers → `+`**: name it e.g. `vaelshell-lsp`, set the command to `vsh lsp` (or the
   absolute path to `vsh`/`vsh.exe` plus `lsp` if `vsh` is not on the IDE's `PATH`), leave
   the working directory at `$ProjectFileDir$`, and add the file-extension mappings `vsh`
   and `vshm`. Open a `.vsh` file to verify diagnostics, completions, hover, and symbols.

## 9. Visual Studio 2022/2026 (`editors/visual-studio`)

Highlighting only, via Visual Studio's native TextMate grammar support reusing the VS Code
bundle. From the repo root on Windows, copy `editors/vscode/` into
`%USERPROFILE%\.vs\Extensions\vaelshell\` and restart Visual Studio — for example in
PowerShell:

```powershell
$dest = "$env:USERPROFILE\.vs\Extensions\vaelshell"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Recurse -Force .\editors\vscode\* $dest
```

Equivalent one-liners: in cmd, `xcopy /E /Y /I editors\vscode\* %USERPROFILE%\.vs\Extensions\vaelshell\`;
in `vsh`, `cp-all("editors/vscode", "$host.HOME/.vs/Extensions/vaelshell")` after
`import std/fs`. Highlighting then comes from the bundle's `package.json` (`vaelshell`
language, `.vsh`/`.vshm`, `firstLine: "^#!.*\\bvsh\\b"`, grammar
`syntaxes/vaelshell.tmLanguage.json`, scope `source.vsh`). Visual Studio's native TextMate
support does not start `vsh lsp` — use VS Code or another editor for diagnostics/completion.
To update, re-run the copy and restart; to remove, delete
`%USERPROFILE%\.vs\Extensions\vaelshell\` and restart.

## 10. Helix (`editors/helix`)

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
file-types = ["vsh", "vshm"]
shebangs = ["vsh"]
comment-token = "//"
grammar = "vaelshell"
language-servers = ["vaelshell-lsp"]

[[grammar]]
name = "vaelshell"
source = { git = "https://github.com/vaelworks/tree-sitter-vaelshell", rev = "3860f06c699d2eafa66b967ecfacea210a6c7c4a" }
```

Restart Helix and open a `.vsh`/`.vshm` file to verify; `vsh lsp` then provides diagnostics,
completions, hover, and document symbols. To move to a newer grammar rev, bump `rev`,
re-run `hx --grammar fetch && hx --grammar build`, and re-copy `highlights.scm`.

## 11. Sublime Text, `bat` & `delta` (`editors/sublime`)

Copy `editors/sublime/vaelshell.sublime-syntax` (a verbatim copy of
`editors/fresh/grammars/vaelshell.sublime-syntax`; `file_extensions: [vsh, vshm]`,
`scope: source.vsh`) into `Packages/User/` — via **Preferences → Browse Packages…** — e.g.
on Linux:

```sh
cp editors/sublime/vaelshell.sublime-syntax \
  ~/.config/sublime-text/Packages/User/
```

Restart Sublime Text (or reopen the file) and open a `.vsh`/`.vshm` file. For LSP, install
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

## 12. Emacs 29+ (`editors/emacs`)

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

Opening a `.vsh`/`.vshm` file (or an extensionless `#!/usr/bin/env vsh` script, via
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
`src/parser.c`, `queries/highlights.scm`, and corpus tests for `source.vsh` / `vsh`/`vshm`;
it is pinned by Zed and reused by Helix and Emacs above (and by Neovim via nvim-treesitter).
