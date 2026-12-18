---
title: Migration
sidebar_position: 5
---

<!-- Generated from MIGRATION.md by website/prepare-docs.sh. Do not edit. -->

# Migration

Changes that break scripts, per major version, newest first. Each line reads
"old → new", with a short example. A change that breaks scripts adds its line under an
`## Unreleased` heading in the same pull request; at release time that heading becomes
the version number.

## 2.0.0

shtuff 2 is a rewrite. Nothing from shtuff 1 is kept for compatibility, so read every
section below before you switch a script.

### Loading

- Entry points `shtuff-core.sh`, `shtuff-linux.sh`, `shtuff-mac.sh` and their `-remote`
  variants → one root file `shtuff` (from the tarball) or one built file
  `shtuff-VERSION.sh`. The `-remote` loaders are gone; the getting started pages show
  how to download, verify, and source a release.
  `. ./shtuff-linux.sh` → `. ./shtuff-2.0.0.sh`
- bash only → bash 4.2 or newer, zsh 5.0 or newer, and POSIX shells such as dash and
  BusyBox ash. In dash and ash, set `SHTUFF_HOME` before sourcing the root file `shtuff`.
  `. shtuff/shtuff` → `SHTUFF_HOME=$PWD/shtuff; . "$SHTUFF_HOME/shtuff"`
- `SHTUFF_DIR`, `SHTUFF_PLATFORMS`, `SHTUFF_INTERP` → `SHTUFF_HOME`, `SHTUFF_PLATFORM`
  (`linux`, `macos`, or `unix`), `SHTUFF_INTERPRETER` (`bash`, `zsh`, or `ash`).
  `[ "$SHTUFF_INTERP" = bash ]` → `[ "$SHTUFF_INTERPRETER" = bash ]`

### Settings and dry run

- `IS_DRY_RUN=true` → `SHTUFF_DRY_RUN=on`. Once on, no single call can turn it off.
  `IS_DRY_RUN=true ./setup.sh` → `SHTUFF_DRY_RUN=on ./setup.sh`
- Every setting now starts with `SHTUFF_`, and every on/off setting takes `on` or `off`.
  A value that is not allowed logs a warning and the default is used.
- An unknown flag or a missing argument returned 1 → it returns 64 in every function.
  `copy a.txt || exit 1` still stops on 64; a `case` on the code needs a `64)` branch.

### Logging

- `LOG_LEVEL=DEBUG` → `SHTUFF_LOG_LEVEL=debug`. The levels are `error`, `warn`, `info`,
  and `debug`; the `verbose` level is gone.
- Messages printed to the terminal by default → they go to the log file only.
  `SHTUFF_LOG_TERMINAL=on` prints them to the terminal too.
  `info "Done"` → `SHTUFF_LOG_TERMINAL=on` in the environment, then `info "Done"`
- `VERBOSE_FILE`, `VERBOSE_LOGS` → `SHTUFF_LOG_FILE` (to choose the file) and
  `SHTUFF_LOG_PATH` (the file in use). There is one log file per run.
  `cat "$VERBOSE_FILE"` → `cat "$SHTUFF_LOG_PATH"`
- `verbose MESSAGE` → `debug MESSAGE`.
- `command | log_output` → run the command with `task`, which keeps its output in the log.
  `make 2>&1 | log_output` → `task make`
- The color variables (`GREEN`, `RESET_COLOR`, and the rest) are gone. Each level has a
  fixed color: error red, warn yellow, info green, debug cyan.

### Tasks

- `monitor --message M --success_msg S --error_msg E -- CMD` →
  `task --pending M --success S --failure E CMD`. The command comes last, with no `--`
  in front of it.
  `monitor --message "Building" -- make all` → `task --pending "Building" make all`
- `monitor PID` (watching a process you started) → start it with `async`, then `await`
  its handle.
  `make & monitor $!` → `async --handle build make; await "$build"`
