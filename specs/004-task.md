# 004 - Task

Status: Draft

## Purpose
Provide functions for running long pending tasks and monitoring them, giving the user a loading indicator plus a status message. The functions are `async`, which launches a command in the background, `await`, which waits for it and shows the indicator, and `task`, the everyday blocking call that is `async` followed immediately by `await`. The names are declarative: they say what the caller is doing, not how it works (see spec 005). This replaces the idea of a progress bar: it is a monitoring function, as in the current shtuff framework, not a measure of how far along a task is.

The status message tells the user whether the task is still running, or whether it hit a snag and ended early with an error.

These functions behave the same on every flavor (bash, zsh, ash), and the ash flavor implements them using only POSIX sh features.

## Requirements (draft)
- A loading indicator is shown while the task is running.
- A status message reports the state of the task: still running, finished, or ended early with an error.
- Works alongside the logging spec (003) without garbling terminal output or the log file.

## Async and await
The design follows the async and await model from other languages, with one engine underneath.

- **`async [options] <command>`** launches the command as a separate background process, with its stdout and stderr captured automatically, and hands back a handle. It returns immediately, so the script can keep doing other work.
- **`await [options] <handle>`** waits for that process. While the process is still running it shows the indicator and status message. When the process ends it collects the exit status, shows the success or failure message, and returns the task's exit code. The captured output is available afterwards, as configured below.
- **`task [options] <command>`** is the everyday blocking call. It is exactly `async` followed immediately by `await`, so there is still only one engine. It accepts all the settings of both functions and passes them along.
- Everything is shared code, except the few low-level pieces that really differ between interpreters, which each flavor provides as primitives (spec 002): the key-value store behind the registry, reading and setting traps, timestamps, short sleeps, and suppressing job-control notices. Checking whether a process is alive (`kill -0`), collecting its exit status (`wait`), and redrawing a line are the same in every flavor, so they are shared.
- `async` launches every task with its standard input closed (pointed at the null device), so a command that tries to ask for an answer gets an immediate end of input instead of waiting forever behind the indicator. The command then fails or takes its default, and the failure shows up as a non-zero exit code with the captured output explaining what it was trying to ask. This only helps with programs that read standard input. A program that reads from the terminal directly, such as a `sudo` password prompt, is not covered, so such prompts must happen before the task starts.
- Commands run as child processes, so they cannot change variables or the working directory of the calling shell.
- Tasks are assumed non-interactive. An animated indicator and interactive prompts do not mix, so tasks that read input are unsupported.
- This replaces the earlier idea of an `attach <pid>` function that monitored a process the script had launched itself. Because `async` launches the process, the framework always controls the output redirect, and there is nothing for the script author to forget. No separate helper for redirecting output is needed.

### Handles
- A handle is the reference to a running task, in the same spirit as a promise or a future in other languages. It is not the result. The result comes later, when the handle is awaited.
- In shell a handle can only be a plain string. It is the process ID of the background process.
- The framework keeps the extra details, such as the capture file path and the messages, in its own bookkeeping keyed by that process ID, so `await` works the same however the handle was obtained.
- `async` hands the handle back by setting a variable, never by printing it. Printing would require command substitution, which runs `async` in a subshell, and the background process could then not be awaited later by the calling shell.
- **The caller can name the variable** that receives the handle, with the `handle` flag, so several tasks can run at once and be awaited later: `async --handle build make build`, then `await $build`. The word `handle` was chosen over `id` and `reference`: it is short, it says the variable holds a token for something running, and it stays accurate even if the framework later uses its own task keys instead of process IDs.
- **With no name given, the handle is `$!`**, the shell's own variable for the process ID of the most recent background job. This is the familiar default, used just like `&` today.
- `$!` is overwritten whenever another background job starts, so it only ever points at the latest one. It is safe for a single task only, and the spec documents that. When several tasks run at once, name the variables.
- For `$!` to hold the handle, the command launched by `async` must be the last background job `async` starts.
- Exit status can be collected only once, and only by the shell that launched the process. `async` and `await` must be called from the same shell, not from a subshell.

