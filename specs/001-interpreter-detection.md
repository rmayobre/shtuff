# 001 - Interpreter Detection

Status: Draft

## Purpose
The framework determines the running interpreter at runtime and adapts its behavior, rather than targeting strict POSIX sh as the only baseline.

## Decision
- Detect the interpreter when the framework is sourced.
- Use native features (bash, zsh) when available.
- Fall back to portable POSIX sh behavior otherwise.

## Requirements (draft)
- Detection must itself be written in portable POSIX sh, since it runs before the interpreter is known.
- Detection exposes the result through a single variable, `SHTUFF_INTERPRETER`. The version is detected too, but it stays internal: it only decides the fallback and its warning. There is no public version variable. Confirmed by the user.
- Detection should be based on interpreter-specific variables (such as `BASH_VERSION` and `ZSH_VERSION`), not on parsing `$0` or the shebang.
- Every public function behaves the same from the caller's point of view on every supported interpreter.
- The platform (Linux or macOS) is detected once at the same time, in the variable `SHTUFF_PLATFORM`. See spec 002.

## Supported interpreters
- bash, minimum version 4.2. Older bash is not supported. The minimum was raised from 4.0 because 4.2 added `declare -g` (a global variable declared inside a function, which the key-value store needs) and `printf '%(...)T'` (the built-in time formatter in spec 002). Confirmed by the user.
- zsh, which is the target for macOS, since macOS has moved to zsh as its default shell. **The minimum version is 5.0.** Confirmed by the user. A zsh older than 5.0 falls back to the ash flavor, the same as a bash older than 4.2. It still gets the sh-emulation wrapper from spec 002, because shared code misbehaves in native zsh whatever the flavor. Confirmed by the user. CI tests the newest zsh available, so older versions are a documented promise that is only partly tested.
- ash, which is also the basic POSIX flavor and the fallback target. It uses only POSIX sh features, so it works in minimal environments.
  - **dash is covered by the ash flavor.** Confirmed by the user. The flavor keeps the name `ash` and is documented as covering every POSIX shell, including dash (Debian and Ubuntu `/bin/sh`) and BusyBox ash (Alpine). Detection sets `SHTUFF_INTERPRETER` to `ash` for both, and the parity runner (spec 009) tests dash and BusyBox ash separately because they differ in small ways.

## Open questions
- None remaining for interpreter detection.

## Fallback behavior
- **The fallback emits a notice, and its level depends on why the fallback was chosen.** Confirmed by the user. The framework's own functions behave the same in the ash flavor (spec 009 checks this), but the script author's code does not: a script written for bash 4 breaks on bash 3.2 whatever the framework does, and `task` runs that code natively. So:
  - **Warning:** a bash older than 4.2 or a zsh older than 5.0. This is usually a mistake, such as a macOS `#!/bin/bash` script that picked up the system bash 3.2. The message says what was detected and how to fix it, for example `shtuff: bash 3.2 is older than 4.2, using the basic POSIX flavor; use a newer bash or zsh`. It appears at the default log level, and `SHTUFF_LOG_LEVEL=error` silences it.
  - **Debug:** dash, BusyBox ash, or any other POSIX shell. Running there is deliberate, so the notice appears only at debug level, for example `shtuff: using the ash flavor (detected: dash)`.
  - Detection runs first, before the logging module is ready, so it records the notice and the init step logs it once logging is ready (spec 002).
- If the interpreter is unsupported, or is a bash older than 4.2 or a zsh older than 5.0, the framework does not fail. It automatically falls back to the ash flavor, which is the basic POSIX sh flavor.
- The ash flavor uses only POSIX sh features, so it can run on any POSIX-compliant shell.
