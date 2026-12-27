---
title: LSP and Editors
description: Run the VaelShell language server and highlighting in all six editor integrations — VS Code and forks, Fresh, TTT, GNU Nano, Neovim, and Zed.
---

`vsh lsp` runs a Language Server Protocol server over stdio using JSON-RPC 2.0
`Content-Length`-framed messages. Editors launch it as a subprocess; it is not a terminal REPL.

The server provides checker diagnostics, completion, hover information, and document symbols.
Diagnostics are published as documents open/change/save; completion includes language keywords,
attributes, standard modules, builtins, and functions in the document.

VaelShell ships six editor packages under `editors/` in the source checkout. Build and install
`vsh` so it is on `PATH` first:

```sh
blood build vaelshell.cli.main -o ./vsh
install -m755 ./vsh ~/.local/bin/vsh
```

GNU Nano is highlighting-only (it has no LSP client); the other five packages wire up `vsh lsp`.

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

## Helix and the TextMate grammar

Helix is not one of the six packages but works with a manual entry in
`~/.config/helix/languages.toml` (`[language-server.vaelshell-lsp]` with `command = "vsh"`,
`args = ["lsp"]`, and a `[[language]]` entry named `vaelshell`, scope `source.vsh`).

The reusable grammar is `editors/vscode/syntaxes/vaelshell.tmLanguage.json`, with scope name
`source.vsh` — including heredocs (`<<EOF`, `<<'EOF'`, `<<"EOF"`, `<<-EOF`), module paths
(`std/…`, `win/…`, `linux/…`, `darwin/…`), `$IS_INTERACTIVE`, and the `@tab` attributes; it also
works with Sublime Text, Shiki, TextMate, Bat, and other TextMate-compatible highlighters. A
copy of this grammar also ships with this site as its syntax asset.
