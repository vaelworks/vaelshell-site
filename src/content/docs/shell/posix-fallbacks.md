---
title: POSIX Fallbacks
description: Optional portable POSIX command fallbacks and their resolution behavior.
---

VaelShell can provide a portable subset of common POSIX command names when a host does not have
them. These are optional evaluator fallbacks, not replacements for installed programs.

## Availability and lookup

Fallbacks are **off by default on Unix** and **on by default on Windows**. Enable them explicitly
with `--posix-fallbacks`. Normal command resolution checks in-scope functions and then real
executables on `PATH` before considering fallbacks. A fallback never shadows a real `PATH` tool.

## Utilities

The `vaelshell.posix` package contains 26 utilities:

`echo`, `cat`, `mkdir`, `touch`, `rm`, `cp`, `mv`, `ls`, `stat`, `head`, `tail`, `wc`, `grep`,
`basename`, `dirname`, `which`, `tee`, `env`, `sort`, `join`, `tr`, `rmdir`, `ln`, `printf`,
`nohup`, and `sleep`.

These cover common command-line file, text, environment, and timing operations. Use the installed
platform command when platform-specific options or exact GNU/BSD behavior is required; the package
is a portable subset, not full compatibility with every host implementation.

## Reuse from Blood

`vaelshell.posix` is a standalone package with standard-library dependencies and can be reused by
Blood applications independently of the VaelShell engine. The shell fallback toggle controls
VaelShell command resolution; it does not restrict importing the package in another application.
