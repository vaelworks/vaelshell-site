---
title: Editor Setup and LSP
description: Connect VS Code-family editors, Neovim, Helix, and Zed to vsh lsp and reuse the TextMate grammar.
---

# Configure editor support

The language server is the `vsh lsp` stdio process. Make sure the `vsh`
executable is on the editor's `PATH` (or configure its absolute path), then
associate `.vsh` and `.vshm` files with the VaelShell language.

## 1. Verify the server executable

Build VaelShell using the source repository's documented build command, then
check that the executable can be found:

```sh
vsh --help
vsh lsp
```

`vsh lsp` waits for LSP JSON-RPC messages on stdin/stdout. Do not launch it as
an ordinary interactive terminal command and expect a prompt; editor clients
own the protocol connection.

## 2. Install the VS Code extension

The bundled extension provides the language configuration, TextMate grammar,
and LSP client. From the VaelShell source checkout:

```sh
cd editors/vscode
npm install
ln -s "$(pwd)" ~/.vscode/extensions/vaelshell
```

For Cursor, use `~/.cursor/extensions/vaelshell`; for Windsurf, use
`~/.windsurf/extensions/vaelshell`. Restart or reload the editor after adding
the symlink.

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

`vaelshell.lsp.enable` defaults to `true`, `vaelshell.lsp.path` to `"vsh"`,
and `vaelshell.lsp.args` to `["lsp"]`.

## 3. Configure Neovim

Add filetype detection and start the built-in LSP client for VaelShell buffers:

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

## 4. Configure Helix

Add the following to `~/.config/helix/languages.toml`:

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

Restart Helix and open a `.vsh` file. Set `command` to an absolute executable
path if Helix does not inherit the required `PATH`.

## 5. Configure Zed

In Zed, add a custom language-server entry that launches `vsh` with `lsp`, then
associate `.vsh` and `.vshm` with that server. The editor can also bundle the
grammar from `editors/vscode/syntaxes/vaelshell.tmLanguage.json` in a Zed
extension. The server command is `vsh lsp`; no TCP port is used.

## 6. Reuse the TextMate grammar

`editors/vscode/syntaxes/vaelshell.tmLanguage.json` is a standard JSON TextMate
grammar with scope name `source.vsh`. Reuse it with TextMate-compatible
highlighters such as Shiki and Bat; grammar integration is separate from LSP
diagnostics and completion.

For example, configure Shiki with that grammar as a TextMate language, or point
Bat at a custom syntaxes directory and map the `vsh` extension to `source.vsh`.
Keep the grammar file in sync with the VaelShell source checkout when updating
the language syntax. The current grammar highlights `@tab` parameter-completion
attributes and the `defer` keyword (alongside `@help`/`@example`/`@alias`/`@index`/`@in`/`@desc`).
