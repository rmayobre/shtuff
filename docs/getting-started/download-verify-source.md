---
title: 3. Download, verify, and source
sidebar_position: 3
---

# Download, verify, and source

This setup downloads the single file once into a private folder for the current user,
checks its checksum, and sources it. Later scripts that use the same version find the
file already there, check it again, and skip the download. It is plain POSIX, so it
works in bash, zsh, dash, and BusyBox ash, on Linux and macOS.

The folder is `${TMPDIR:-/tmp}/shtuff-UID`, where UID is the user's numeric id. Because
`/tmp` is shared by every user, the code refuses the folder unless the current user owns
it and nobody else can read or write it (mode 700). Otherwise another user could put a
file of their own there for your script to run.

```sh
# no-run: downloads a release
#!/bin/sh
set -eu

fw_version=2.0.0
fw_url=https://github.com/rmayobre/shtuff/releases/download/v$fw_version
fw_dir=${TMPDIR:-/tmp}/shtuff-$(id -u)
fw_name=shtuff-$fw_version.sh

# 1. The private folder: create it with mode 700, or check the one already there.
#    stat -c is GNU (Linux), stat -f is BSD (macOS). Neither follows a link, so a link
#    planted in place of the folder fails the check.
(umask 077 && mkdir -p "$fw_dir")
fw_owner_mode=$(stat -c '%u %a' "$fw_dir" 2>/dev/null ||
    stat -f '%u %Lp' "$fw_dir" 2>/dev/null) || fw_owner_mode=unknown
if [ "$fw_owner_mode" != "$(id -u) 700" ]; then
    echo "error: $fw_dir must belong to you with mode 700 (found: $fw_owner_mode)" >&2
    exit 1
fi

# 2. Check the file against its checksum file. Run on every use, not only after a
#    download, so a damaged or half-written file is never sourced.
fw_verify() {
    (
        cd "$fw_dir" || exit 1
        if command -v sha256sum >/dev/null 2>&1; then
            sha256sum -c "$fw_name.sha256"
        else
            shasum -a 256 -c "$fw_name.sha256"
        fi
    ) >/dev/null 2>&1
}

# 3. Download when the file is missing or fails the check, then check again.
if ! fw_verify; then
    curl -fsSL -o "$fw_dir/$fw_name" "$fw_url/$fw_name"
    curl -fsSL -o "$fw_dir/$fw_name.sha256" "$fw_url/$fw_name.sha256"
    if ! fw_verify; then
        rm -f "$fw_dir/$fw_name" "$fw_dir/$fw_name.sha256"
        echo "error: the checksum of $fw_name does not match" >&2
        exit 1
    fi
fi

# 4. Source it.
. "$fw_dir/$fw_name"
info "shtuff $fw_version is loaded"
```

## What the checksum protects against

The checksum file comes from the same release as the file, so it catches a damaged or
cut-off download, and a file changed in the shared folder. It does not protect against a
release that was replaced on the server, because both files would change together. To
guard against that too, copy the checksum from the `.sha256` file of the release into
your script and compare against it instead of downloading the checksum file:

```sh
# no-run: needs the downloaded file
fw_sum=0000000000000000000000000000000000000000000000000000000000000000  # from the release
fw_file=${TMPDIR:-/tmp}/shtuff-$(id -u)/shtuff-2.0.0.sh
fw_actual=$( (sha256sum "$fw_file" 2>/dev/null || shasum -a 256 "$fw_file") | cut -d ' ' -f 1)
[ "$fw_actual" = "$fw_sum" ] || { echo "error: checksum mismatch" >&2; exit 1; }
```

## When to use it

Use this setup for scripts that run often or on many machines, where downloading the
file on every run is wasteful. For a script that runs once, [evaluating the
download](evaluate-download.md) is shorter. For a script that ships with its files,
[a local copy](local-source.md) needs no network at all.
