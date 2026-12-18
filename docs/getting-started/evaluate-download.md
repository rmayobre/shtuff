---
title: 2. Evaluate the download
sidebar_position: 2
---

# Evaluate the download directly

A script can fetch the single file and evaluate it in one line. This is plain POSIX, so
it works in bash, zsh, dash, and BusyBox ash.

```sh
# no-run: downloads a release
#!/bin/sh
eval "$(curl -fsSL https://github.com/rmayobre/shtuff/releases/download/v2.0.0/shtuff-2.0.0.sh)"
info "shtuff is loaded"
```

With `wget`, for systems that have no `curl`:

```sh
# no-run: downloads a release
eval "$(wget -qO- https://github.com/rmayobre/shtuff/releases/download/v2.0.0/shtuff-2.0.0.sh)"
```

This checks nothing: whatever the URL returns runs. Use
[download, verify, and source](download-verify-source.md) when the script should check
the checksum first.