- `--style spinner|dots|bars|arrows|clock` and the `*_LOADING_STYLE` variables →
  `--style auto|spinner|bar|none` and `SHTUFF_TASK_STYLE`.
  `monitor --style dots -- make` → `task --style spinner make`
- `LOG_LEVEL=verbose` to stream a command's output → `--display live`, or
  `SHTUFF_TASK_DISPLAY=live`.
  `LOG_LEVEL=verbose monitor -- make` → `task --display live make`
- `progress --current N --total T` → no public replacement. The indicator draws its own
  bar, and functions that know a count, such as `copy` of several files, show it as
  `3 of 10`.
- `stop PID` → no replacement. Tasks started with `async` that are never awaited are
  ended at exit, or by `close_async_processes` from your own trap.
- `draw_loading_indicator` and the `draw_loading_*` functions → no replacement; use
  `task`.

### Packages

- `uninstall PKG` → `remove PKG`.
  `uninstall nodejs` → `remove nodejs`
- `update` upgraded every package → `update` now refreshes the package index only;
  `upgrade` upgrades what is installed.
  `update` → `update && upgrade`
- `dependencies PKG...` (update, then install one by one, skipping failures) → define a
  named group with `dependency`, then install it. Plain names still work with `install`.
  `dependencies curl jq` → `install curl jq`, or
  `dependency tools --apt curl jq -- curl jq` then `install --dependency tools`
- `install --message M --success_msg S --error_msg E` → `install --pending M --success S
  --failure E`, as for `task`.
- `install` returned 1 when no package manager was found → it returns 2. A missing or
  failed sudo returns 3.
- `brew` as a public function → no replacement; Homebrew is used by `install` on macOS.

### Files

- `copy SRC... DEST` (the last argument is the destination) → `copy SRC... --to DEST`.
  The same for `move`.
  `copy a.conf b.conf /etc/myapp/` → `copy a.conf b.conf --to /etc/myapp/`
- `copy` and `move` overwrote what was there → they refuse, and `--force` overwrites
  with a warning. `move --force` merges a folder into an existing one.
  `copy app.conf /etc/myapp/` → `copy --force app.conf --to /etc/myapp/`
- `delete DIR` removed folders with `rm -rf` → folders need `--recursive`. Protected
  paths, such as `/`, `/etc`, and your home folder, are always refused with code 2.
  `delete build/` → `delete --recursive build/`
- `copy --message M`, `delete --message M` → `--pending M`, as for `task`.
- `download --url URL` → no replacement in 2.0.0; use `curl` or `wget` inside `task`.
  `download --url "$url" --dir /tmp` → `task curl -fsSL -o /tmp/archive.zip "$url"`

### Prompts

- `options Q --choice A --choice B` → `options Q A B`. A choice that starts with a dash
  goes after `--`.
  `options "Pick one" --choice dev --choice prod` → `options "Pick one" dev prod`
- `selections` filled the bash array `answers` → it stores the chosen texts in `answer`,
  one per line.
  `for item in "${answers[@]}"` → `printf '%s\n' "$answer" | while IFS= read -r item`,
  or `for_each`
- Prompts used `whiptail` when it was installed → they always ask in the terminal.
- With nobody to answer (no terminal, or `SHTUFF_INTERACTIVE=off`), a prompt waited or
  failed → it uses `--default`, or returns 2 when there is none. `confirm` returns 1 for
  no and 2 for no answer.
  `confirm "Continue?"` → `confirm --default no "Continue?"` in scripts that run
  unattended

### Removed modules

These shtuff 1 modules have no replacement in 2.0.0. They belong to a later effort for
hardware and containers, built on shtuff 2.

- `containers` (LXC and Proxmox `pct` helpers), `gpu`, and `networking` (`bridge`,
  `forward`, `network`, `poll`, `scan`) → none.
- `systemd` (`service`, `timer`) → none.
- `locale` → none in 2.0.0; it returns later as `set_locale`, so it no longer hides the
  standard `locale` command.
