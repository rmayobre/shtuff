# 003 - Logging

Status: Draft

## Purpose
Provide a consistent logging API that behaves the same on every flavor (bash, zsh, ash), and that the other framework features (package management, file operations, progress indicators) use for their output.

## Levels
Four tiers, from most to least severe:
- error
- warn
- info
- debug

## Requirements (draft)
- One public function per level, with identical names and behavior on every flavor.
- Function names follow the naming conventions in spec 005: plain and declarative, with no `SHTUFF_` prefix. Only the environment variables keep the prefix.
- The four functions are named after the levels: `error`, `warn`, `info`, and `debug`.
- The framework does not rename these or check for collisions with a script's own functions (see spec 005).
- A configurable minimum level controls which messages are emitted.
- The ash flavor implements the full API using only POSIX sh features.

## Log destination
- Logs are always written to a file. If the destination cannot be used, the script stops when the framework is sourced (below).
- By default the file lives in a per-user directory inside the system temporary location: `${TMPDIR:-/tmp}/shtuff-<uid>/`. The temporary location is `TMPDIR` if it is set, otherwise `/tmp`, and `<uid>` is the user's ID (from `id -u`). Logs can capture command output, including secrets that installers print, so on a shared machine another user must not be able to read them. Changed at the user's request ("logs should be user based"). The earlier default was a shared `shtuff` directory.
- The directory is created with owner-only permissions (mode 700). Before the first write, the framework checks that the directory belongs to the current user and is not open to others, as spec 011 does for the download folder. "Not open to others" means the mode is exactly 700. Confirmed by the user.
- **The destination is checked when the framework is sourced.** In the single initialization step in the root file, after the flavor has loaded (spec 002), the framework resolves the log path, creates the folder if needed, checks the safety of the default folder (owner and permissions), and confirms it can write to the file. This happens before the script has changed anything on the system.
- **If the check fails, the script stops.** The framework prints a clear error that says where it tried and why it failed, then exits. The user's reason: a script must not keep changing the system without the user knowing what happened, or without a record of it. Confirmed by the user, who chose `exit`, and not a return from the source step.
- **Interactive shells return instead of exiting.** The framework is sourced into the user's script, so `exit` ends that script. In an interactive shell, `exit` would close the user's terminal session, so there the framework prints the error and returns a failure from the source step. It tells the two apart with `case $- in *i*)`. Confirmed by the user.
- **A write that fails mid-run does not stop the script.** The disk can fill up or the file can disappear after the check at sourcing. The framework then prints one error to the log stream (`SHTUFF_LOG_STREAM`) and carries on, because stopping in the middle of an install can leave the system half-finished, which is worse than a missing log line. Confirmed by the user, who agreed to my suggestion.
- After the first failed write, further messages go to the log stream (`SHTUFF_LOG_STREAM`, default stderr), even when `SHTUFF_LOG_TERMINAL` is off, so the record is not lost. Confirmed by the user.
- When the script ends, the framework prints one final line that names the log path and says it is incomplete, for example `shtuff: log incomplete, some messages were not written to /tmp/shtuff-1000/20261214-100105-4321.log`. It goes to the log stream, appears only if a write failed, and leaves the script's own exit code alone. It uses the exit trap (spec 004), so with trap handling set to `off` the script must call `close_async_processes` for the note to appear. Confirmed by the user.
- The exit code is 1 when the log destination is unusable (spec 005: a general failure). In an interactive shell, the failure returned from the source step is 1 too. Confirmed by the user.
- The check at sourcing also runs when `SHTUFF_DRY_RUN` is on, because a dry run still writes log lines about what it would do, and an unusable log would lose that record. Confirmed by the user.
- This is one explicit exception to the rule that logging never stops a script (below). It applies only to an unusable log destination, found at sourcing. The terminal-only fallback and the fallback folder from `mktemp -d` that were drafted earlier are dropped.
- This applies to a custom `SHTUFF_LOG_FILE` too: if it cannot be written, the script stops. It no longer falls back to the temp default (below).
- The error goes to the log stream (`SHTUFF_LOG_STREAM`, default stderr), even if `SHTUFF_LOG_TERMINAL` is off, because there is no log file to hold it. Without it, the script would stop and print nothing. Confirmed by the user.
- The safety check on owner and permissions applies to the default folder only. A custom `SHTUFF_LOG_FILE` is checked only for being writable, since the user who sets it owns its safety.
- Under `sudo`, the user ID is root's (0), so root gets its own folder, separate from the normal user's. Logs and downloads from a `sudo` run land in root's folder, and the normal user may not be able to read them afterward. Noted, not a decision.
- The ownership check differs between Linux and macOS, so it is a platform shim (spec 002).
- The default file name is generated per run from a timestamp plus the process ID. This is unique, sorts chronologically, and makes it easy to match a log to a run.
- The user can optionally provide their own log file location with `SHTUFF_LOG_FILE`, which replaces the default.
- `SHTUFF_LOG_FILE` is a full file path and nothing else. There is no separate directory variable, so the path and the file name cannot collide, and the framework never combines pieces.
- A bare name with no directory, such as `mylog.txt`, is treated as relative to the current directory.
- The framework resolves the location to a full path and stores it in `SHTUFF_LOG_PATH`, so what a script reads back is always unambiguous. This holds for both temp and custom locations.
- Missing parent directories of a custom path are created.
- If the custom location cannot be written, the script stops (see above). Earlier drafts fell back to the temp default with a warning, and the user replaced that.
- The framework does not clean up old logs. Cleanup is left to the system's normal temp cleanup or to the user.
- Whichever path ends up being used, temp or custom, the framework exposes it in the `SHTUFF_LOG_PATH` variable, so scripts can print it or attach it to a bug report.

