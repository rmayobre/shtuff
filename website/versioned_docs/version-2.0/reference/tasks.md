---
title: Tasks
sidebar_position: 3
---

<!-- Generated from the header comments in lib/task.sh by website/generate-reference.sh. Do not edit. -->

## `close_async_processes`

Stops the indicator, restores the cursor, and ends every task started with async that was never awaited. Call it from your own trap when the trap handling setting is off; otherwise the framework calls it at exit.

**Settings**

- SHTUFF_TASK_TRAP (chain|own|off, default chain): With off, scripts call this themselves.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Done |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
trap 'close_async_processes; rm -f "$tmp"' EXIT
```

## `async`

Starts a command in the background and hands back a handle to await later.

**Arguments**

- $@ - command (string, required): The command and its arguments. It comes last.

**Flags**

| Flag | Description |
| --- | --- |
| `--handle NAME` | Variable that receives the handle (default: use $!) |
| `--trap MODE` | Trap handling: chain, own, or off |
| `--output TARGET` | Where captured output goes: log, or a file path (appended) |

**Settings**

- SHTUFF_TASK_TRAP (chain|own|off, default chain): Trap handling.
- SHTUFF_TASK_OUTPUT (log or a path, default log): Where captured output goes.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Started |
| 1 | The capture file could not be created |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
async --handle build make build
await "$build"
```

## `await`

Waits for tasks started with async, showing an indicator and status lines, and returns the exit code (the first non-zero one when there are several).

**Arguments**

- $@ - handles (string, required unless --all): Handles from async.

**Flags**

| Flag | Description |
| --- | --- |
| `--all` | Await every pending task |
| `--style STYLE` | Indicator: auto, spinner, bar, or none |
| `--display WHEN` | Captured output: live, end, failure, or none |
| `--pending TEXT` | Message while waiting (default Pending...) |
| `--success TEXT` | Message on success (default Success) |
| `--failure TEXT` | Message on failure (default Failure (exit code N)) |
| `--total N` | Units of work, for a count driven by the task |

**Settings**

- SHTUFF_TASK_STYLE (auto|spinner|bar|none, default auto): Indicator style.
- SHTUFF_TASK_DISPLAY (live|end|failure|none, default failure): When output is shown.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Every task succeeded, or nothing was pending with --all |
| N | The first non-zero exit code of the tasks |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
async --handle build make build
await --pending "Building" "$build"
```

## `task`

Runs a command with an indicator and status lines, and returns its exit code. It is async followed at once by await, and takes the flags of both.

**Arguments**

- $@ - command (string, required): The command and its arguments. It comes last.

**Flags**

| Flag | Description |
| --- | --- |
| `--style STYLE` | Indicator: auto, spinner, bar, or none |
| `--display WHEN` | Captured output: live, end, failure, or none |
| `--pending TEXT` | Message while waiting (default Pending...) |
| `--success TEXT` | Message on success (default Success) |
| `--failure TEXT` | Message on failure (default Failure (exit code N)) |
| `--total N` | Units of work, for a count driven by the task |
| `--trap MODE` | Trap handling: chain, own, or off |
| `--output TARGET` | Where captured output goes: log, or a file path (appended) |

**Settings**

- SHTUFF_TASK_STYLE (auto|spinner|bar|none, default auto): Indicator style.
- SHTUFF_TASK_DISPLAY (live|end|failure|none, default failure): When output is shown.
- SHTUFF_TASK_TRAP (chain|own|off, default chain): Trap handling.
- SHTUFF_TASK_OUTPUT (log or a path, default log): Where captured output goes.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | The command succeeded |
| N | The command's own exit code |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
task make build
task --style none --display live make build
```

