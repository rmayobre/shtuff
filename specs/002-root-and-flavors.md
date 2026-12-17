# 002 - Root File, Flavors, and Platform

Status: Draft

## Purpose
Define how the framework is organized so that each interpreter can use its native features where it matters, while the behavior of every public function stays the same on every interpreter and platform.

## Layout
```
shtuff              # root file, plain POSIX sh: detects, then sources the rest
lib/                # shared modules, written in POSIX sh
  logging.sh
  task.sh
  package.sh
  file.sh
  prompts.sh
  util.sh
flavors/            # one file per interpreter
  bash.sh
  zsh.sh
  ash.sh
tests/              # parity tests (spec 009)
```

- The root `shtuff` file is the entry point that users source.
- The root file detects the interpreter (spec 001) and the platform (below), sources the shared modules in `lib/` first, and then sources the matching flavor file last.
- The flavor file loads last so that anything it overrides wins, since the last definition of a function wins.

### Finding the framework folder
- The root file needs the folder it lives in to source `lib/` and `flavors/`. bash and zsh can tell a sourced file its own path, but dash, BusyBox ash, and other POSIX shells cannot, and a relative path in `.` is resolved from the caller's working directory, not from the root file.
- So the setting `SHTUFF_HOME` names the folder that holds the root file. It is required in the ash flavor's shells and optional in bash and zsh, which find the folder themselves. If it is missing in a shell that needs it, or names a folder without the framework, sourcing stops with an error that says what to set: exit 1 in a script, return 1 in an interactive shell, as in spec 003. Confirmed by the user.
- The single built file (spec 011) contains everything, so it does not need `SHTUFF_HOME`.

### Load order
- The root file sources a fixed list of shared modules, in order: `logging.sh`, `task.sh`, `package.sh`, `file.sh`, `prompts.sh`, `util.sh` (general helpers such as `for_each`, spec 008). Logging comes first because every other module logs, and `task.sh` comes before the modules that use it. The user chose the fixed list and confirmed the order. Because modules only define functions when they load, the order matters mostly for readability and for catching a missing dependency at the first call. Adding a module means adding it to the list.
- The flavor file loads after all the shared modules.
- Shared modules only define functions when they load and run no setup code, because the primitives live in the flavor, which is not loaded yet. A call to a function happens later, when a script uses it, so the flavor is in place by then.
- Anything that has to run at startup, such as choosing the log file path, runs in a single initialization step in the root file, after the flavor has loaded. The user agreed to this plan.
- The root file never contains feature logic beyond detection and dispatch.
- The flavors are:
  - bash flavor (bash 4.2+, spec 001)
  - zsh flavor, which also covers macOS
  - ash flavor, which is the basic POSIX flavor: it uses only POSIX sh features and is the automatic fallback for any unsupported interpreter or a bash older than 4.2

## Shared code and flavors
The goal is to use native features without writing everything three times.
- **Shared modules are the baseline.** Most of the framework, such as the logging levels, flag parsing, and the package and file logic, does not need shell-specific features. It lives in `lib/` as plain POSIX sh, one copy for every flavor.
- **Primitives are the default way for a flavor to differ.** A flavor file provides a short, fixed list of small building blocks that the shared code calls, such as storing key-value pairs (an associative array in bash and zsh, a workaround in ash), checking whether a process is alive, collecting an exit status, and redrawing the indicator line (spec 004). Native features are used inside these primitives.
- **A flavor may override a whole shared function, but only as an exception that has to be justified.** First ask whether the need can become a primitive. Only when the whole function really has to differ does it become an override.
- **Every override is visible and tested.**
  - It carries a comment naming the shared function it replaces and why, in the form `# override: <name> — <reason>`. Confirmed by the user.
  - A parity test covers it, comparing its results against the shared version on the same inputs.
  - A check fails if an override has no matching test. The test is `tests/override-<name>.sh`. Confirmed by the user.
