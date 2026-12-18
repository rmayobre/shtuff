---
title: 1. Local source
sidebar_position: 1
---

# Source a local copy

Each release on the
[releases page](https://github.com/rmayobre/shtuff/releases) has two artifacts, each
with a `.sha256` checksum file next to it:

- `shtuff-VERSION.sh`, the single built file: everything in one file.
- `shtuff-VERSION.tar.gz`, the full layout: the root file `shtuff`, `lib/`, and
  `flavors/`.

## The single file

Download it once, check it, and keep it next to your script.

```sh
# no-run: downloads a release
version=2.0.0
url=https://github.com/rmayobre/shtuff/releases/download/v$version
curl -fsSLO "$url/shtuff-$version.sh"
curl -fsSLO "$url/shtuff-$version.sh.sha256"
sha256sum -c "shtuff-$version.sh.sha256"     # on macOS: shasum -a 256 -c
```

Then source it with the `.` command. This works in every supported shell:

```sh
#!/bin/sh
. ./shtuff.sh   # the single file, saved next to the script as shtuff.sh
info "shtuff is loaded"
```

## The tarball

Unpack it, then source the root file `shtuff` from the unpacked folder. bash and zsh
find the folder by themselves. dash and BusyBox ash cannot find the path of a sourced
file, so set `SHTUFF_HOME` to the folder first:

```sh
# no-run: needs an unpacked release
SHTUFF_HOME=$PWD/shtuff-2.0.0
. "$SHTUFF_HOME/shtuff"
info "shtuff is loaded"
```

If the folder cannot be found, sourcing stops with an error and exit code 1 (return 1 in
an interactive shell).
