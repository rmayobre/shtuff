---
title: Best practices
sidebar_position: 3
---

# Best practices

## Stop on the first error

Start scripts with `set -eu`. `-e` stops the script when a command fails, and `-u` stops
it when it reads a variable that was never set, which catches typing mistakes in names.
`pipefail` makes a pipeline fail when any command in it fails, not only the last one.
bash, zsh, and BusyBox ash have it, and dash has it from version 0.5.13, so turn it on
where the shell supports it:

```sh
#!/bin/sh
set -eu
(set -o pipefail) 2>/dev/null && set -o pipefail
. ./shtuff.sh

info "Strict mode is on"
```

Under `set -e`, a failing call that is tested by `if`, `while`, `||`, or `&&` does not
stop the script. That is how to handle a failure yourself, as in the next section.

## Handle the exit codes

Every function returns 0 for success, 1 for a general failure, and 64 for a usage error,
such as an unknown flag. Codes from 2 up mean something different in each area, and the
[exit codes](reference/exit-codes.md) page lists them per function. A failing function
has already logged an `error` that says why, so a script only decides what to do next.

Keep the code with `|| code=$?`, which also keeps `set -e` from stopping the script:

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

code=0
install curl || code=$?
case "$code" in
    0) info "curl is ready" ;;
    2) warn "No supported package manager here; install curl by hand" ;;
    3) error "Run this script as root, or install sudo"; exit 3 ;;
    *) exit "$code" ;;
esac
```

Yes or no checks, such as `confirm`, `is_installed`, and `is_file`, return 0 for yes, so
they read as conditions:

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

if confirm --default no "Remove the old build folder?"; then
    delete --recursive build/ || true
fi
```

## Try a dry run first

Functions that change the system, such as `install`, `copy`, and `delete`, take
`--dry-run`: they log what they would do and change nothing. `SHTUFF_DRY_RUN=on` turns it
on for every call in the script, and no single call can turn it off again, so a whole
script can be tried safely:

```sh
# no-run: shows how to start a script
SHTUFF_DRY_RUN=on ./setup.sh
```

A dry run still checks the arguments, so a usage error returns 64 and a refused path
returns its refusal code, just as a real run would.

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

create --dry-run --directory logs/
copy --dry-run settings.conf --to /etc/myapp/ || warn "settings.conf is missing"
```

## Keep your names apart from the framework's

shtuff's public functions have plain names, such as `install`, `copy`, `delete`,
`info`, `task`, and `confirm` (the naming rules are in the reference). A function of your
own with one of these names replaces the framework's for the rest of the script, and
the framework calls it too. Give your own functions a prefix, such as the script's name:

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

# Not "install": that would replace the framework's install.
myapp_install() {
    info "Installing myapp"
    create --directory "$HOME/.myapp"
}
myapp_install
```

Other names to keep free:

- Names that start with `_shtuff` or `shtuff_` are the framework's own variables.
- Names that start with an underscore are private to the framework.
- `SHTUFF_` variables are the framework's [settings](reference/settings.md). Set them on
  purpose, never as your own variables.
- zsh gives some plain names a special meaning: `status` is a read-only copy of `$?`,
  and `path` is tied to `PATH`, so assigning to it changes where commands are found.
  Avoid both in a script meant to run in zsh.
- The prompts write the answer to the variable `answer` unless `--into` names another,
  so pass `--into` when the script already uses that name.

## Let the framework do the logging

Use `error`, `warn`, `info`, and `debug` instead of `echo` for messages. They add a time
and a level, write every line to the run's log file, and respect `SHTUFF_LOG_LEVEL`, so a
user can turn on debug lines without editing the script. By default they go only to the
log file; set `SHTUFF_LOG_TERMINAL=on` to print them to the terminal too. Run long commands with `task`,
which keeps their output in the log and shows it only when the command fails:

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

debug "Shown only with SHTUFF_LOG_LEVEL=debug"
task --pending "Listing files" ls -l
```