- The reason for the guardrails is drift: an override puts the same behavior in two places, and the copies can quietly diverge. The shared version can also become dead code on the flavor that overrides it, and an override can break when shared helpers it calls change.

## Primitives (draft)
Primitives are private functions (underscore-prefixed, spec 005) that every flavor must provide. The shared code calls them, and native features are used inside them. The list below is derived from what specs 003 to 007 need, and keeps to the things that really differ between interpreters.

| Primitive | What it does | Why it differs by flavor | Needed by |
| --- | --- | --- | --- |
| `_set_kv`, `_get_kv`, `_unset_kv`, `_list_kv_keys` | A key-value store: set, read, remove, and list the keys of a named store | Associative arrays in bash and zsh. In ash it is a workaround that builds variable names from the keys. | Dependency and app definitions (006), the task registry that tracks handles, capture files, and messages (004) |
| `_get_trap`, `_set_trap` | Read the trap currently set for a signal, and set one | The output of reading traps differs between shells, and chaining an existing trap needs it | Trap handling `chain` (004) |
| `_get_current_time` | Print the current time in the log format | Bash has a native time formatter, zsh needs its datetime module, and ash falls back to `date` | Log timestamps (003) |
| `_sleep_short` | Sleep for a fraction of a second | Fractional `sleep` is not strict POSIX, so the fallback differs | Indicator frames (004) |
| `_quiet_jobs` | Suppress job-control notices such as `[1] 1234` and `Done` | Different shell options in bash and zsh, which matters when the framework is sourced into an interactive shell | `async` and `await` (004) |
| `_read_secret` | Read one line without showing the typing, in the calling shell, and store it in `_shtuff_secret` (empty, and exit code 1, at the end of input or after a signal) | Bash and zsh use their own `read -s`. Ash has none, so it turns echo off with `stty`. At a terminal each runs the read itself in a child, so a signal always ends it. The caller saves and restores the terminal and the traps (spec 008). | `question --secret` (spec 008) |
| `_wrap_exports` | Wrap every recorded shared function (the names `_export` recorded) | No-op in bash and ash. In zsh it creates the sh-emulation wrapper, skipping names the flavor overrides. | Initialization step (this spec) |
| `_restore_user_settings` | Put back the user's own shell settings just before a user command runs | No-op in bash and ash. In zsh it restores the options that the sh-emulation wrapper saved when the outermost framework function was entered. Added with spec 004, confirmed by the user. | `task` and `async` (004), `for_each` (008) |

- The lists of package names inside a definition are stored as delimited strings in the key-value store, so one primitive set covers them, and the ash flavor needs no array support.
- Checking whether a process is alive (`kill -0`), collecting its exit status (`wait`), and redrawing a line (`printf` with a carriage return) are the same in every flavor, so they are shared code, not primitives. This corrects an earlier assumption in spec 004.
- `SHTUFF_INTERPRETER` and `SHTUFF_PLATFORM` are set by the root file (specs 001 and 002), not by primitives.

### Key-value store
- Stores are named: `_set_kv <store> <key> <value>`, `_get_kv <store> <key>`, `_unset_kv <store> <key>`, `_list_kv_keys <store>`. Separate uses, such as the task registry and the dependency definitions, cannot collide.
- Store names use letters, digits, and underscores only. Keys may contain any character except a newline, so `web-tools` and `my.app` are valid. Values may be any text.
- `_get_kv` prints the value and returns 0, or prints nothing and returns 1 when the key is missing. `_unset_kv` returns 0 even when the key is missing. `_list_kv_keys` prints one key per line, in the order they were added.
- Bash and zsh use associative arrays, which take any key.
- Ash keeps a list of keys per store, one per line. A key's position in the list gives it a number, and the value lives in a variable named from the store and that number. Lookups scan the list. Removing a key must update the list and the variable in one code path, so they cannot drift apart.
- Decision: the user expects few entries, since scripts mostly set up environments and install software, and prefers easier-to-manage code over speed unless the slowness becomes significant. Revisit if the scan proves slow.

