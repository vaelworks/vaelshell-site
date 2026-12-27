---
title: LSP and Editors
description: Run the VaelShell language server in VS Code, Neovim, Helix, and Zed.
---

`vsh lsp` runs a Language Server Protocol server over stdio using JSON-RPC 2.0
`Content-Length`-framed messages. Editors launch it as a subprocess; it is not a terminal REPL.

The server provides checker diagnostics, completion, hover information, and document symbols.
Diagnostics are published as documents open/change/save; completion includes language keywords,
attributes, standard modules, builtins, and functions in the document.

## VS Code, Cursor, and Windsurf

Build/install `vsh` and ensure it is on `PATH`, or configure the extension with the binary's full
path. From a checkout of `editors/vscode`, install dependencies and symlink the extension:

```sh
cd editors/vscode
npm install
ln -s "$(pwd)" ~/.vscode/extensions/vaelshell
```

For Cursor and Windsurf, use `~/.cursor/extensions/vaelshell` and
`~/.windsurf/extensions/vaelshell`. To package and install a VSIX:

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

## Neovim

Register `.vsh` and `.vshm` filetypes and start the server on those buffers:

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

## Helix

Add a language server and language definition to `languages.toml`:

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

## Zed and TextMate grammar

Configure a custom Zed language server to run `vsh lsp` for `.vsh` and `.vshm`, or bundle the
TextMate grammar in a Zed extension. The reusable grammar is
`editors/vscode/syntaxes/vaelshell.tmLanguage.json`, with scope name `source.vsh` (including `@tab` attributes and `defer`); it also works
with Sublime Text, Shiki, TextMate, Bat, and other TextMate-compatible highlighters.