## Terminal output
- Terminal output is opt-in. A flag lets the user turn on printing of log messages to the terminal, in addition to the log file.
- A single level setting controls which messages are shown in the terminal and which are recorded in the file.

## Level semantics
- The default level is info, used when `SHTUFF_LOG_LEVEL` is not set.
- The level is a verbosity threshold, and it is cumulative.
- Setting the level to error emits only error messages.
- Setting the level to warn emits warn and error messages.
- Setting the level to info emits info, warn, and error messages.
- Setting the level to debug emits everything: debug, info, warn, and error.

## Terminal stream
- The user chooses whether terminal output goes to stderr or stdout.
- The default is stderr, since it keeps stdout clean for a script's real output.

## Configuration
- All logging settings are configured through environment variables. There are no configuration functions.
- The settings covered are: the terminal output flag, the level, the terminal stream, and the log file location.
- All variables use the `SHTUFF_` prefix, to avoid collisions with other tools in the shared environment and to make their origin obvious.
- **A value that is not allowed** (such as `SHTUFF_LOG_LEVEL=loud`) logs one warning naming the setting and the allowed values, and the default is used. The script does not stop. This applies to every `SHTUFF_` setting with a fixed list of values. Confirmed by the user.

| Variable | Purpose |
| --- | --- |
| `SHTUFF_LOG_LEVEL` | Verbosity threshold: error, warn, info, or debug |
| `SHTUFF_LOG_FILE` | Optional custom log file, as a full path, replacing the default temp location |
| `SHTUFF_LOG_STREAM` | Terminal stream: stderr (default) or stdout |
| `SHTUFF_LOG_TERMINAL` | `on` or `off` (default `off`): turns terminal output on |
| `SHTUFF_LOG_TIMEZONE` | `local` (default) or `utc`: the time zone of log timestamps |

## Message format
- Each message has a timestamp and a level label in brackets, such as `[WARN]`.
- The timestamp format is `YYYY-MM-DD HH:MM:SS` followed by the UTC offset, for example `2026-12-11 08:05:00 -0500`. In `utc` mode the offset is `+0000`. The user chose local time by default, configurable to UTC with a global variable. The variable name `SHTUFF_LOG_TIMEZONE` and the offset in the timestamp are confirmed by the user.
- A line printed to the terminal is exactly the line written to the file. Confirmed by the user.
- Colors are used only when output goes to a real terminal, and never in the log file. The whole line is colored by level, as in the old shtuff: error red, warn yellow, info green, debug cyan. Confirmed by the user.

## Error behavior
- Logging an error never stops the script or crashes the process. Error only logs, and the calling script decides when to exit. The one exception is an unusable log destination found when the framework is sourced.

## Open questions
- None remaining for logging.