### Traps
- `_get_trap <signal>` stores the command currently set for the signal in the private variable `_shtuff_trap`, or an empty string if none is set, and returns 0. It does not print it, because a caller would capture printed output with `$(...)`, which runs in a subshell, and a subshell starts with no traps in dash, zsh, and BusyBox ash. This follows the handle variable of `async` (spec 004). Confirmed by the user. `_set_trap <signal> <command>` sets it. Both hide the differences in how shells print and quote trap commands, so chaining (spec 004) can run the user's trap after the framework's.
- Signals are given by name without the `SIG` prefix: `EXIT`, `INT`, `TERM`, `HUP`. `_get_trap` returns 0 whether or not a command is set. `_set_trap` returns 0, or 64 for an invalid signal name. Confirmed by the user.

### Time
- `_get_current_time` prints the current time as `YYYY-MM-DD HH:MM:SS` plus the UTC offset (spec 003). It reads `SHTUFF_LOG_TIMEZONE`: `local` (default) or `utc`. Bash uses its built-in time formatting, zsh uses its datetime module, and ash calls `date`, which exists on both Linux and macOS.

### Sleep
- `_sleep_short` sleeps for about a tenth of a second, the pause between indicator frames and task checks (spec 004). Bash and zsh use a fractional `sleep`. Ash checks on its first call, with no extra delay: it runs `sleep 0.1` with error output discarded. If that succeeds, the call was the pause itself and ash remembers that 0.1 works. If it is rejected (a BusyBox build without fractional sleep fails at once), ash runs `sleep 1` for that call and remembers to use 1 second from then on, so the spinner moves once a second in those builds. Discarding the error output keeps BusyBox's "invalid number" message out of the spinner line. The check is lazy, so scripts that never use a spinner or task never pay for it, and it needs no setup code at load. Confirmed by the user, including the tenth of a second and the built-in detection.

### Quiet jobs and the primitive list
- `_quiet_jobs <command> [args...]` runs the command with the shell's job notices turned off, restores the setting afterwards, and returns the command's exit code. `async` launches its background process inside it, so `[1] 1234` and `Done` do not garble the indicator when the framework is sourced into an interactive shell. In a script the notices never appear and it changes nothing. Bash and ash use `set +m`, and zsh uses `no_monitor` and `no_notify`. Confirmed by the user.
- Not yet tested in a real shell: whether suppressing the notices only during the launch also hides the later `Done` line. The pseudo-terminal tests (spec 009) check it, and the flavor adjusts if they show otherwise.
- **The primitive list is complete for now.** `_restore_user_settings` was added when spec 004 was built, for the boundary rule above. Confirmed by the user.
  Prompts need only `_read_secret` (spec 008). Anything new that differs between interpreters is added here, with a parity test, as a later change.

### Usage errors in primitives
- Primitives are private, so a usage error in one is a bug in the framework, not a mistake by the script author. Each logs an error and returns 64, like the public functions (spec 005), so a test can catch the bug. Confirmed by the user: on a usage error a primitive logs an error and returns 64, like a public function.

### Platform shims
Platform differences are handled in shared code that branches on `SHTUFF_PLATFORM`, not in flavors. These are not interpreter primitives. Examples: GNU versus BSD flags for `cp`, `mv`, and `stat` (spec 007), resolving a path with symlinks followed (the protected-path check in spec 007), and where a temporary directory lives (spec 003).

