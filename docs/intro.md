---
title: Introduction
slug: /
sidebar_position: 1
---

# shtuff

shtuff is a shell framework for scripts that must run the same everywhere. One script
works in bash 4.2 or newer, zsh 5.0 or newer, and POSIX shells such as dash and BusyBox
ash, on Linux, macOS, and FreeBSD. It gives every script one API for:

- **Logging**: `error`, `warn`, `info`, and `debug`, written to a per-run log file.
- **Tasks**: `task`, `async`, and `await` run commands with a spinner or a progress bar,
  and status lines.
- **Packages**: `install`, `remove`, `update`, `upgrade`, and `clean`, across APT, DNF,
  YUM, Pacman, Zypper, APK, FreeBSD pkg, Homebrew, Flatpak, and Snap.
- **Files**: `copy`, `move`, `delete`, `create`, and `write`, with overwrite protection
  and protected paths.
- **Prompts**: `confirm`, `options`, `question`, and `selections`.

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

dependency web --apt apache2 curl --dnf httpd curl -- apache curl
if confirm --default yes "Install the web server?"; then
    install --dependency web
fi
info "Done"
```

## Where to go next

- [Getting started](getting-started/local-source.md): the four ways to bring shtuff into
  a script.
- [Best practices](best-practices.md): exit codes, dry runs, and other habits.
- The reference: one page per capability, plus the [settings](reference/settings.md)
  and [exit codes](reference/exit-codes.md) pages.
- [Migration](migration.md): what changed from shtuff 1.