### Awaiting several handles
- `await` can take several handles at once, for example `await $build $test`, with one indicator covering all of them.
- The indicator stays on until the last task has finished, and the status shows how many are done.
- The exit code is zero only if every task succeeded. Otherwise it is the first non-zero exit code, and a failure message is shown for each task that failed. This works like the shell's own `wait`.

### Awaiting everything
- `await --all` awaits all pending tasks. It is a flag on `await` rather than a separate function, which keeps one function and follows the options-first syntax from spec 005. A hyphenated name like `await-all` would not be valid in strict POSIX sh.
- It waits deliberately, until every outstanding task in the registry has finished.
- It returns once nothing is left pending.

### Closing async processes
- `close_async_processes` is a public function. A script calls it by hand from its own trap when trap handling is `off`, so it is part of the documented surface.
- It does the same cleanup the framework's exit trap does: it stops the indicator, restores the cursor, clears the indicator line, and ends every task started with `async` that is still running, as described above.
- The name says exactly what it closes: the processes started by `async`. It is long, but it is typed once per script, and it is very unlikely to collide with a function a script already defines.
- The name does not mention the indicator and cursor cleanup, which is a minor gap. This spec describes it.

- In zsh, `task` and `async` restore the user's own shell settings just before running the user's command, so a user function behaves as native zsh (see spec 002).

## Task output
- Task output must never be written directly to the terminal while the indicator is running, because it would tear up the indicator line.
- `async` redirects the task's stdout and stderr to a capture file every time, so the indicator and the task's output never cross.
- The indicator and status messages are drawn on the terminal separately from the task's output.

## Output destination
The user chooses where the captured output goes:
- into the main log file (spec 003), or
- into its own separate file.

## Defaults
- Output destination: the main log file.
- Output display: only on failure, shown right under the error status. This keeps the spinner clean on the happy path and shows the output when it is needed.

## Output display
The user chooses how the captured output is shown on screen:
- live, as it arrives: `await` tails the capture file and prints new lines above the spinner, then redraws the spinner on the line below, so the output scrolls normally and the spinner stays pinned at the bottom;
- only at the end;
- only on failure, shown right under the error status;
- not at all.

## Configuration
- Defaults are set through environment variables, consistent with spec 003 and using the `SHTUFF_` prefix.
- Each setting can also be overridden per call as an argument to the function, since it can differ from one task to the next.

## Task result and status messages
- The task's result is determined purely by its exit code. Exit code zero means success, and any non-zero code means failure.
- "Working" is simply the state where no exit status has been received yet.
- `await` shows one status message per state:
  - a pending message while waiting,
  - a success message when the exit code is zero,
  - a failure message when the exit code is non-zero.
- All three messages are customizable by the script, matching the current shtuff implementation. The script can set the pending message, the success message, and the failure message.
- All three are optional. Each has a default that the script can override.
- The default wording matches the names of the three states:
  - pending: `Pending...`
  - success: `Success`
  - failure: `Failure (exit code N)`, where N is the task's exit code.
- The same vocabulary (pending, success, failure) is used for the parameters and the code, so there is one set of names to remember.

## Indicator style
The user chooses the style of the loading indicator:
- `auto` (the default): chooses between `spinner` and `none` based on the environment, as described below. When a function reports a done and total count, `auto` picks the determinate bar instead of the spinner.
- `spinner`: an animated spinner.
- `bar`: by default an indeterminate bar, such as a block sliding back and forth. The task only knows whether the process is still running, not how far along it is, so by default the bar never shows a percentage. A function that does know the total, such as a multi-file `copy` that knows how many files there are (spec 007), can drive a determinate bar by reporting how many are done out of the total, shown as a count like `3 of 10`. Even then the bar shows a count, not a guess at a percentage of bytes or time.
- `none`: no animation. `await` prints the pending message once at the start, then the success or failure message at the end, so a log still shows what happened.

An explicit style always wins over `auto`. A user can force an animation even when the environment would not normally get one, or turn it off even on a terminal. The style follows the same configuration rules as the other settings: an environment variable sets the default, and a per-call argument overrides it.