## Shared code in zsh and local variables
- By default zsh does not split unquoted variables into words and numbers array elements from 1, so shared POSIX code would misbehave. The zsh flavor runs shared code in sh emulation, turned on per function, not for the whole shell, so the user's own zsh settings are never changed. Emulation is local to the function and reverts when it returns.
- An override function in the zsh flavor is native zsh code and does not use emulation, unless its comment says otherwise.
- Shared modules may use `local`. It is not strictly POSIX, but it works in bash, zsh, dash, and busybox ash, which are the interpreters the framework supports. Shared code must not use anything else that is not POSIX, such as arrays, `[[ ]]`, or `local -n`.
- Emulation is not turned on when the framework is sourced, because that would change the user's own functions and any code they write after sourcing. It is on only while a framework function runs.
- Emulation applies to everything that runs while a framework function is on the stack. A separate program (`make`, `apt`) is unaffected, but a shell function from the user's script, or a background function launched by `async`, would inherit it.
- Boundary rule: `task` and `async` restore the user's original shell settings just before running the user's command, then turn emulation back on when control returns. Framework code stays POSIX and user code stays native zsh.
- Parity test: a user-defined zsh function run through `task` and `async` must see the user's own settings (word splitting and array numbering as zsh defaults).
- Mechanism: one wrapper that every shared function goes through. The wrapper turns emulation on, runs the function, and reverts it when the function returns. The user chose the wrapper over a line at the top of each function, because the workaround lives in one place and a new function cannot silently skip it. The cost is one extra function call per call and some indirection when reading the code. In bash and ash the wrapper does nothing.
- Registration: the author writes each shared function normally, then adds one line after it: `_export <name>`. The root file defines `_export`, and all it does is record the name in a list, so nothing from the flavor is needed while modules load. After the flavor has loaded, the initialization step hands the list to a flavor function that wraps each name. In bash and ash that function does nothing, so the function stays as written at no extra cost. In zsh it moves the original function to a private name (`_impl_<name>`) and defines the public name as a small function that calls `_run_posix _impl_<name> "$@"`, skipping any name the flavor overrides, because overrides are native zsh code. `_run_posix` runs `emulate -L sh`, then runs the function, and the emulation reverts when `_run_posix` returns. `_export`, `_run_posix`, and the flavor's wrapping function are private (spec 005). Confirmed by the user.
- Check: a shared public function with no `_export` line fails a check. A forgotten line affects only zsh.

## Platform
Interpreter and platform are different axes, so platform is not a second set of flavor files. That would multiply the files: bash on Linux, bash on macOS, zsh on macOS, and so on.
- The framework detects the operating system once, when it is sourced, as Linux or macOS, and exposes it in a variable, like the interpreter in spec 001. The variable is `SHTUFF_PLATFORM`, with the values `linux`, `macos`, and `unix`. `unix` covers any other system (detected with `uname -s`), such as FreeBSD, and behaves like `macos` until a difference is found. Confirmed by the user.
- Shared code and primitives branch on that variable where a difference matters. The real gaps are small and specific, such as GNU versus BSD flags for `cp`, `mv`, and `stat`, and where a temporary directory lives.
- **No distro-specific files.** Checking for a capability is more reliable than checking for a name. Package detection already handles the distribution differences, since it picks `apt-get`, `dnf`, or `brew` from what is installed instead of from a distribution name (spec 006).
- A separate file per platform makes sense only if the differences grow large.

## Requirements (draft)
- The root file is written in portable POSIX sh, since it runs before the interpreter is known.
- Flavor files may use interpreter-specific syntax freely, for example associative arrays in the bash flavor.
- Every flavor exposes the same public API with the same behavior from the caller's point of view.
- Shared modules are POSIX sh, so the ash flavor runs them as they are.

### Names and the check for a missing `_export`
- **The names are final:** `_export` (records a function's name, defined in the root file), `_run_posix` (runs a function in POSIX mode in zsh), and `_wrap_exports` (the flavor's step that does the wrapping). All three start with a verb (spec 005). Confirmed by the user.
- **The check scans the shared modules.** A script in `tests/` reads each file in `lib/`, finds every function definition, and requires each public one (no leading underscore) to be followed by an `_export` line. A public function without one fails the run (spec 009). Spec 012 uses the same scan to decide which functions need a header comment. It is a small shell and awk script, not a separate tool. Confirmed by the user.

## Open questions
- Parity testing is specified in spec 009.
