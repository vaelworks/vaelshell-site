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

Every non-empty submitted command is appended to `$host.HISTORY_FILE` as one compact JSONL
line — `{"cmd":…,"cwd":…,"exit_code":…,"duration_ms":…}` — recording the working directory,
exit code, and duration when execution finishes; parent directories are created when needed and
history I/O errors are ignored so they do not stop the REPL. Embedded newlines in multi-line
commands are escaped in the JSON and restored on load, so multi-line entries stay on a single
record line. Loading is backwards compatible: lines not starting with `{` are legacy plain-text
entries (empty `cwd`, exit code 0).

The `history` builtin exposes the structured entries and accepts filters (command-style flags):

| Form | Effect |
| --- | --- |
| `history --cwd` | Keep only entries recorded in the current working directory |
| `history --ok` | Keep only entries with exit code 0 |
| `history --as-records` | Return `list[record]` values `{ cmd, cwd, exit_code, duration_ms }` instead of plain strings |

Call-style/named equivalents work too, and the flags combine.

## TTY editing versus cooked input

When stdin is a terminal, the REPL uses raw no-echo line editing. Before command evaluation and on
exit, EOF, or Ctrl-C, it restores terminal settings saved through `stty`. Supported controls:

| Key | Action |
| --- | --- |
| Tab | Open/use the completion menu; one match inserts inline (see [Tab Completion](tab-completion)) |
| Shift-Tab / Up | Cycle to the previous completion candidate while the menu is open |
| Down | Cycle to the next completion candidate while the menu is open |
| Enter / Esc | In the completion menu: accept the selected candidate / close the menu |
| Right / Ctrl-E | Accept the inline history autosuggestion (at end of line) |
| Up / Down | Move through in-memory history, prefix-filtered by the line typed at the first Up press |
| Left / Right | Move the cursor |
| Ctrl-Left / Ctrl-Right, Alt-B / Alt-F | Move word-wise backward / forward |
| Backspace | Delete before the cursor |
| Ctrl-W | Delete the previous word |
| Ctrl-U | Delete to line start |
| Ctrl-K | Delete to line end |
| Ctrl-A / Ctrl-E | Move to line start / end (Ctrl-E also accepts a history suggestion when one is shown) |
| Ctrl-C | Cancel the current line |
| Ctrl-D | Exit when the line is empty |
| Ctrl-R | Reverse incremental history search (current buffer is the query; repeated presses walk to older matches) |

Up/Down history navigation is prefix-filtered: the first Up press captures the currently typed
buffer as the history prefix, and subsequent Up/Down steps move only through entries starting
with that prefix (Down past the newest match returns to the saved prefix line; an empty prefix
walks all entries; any editing keypress resets browsing and the captured prefix).

### Bracketed paste, autosuggestions, and highlighting

In raw mode the REPL enables bracketed paste: pasted text framed by `ESC[200~`…`ESC[201~` is
inserted verbatim, so Enter and Tab inside a paste neither submit nor complete. The terminal
restores bracketed paste (`ESC[?2004l`) before a command runs and on exit.

At end of line, the newest history entry starting with the current buffer is rendered after the
cursor in dim gray as an inline autosuggestion. Press **Right-arrow** or **Ctrl-E** to accept it.
Tab stays dedicated to completions and never accepts the suggestion.

The buffer is redrawn with live syntax highlighting (keywords, known/unknown commands, strings,
`$variables`, numbers/durations, `@attributes`, `--flags`, and `//` comments; original
whitespace and characters are preserved exactly). `NO_COLOR` and `TERM=dumb` disable coloring.

Piped or captured stdin uses cooked line input and does not perform raw editing. If raw mode cannot
be entered (for example, `stty` is unavailable), the REPL falls back to cooked input. This keeps
non-interactive sessions predictable and avoids leaving the terminal modified.

### Prompts

Set the writable `$host.prompt` field to change the prompt:

```vsh
$host.prompt = "project> "
$host.rprompt = "…"
$host.transient_prompt = "project> "
```

`$host.rprompt` (default `""`) is rendered right-aligned on the prompt line in raw TTY mode
(terminal width from `$COLUMNS`, default 80). When `$host.transient_prompt` is non-empty, the
submitted prompt line is rewritten with it before the command executes, keeping the scrolled-back
transcript compact.
