---
title: LSP and Editors
description: Run the VaelShell language server and highlighting in every editor integration — VS Code and forks, Fresh, TTT, GNU Nano, Neovim, Zed, JetBrains IDEs, Visual Studio, Helix, Sublime Text, Emacs, and the standalone Tree-sitter grammar.
---

`vsh lsp` runs a Language Server Protocol server over stdio using JSON-RPC 2.0
`Content-Length`-framed messages. Editors launch it as a subprocess; it is not a terminal REPL.

The server provides checker diagnostics, completion, hover information, and document symbols.
Diagnostics are published as documents open/change/save; completion includes language keywords,
attributes, standard modules, builtins, and functions in the document.

VaelShell ships twelve editor packages under `editors/` in the source checkout. Build and install
`vsh` so it is on `PATH` first:

```sh
blood build vaelshell.cli.main -o ./vsh
install -m755 ./vsh ~/.local/bin/vsh
```

GNU Nano and Visual Studio are highlighting-only; the other packages wire up `vsh lsp`
(where the editor has an LSP client).

## Standalone repos & git submodules

Four of the editor packages live in standalone `vaelworks/*` repositories and are vendored
into the main checkout as git submodules under `editors/`:

| Standalone repo | In-tree path | What it provides |
| --- | --- | --- |
| [`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) | `editors/tree-sitter` | Standalone Tree-sitter grammar (`grammar.js`, committed generated `src/parser.c`, `queries/highlights.scm`, corpus tests), pinned by Zed and reusable from Neovim, Helix, and Emacs |
| [`vaelworks/vaelshell.nvim`](https://github.com/vaelworks/vaelshell.nvim) | `editors/neovim` | Neovim plugin: `ftdetect`, `syntax/vaelshell.vim`, and `ftplugin` starting `vsh lsp` |
| [`vaelworks/zed-vaelshell`](https://github.com/vaelworks/zed-vaelshell) | `editors/zed` | Zed dev extension registering `vaelshell` + `vaelshell-lsp` |
| [`vaelworks/fresh-vaelshell`](https://github.com/vaelworks/fresh-vaelshell) | `editors/fresh` | Fresh language pack: Sublime-syntax grammar, comment/indent rules, and `vsh lsp` (`autoStart`) |

Clone with `git clone --recursive` (or run `git submodule update --init` after a plain clone)
to populate the submodules. You can also clone any standalone repo directly and point your
editor at that checkout instead of the in-tree copy. The remaining `editors/*` integrations
(VS Code, TTT, GNU Nano, JetBrains, Visual Studio, Helix, Sublime, and Emacs) are lightweight
in-tree configs reusing the existing TextMate, Sublime Syntax, and Tree-sitter grammars plus
`vsh lsp`.

## VS Code, Cursor, Windsurf & VSCodium (`editors/vscode`)

The extension works in VS Code and its forks — Cursor, Windsurf, and VSCodium (plus other VS Code
forks that accept VSIX/side-loaded extensions). From a checkout of `editors/vscode`, install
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

Restart Fresh and open a `.vsh`/`.vshm` file; the `vsh lsp` server starts automatically. The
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

The `vaelshell.nanorc` rules cover `.vsh`/`.vshm` files and `#!/usr/bin/env vsh` shebangs:
keywords, types, attributes, reserved globals, `$vars`, numbers/durations, operators, flags,
strings, heredoc openers, and `//` comments.

## Neovim (`editors/neovim`)

The `editors/neovim` package provides `ftdetect` (`.vsh`/`.vshm` and the `vsh` shebang →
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
vim.filetype.add({ extension = { vsh = "vaelshell", vshm = "vaelshell" } })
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

## Zed (`editors/zed`)

The Zed package is a dev extension (`extension.toml` registering the `vaelshell` language and
the `vaelshell-lsp` server, plus `languages/vaelshell/config.toml` with `vsh`/`vshm` suffixes,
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
  That bundle's `package.json` already declares the `vaelshell` language (`.vsh`/`.vshm`,
  `firstLine: "^#!.*\\bvsh\\b"`) and its grammar at
  `syntaxes/vaelshell.tmLanguage.json` (`scopeName: "source.vsh"`), so JetBrains reads it
  directly.
- **LSP** comes from the **LSP4IJ** plugin (by Red Hat, from the Marketplace): register a
  generic language server named e.g. `vaelshell-lsp` with command `vsh lsp` (or the absolute
  path to `vsh`/`vsh.exe` plus the `lsp` argument if `vsh` is not on the IDE's `PATH`),
  working directory `$ProjectFileDir$`, and file-extension mappings `vsh` and `vshm`.

`vsh lsp` then provides diagnostics, completions, hover, and document symbols for
`.vsh`/`.vshm` files.

## Visual Studio (`editors/visual-studio`)

Visual Studio 2022/2026 on Windows gets syntax highlighting through its native TextMate
grammar support, reusing the VS Code bundle — no separate grammar is maintained. Copy
`editors/vscode/` into `%USERPROFILE%\.vs\Extensions\vaelshell\` and restart Visual Studio:

```powershell
$dest = "$env:USERPROFILE\.vs\Extensions\vaelshell"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item -Recurse -Force .\editors\vscode\* $dest
```

Equivalent one-liners exist for cmd (`xcopy /E /Y /I editors\vscode\* ...`) and for `vsh`
itself (`cp-all("editors/vscode", "$host.HOME/.vs/Extensions/vaelshell")` after
`import std/fs`). Highlighting comes from that bundle's `package.json` (`vaelshell`
language, `.vsh`/`.vshm` extensions, `firstLine: "^#!.*\\bvsh\\b"`, grammar
`syntaxes/vaelshell.tmLanguage.json`, scope `source.vsh`). This is highlighting only:
Visual Studio's native TextMate support does not start `vsh lsp`. To update, re-run the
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
language (`vsh`/`vshm` file-types, `vsh` shebang, `//` comment-token, grammar `vaelshell`),
and the `vaelshell` grammar pinned to
[`vaelworks/tree-sitter-vaelshell`](https://github.com/vaelworks/tree-sitter-vaelshell) at
rev `3860f06c699d2eafa66b967ecfacea210a6c7c4a`. To move to a newer grammar rev, bump `rev`,
re-run `hx --grammar fetch && hx --grammar build`, and re-copy `highlights.scm`.

## Sublime Text, `bat` & `delta` (`editors/sublime`)

Sublime Text reuses the Sublime-syntax grammar at
`editors/sublime/vaelshell.sublime-syntax` (a verbatim copy of
`editors/fresh/grammars/vaelshell.sublime-syntax`; `file_extensions: [vsh, vshm]`,
`scope: source.vsh`). Copy it into `Packages/User/` (via **Preferences → Browse
Packages…**), e.g. on Linux:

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

Opening a `.vsh`/`.vshm` file (or an extensionless `#!/usr/bin/env vsh` script, via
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
`editors/tree-sitter`) covers `source.vsh` / `vsh`/`vshm` file types with `grammar.js`, a
committed generated `src/parser.c` (so editors can compile it directly without the
`tree-sitter` CLI or Node), `queries/highlights.scm`, and corpus tests. It is pinned by
Zed and reusable from Neovim (nvim-treesitter), Helix, and Emacs (`treesit`). The reusable
TextMate grammar is `editors/vscode/syntaxes/vaelshell.tmLanguage.json`, with scope name
`source.vsh` — including heredocs (`<<EOF`, `<<'EOF'`, `<<"EOF"`, `<<-EOF`), module paths
(`std/…`, `win/…`, `linux/…`, `darwin/…`), `$IS_INTERACTIVE`, and the `@tab` attributes; it also
works with Sublime Text, Shiki, TextMate, Bat, and other TextMate-compatible highlighters. A
copy of this grammar also ships with this site as its syntax asset.