### How `auto` decides
Animation breaks pipes, redirects, and CI logs, because each redraw of the line is saved as separate text. In `auto`, the animation runs only if all of these are true:
- stderr, the stream the animation draws on, is a real terminal, tested with the POSIX `[ -t 2 ]` check, which works the same on every flavor;
- the `CI` environment variable is empty or unset, since most CI systems (GitHub Actions, GitLab, CircleCI, Woodpecker) set it, and some give the script a pseudo-terminal that the terminal check alone would not catch;
- `TERM` is not `dumb`.

If any of these fails, the style becomes `none`. This is a heuristic and can be wrong in both directions, for example when a developer has `CI` set locally, which is why an explicit style overrides it.

## Streams
The animation and the status lines are separate things and are routed separately.

- **Animation (spinner or bar).** Purely visual. It is drawn on stderr, and only when stderr is a real terminal. It is never written into a pipe or a file. The `auto` check above tests stderr for this.
- **Status lines.** The pending message (printed once when there is no animation), then the success or failure line. These are information a user may want to capture, so they go to the stream chosen by the stream setting from spec 003 (`SHTUFF_LOG_STREAM`): stderr by default, or stdout if the user wants them in a pipe. They are also written to the log file.
  - They are shown even when `SHTUFF_LOG_TERMINAL` is `off`, and they follow `SHTUFF_LOG_LEVEL`: the pending and success lines are at the info level, and the failure line is at the error level. Confirmed by the user.

| Situation | Animation | Status lines |
| --- | --- | --- |
| Live terminal, nothing redirected | Shown on stderr | Shown on the configured stream |
| stdout piped or redirected, stderr on the terminal | Shown on stderr; nothing leaks into the pipe | Default stream (stderr): on screen. If set to stdout: sent down the pipe, with no spinner frames |
| stderr redirected to a file or CI log | Off (not a terminal) | Plain lines go to the redirected stderr |
| Both redirected, or running in CI | Off | Plain lines go to the configured stream |

