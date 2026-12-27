---
title: History and Prompts
description: Interactive input, persistent history, prompts, and terminal editing.
---

The REPL owns interactive input, prompt state, and persistent command history. Piped stdin follows
a deterministic cooked-line path rather than terminal editing.

## Interactive builtins

`readline` reads a line; `history` exposes submitted commands. `prompt-string` displays a text
prompt and returns entered text, `prompt-choice` presents a choice prompt, and `prompt-secret`
reads secret input without displaying its contents. Use these from interactive functions rather
than assuming a terminal is attached.

```vsh
let name = prompt-string "Name: "
let answer = prompt-choice "Continue?" ["yes", "no"]
```

## Startup and multiline input

The interactive REPL loads eligible startup files once, then loads persistent history from
`$host.HISTORY_FILE`. See [Profiles and .vshrc](profiles-and-vshrc) for lookup rules.

Input is buffered until delimiters and quotes balance. An open `{`, `[`, or `(`, an unclosed
single/double/backtick quote, a trailing backslash, or an unterminated heredoc (`<<EOF` with no
closing `EOF` line yet) requests another physical line using the `... ` continuation prompt.
`//` comments are skipped while checking completion. Only the complete buffer is evaluated.
Cursor movement, backspace, and redraw step by UTF-8 codepoint boundaries.

Every non-empty submitted command is appended to `$host.HISTORY_FILE`; parent directories are
created when needed. History I/O errors are ignored so they do not stop the REPL.

## TTY editing versus cooked input

When stdin is a terminal, the REPL uses raw no-echo line editing. Before command evaluation and on
exit, EOF, or Ctrl-C, it restores terminal settings saved through `stty`. Supported controls:

| Key | Action |
| --- | --- |
| Tab | Complete; one match inserts, multiple matches insert common prefix and list candidates |
| Up / Down | Move through in-memory command history |
| Left / Right | Move the cursor |
| Backspace | Delete before the cursor |
| Ctrl-A / Ctrl-E | Move to line start / end |
| Ctrl-C | Cancel the current line |
| Ctrl-D | Exit when the line is empty |
| Ctrl-R | Reverse incremental history search (current buffer is the query; repeated presses walk to older matches) |

Piped or captured stdin uses cooked line input and does not perform raw editing. If raw mode cannot
be entered (for example, `stty` is unavailable), the REPL falls back to cooked input. This keeps
non-interactive sessions predictable and avoids leaving the terminal modified.

Set the writable `$host.prompt` field to change the prompt:

```vsh
$host.prompt = "project> "
```
