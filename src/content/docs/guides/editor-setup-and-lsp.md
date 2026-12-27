---
title: Editor Setup and LSP
description: Connect VS Code and forks, Fresh, TTT, GNU Nano, Neovim, and Zed to vsh lsp and reuse the TextMate grammar.
---

# Configure editor support

The language server is the `vsh lsp` stdio process. VaelShell ships six editor packages under
`editors/` in the source checkout: VS Code and forks, Fresh, TTT, GNU Nano, Neovim, and Zed.
Make sure the `vsh` executable is on the editor's `PATH` (or configure its absolute path), then
associate `.vsh` and `.vshm` files with the VaelShell language. GNU Nano is highlighting-only;
the other five packages also wire up `vsh lsp`.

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

## Helix and the TextMate grammar

Helix has no dedicated package but works with a manual entry in
`~/.config/helix/languages.toml`:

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
language-servers = ["vaelshell-lsp"]
```

`editors/vscode/syntaxes/vaelshell.tmLanguage.json` is a standard JSON TextMate grammar with
scope name `source.vsh`, also reused by the TTT package and by TextMate-compatible highlighters
such as Shiki and Bat; grammar integration is separate from LSP diagnostics and completion.
The current grammar highlights heredocs (`<<EOF`, `<<'EOF'`, `<<"EOF"`, `<<-EOF`), module paths
(`std/…`, `win/…`, `linux/…`, `darwin/…`), `$IS_INTERACTIVE`, the `@tab` parameter-completion
attributes, and the `defer` keyword (alongside
`@help`/`@example`/`@alias`/`@index`/`@in`/`@desc`). Keep the grammar file in sync with the
VaelShell source checkout when updating the language syntax.