- If log messages are also printed to stderr (spec 003's terminal flag), they share the screen with the animation, so `await` redraws the animation after each log line.

## Reporting progress
- A function that knows the total tells `task` up front with the `--total` flag, for example `task --total 10 ...`. The indicator then shows a determinate bar with a count (see the `bar` style).
- After each unit of work, the function calls a private, underscore-prefixed helper, `_advance_progress` (spec 005), that reports one more unit done. The task runs in a separate background process, so the count travels through a small counter file next to the task's capture file, which `await` reads. Confirmed by the user. The name starts with a verb and is confirmed by the user. The indicator redraws with the new count, like `3 of 10`.
- Without `--total`, the indicator stays indeterminate, as before.

## Cleanup and interrupts
When the script is interrupted or exits early, the framework cleans up after itself: it stops the animation, restores the cursor, clears the spinner line, and ends the tasks it started that are still running. Ending a task means any half-finished work is simply cut off, which is usually what people want after Ctrl-C.

### Tasks that were never awaited
A task that is launched with `async` and never awaited causes problems: it keeps running after the script has reported success, nobody collects its exit status, and its capture file and bookkeeping are never cleaned up. Finished but uncollected processes can also linger as zombies until the shell exits. So the framework tracks every task it launches:
- `async` records the process ID and the capture file in an internal registry owned by the framework.
- `await` removes the entry when it collects the task.
- Whatever is still in the registry when the script exits is a straggler.
- The exit trap walks the registry. For each straggler it checks whether the process is still alive and ends it, with a terminate signal first and a force kill only after a short grace period. It then collects the exit status so nothing lingers as a zombie, and deletes the capture file or moves its output into the log. It also writes a warning saying that the task was never awaited.
- Stragglers are ended, not waited for, because waiting could hang the script forever. A script that quits without awaiting usually did not mean to leave work running.
- This rides on the trap handling setting below. With `chain` or `own` the cleanup runs automatically. With `off`, the script calls `close_async_processes` from its own trap.

### Trap handling setting
A shell has one trap slot per signal for the whole script. If the framework installed its own trap naively, it would replace a trap the script already set, for example one that deletes a temp file. This is a problem even in a purely sequential script, as long as it has a trap. So the caller chooses the behavior ahead of time with a trap handling setting:
- `chain` (the default): the framework saves any existing trap, runs its own cleanup, then runs the script's trap, and restores the original trap when the task finishes. A script that never thinks about traps still gets clean interrupts.
- `own`: the framework installs its trap and replaces whatever was there, for scripts that want that.
- `off`: the framework sets no traps at all. The script calls the public function `close_async_processes` from its own trap.

The setting follows the same configuration rules as the others: an environment variable sets the default, and a per-call argument overrides it.

### Limits
- Traps cannot catch everything. On a hard kill that cannot be intercepted, no cleanup runs, so a spinner or a stray background task may be left behind, and stragglers may survive. This is true of any shell script and is a documented limit.
- Each shell handles traps a little differently, so the flavors (bash, zsh, ash) must smooth over those differences for `chain`, and each of the three modes must be tested on all three flavors.
- **zsh and the EXIT trap.** A zsh function cannot read or set the script's own EXIT trap: inside a function, EXIT means the end of that function. So in zsh the framework's exit cleanup runs from zsh's `zshexit` hook instead. Two documented differences follow, in zsh only: the script's own EXIT trap runs before the framework's cleanup instead of after it, and `own` cannot switch off the script's EXIT trap. Other signals behave as in every shell, and a script that awaits all its tasks sees no difference. Confirmed by the user.

## Usage errors
- `task`, `async`, and `await` return 64 for a usage error (spec 005): no command given, an unknown or never-started handle, an unknown flag, or a setting value that is not allowed, such as a style that is not `auto`, `spinner`, `bar`, or `none`. The function logs an error that says what was wrong, and starts nothing.
- A caveat: `task` and `async`/`await` otherwise return the command's own exit code, and a command can itself exit with 64. A script cannot tell that apart from a usage error to `task` by the code alone. The log shows which one it was. Accepted for now.
- An `await` that gets several handles, one of them unknown, is a usage error. It returns 64 and waits for none of them.
- **Completion detection stays `kill -0` plus `wait`, with no status file.** A shell might report a finished child as still alive until it reaps it, which would delay or hang `await`. In a quick test, bash and dash noticed the exit within one 0.1-second poll. zsh and BusyBox ash were not tested. The user decided not to add a safeguard unless this shows up as a real problem. Watch item: if it does, the fix I proposed is to treat a task as finished when a status file written by the wrapper exists or `kill -0` fails, with `wait` still collecting the exit code. A timing test in the parity runner (spec 009) watches for it, and that test is confirmed by the user.
- Recorded at the user's request. The several-handle rule is confirmed by the user. The caveat about a command's own exit 64 is confirmed by the user.

## Naming
Following spec 005, the functions and their arguments use plain declarative names, and only the environment variables carry the `SHTUFF_` prefix.
- The functions are `async`, `await`, and `task`. `task` accepts all the settings and passes them along.
- Environment variables use the `SHTUFF_TASK_` prefix.
- Per-call arguments are short and plain, written as long flags that come before the main argument, following the argument syntax in spec 005: `task --style none make build`. The command, or the handle for `await`, is the positional main argument and comes last.

| Setting | Environment variable | Argument | Used by | Values |
| --- | --- | --- | --- | --- |
| Indicator style | `SHTUFF_TASK_STYLE` | `style` | `await`, `task` | `auto` (default), `spinner`, `bar`, `none` |
| Trap handling | `SHTUFF_TASK_TRAP` | `trap` | `async`, `task` | `chain` (default), `own`, `off` |
| Output destination | `SHTUFF_TASK_OUTPUT` | `output` | `async`, `task` | `log` (default, the main log file), or a file path for its own file, which is appended to and never overwritten (confirmed by the user) |
| Output display | `SHTUFF_TASK_DISPLAY` | `display` | `await`, `task` | `live`, `end`, `failure` (default), `none` |
| Pending message | none | `pending` | `await`, `task` | any text (default `Pending...`) |
| Success message | none | `success` | `await`, `task` | any text (default `Success`) |
| Failure message | none | `failure` | `await`, `task` | any text (default `Failure (exit code N)`) |

The three messages have no environment variables, since they differ from task to task.

## Open questions
- None remaining for task.
