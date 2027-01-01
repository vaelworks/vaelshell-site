---
title: Parallel Workers and Progress
description: Process task lists with worker jobs, bounded queues, and live terminal status.
---

# Run worker jobs and report progress

`std/workers` provides job handles and `work-queue`; `std/progress` renders
carriage-return status lines, bars, and spinners. Worker tasks execute in
isolated child evaluators, so use returned results rather than expecting a
worker to mutate the parent's local variables.

## 1. Start and inspect individual jobs

Save this as `workers.vsh`:

```vsh
import std/workers
import std/log

fn inspect-item(item: string) string {
  "checked:$item"
}

let first = work-add({ |item| "checked:$item" }, --name "first", --arg "alpha")
let second = work-add({ |item| "checked:$item" }, --name "second", --arg "beta")

work-start $first $second
let state = work-info $first
log-info "job $state.name is $state.state"

let completed = work-wait $first $second
for job in $completed {
  println "$job.name: $job.state ($job.result)"
}
```

`work-add` returns a numeric handle. `work-start` starts pending handles;
`work-wait` returns one record for a single handle or a list for multiple
handles. `work-info` exposes `id`, `name`, `state`, `result`, `error`,
`exit_code`, `stdout`, and `stderr`. The worker state names include `pending`,
`running`, `completed`, `failed`, and `cancelled`. (These are the canonical
`area-verb` names; legacy verb-first spellings such as `add-work`, `get-work-info`,
and `queue-work` remain working aliases.)

```sh
vsh check workers.vsh
vsh run workers.vsh
```

## 2. Bound a queue

`work-queue` takes a list and a closure (or function reference), and preserves
input order in its result list. `--concurrency` (also `--workers` / `-c`)
limits the active queue slots; the default is 10.

```vsh
import std/workers

let inputs = ["a", "b", "c", "d", "e"]
let results = work-queue $inputs { |item| "done:$item" } --concurrency 2
for result in $results {
  println "$result.index $result.state $result.result"
}
```

Each queue result is a record containing `index`, `id`, `name`, `state`,
`result`, `error`, `exit_code`, `stdout`, and `stderr`. A queue run is useful
when all items share the same worker function; use explicit handles when jobs
need separate names or start/wait control.

## 3. Add live terminal feedback

`status-line` and `progress-bar` update the current terminal line with `\r`.
The spinner helpers render a frame, update it, and finish with success or
failure. Keep log messages separate from the live status line.

```vsh
import std/progress
import std/log

let files = ["one", "two", "three"]
let total = $files.len()
let tick = 0

for file in $files {
  status-line "Checking $file"
  // Replace this body with the operation for the current item.
  tick += 1
  progress-bar $tick $total --width 24 --label "files"
}
clear-line

let frame = spinner-frame 0 --style "dots" --label "Finishing"
spinner-update $frame
spinner-done "Finished"
log-success "All $total files checked"
```

For a failure path, use `spinner-done --fail "Check failed"` and then
`log-error` with the diagnostic. `clear-line` emits a carriage return (and an
ANSI clear sequence when enabled); it does not itself print a newline.

## 4. Combine bounded work with progress

`work-queue` returns after completing the queue, rather than exposing a
callback for each completion. For a final summary, render from the returned
records:

```vsh
import std/workers
import std/progress
import std/log

let items = ["north", "south", "east", "west"]
let results = work-queue $items { |item| "indexed:$item" } --concurrency 2
let total = $results.len()
progress-bar $total $total --label "queue complete" --done
clear-line
log-info "$total worker results collected"
```
