#!/bin/sh
# shellcheck shell=dash
# tests/ci/install-deps.sh: installs what the tests need in a CI container or runner
# (spec 009): the shells the image can offer, Python 3 for the terminal tests, and the
# tools the runner uses. It uses whichever package manager the image has. CI only: it
# installs packages for real.
set -eu

if command -v apt-get >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y bash zsh dash busybox python3 procps findutils
elif command -v dnf >/dev/null 2>&1; then
    # dash and BusyBox are not in Fedora or Rocky; the runner skips missing shells.
    dnf install -y bash zsh python3 procps-ng findutils diffutils
elif command -v pacman >/dev/null 2>&1; then
    pacman -Sy --noconfirm --needed bash zsh dash busybox python procps-ng findutils diffutils
elif command -v apk >/dev/null 2>&1; then
    apk add --no-cache bash zsh python3 procps findutils diffutils coreutils
elif [ "$(uname -s)" = FreeBSD ] && command -v pkg >/dev/null 2>&1; then
    # FreeBSD's own /bin/sh is not one of the runner's shells; dash comes from pkg.
    # No BusyBox.
    export ASSUME_ALWAYS_YES=yes
    pkg install -y bash zsh dash python3
elif command -v brew >/dev/null 2>&1; then
    # macOS ships bash 3.2, older than the 4.2 minimum (the old-bash job tests its
    # fallback), so a current bash comes from Homebrew, as does dash. No BusyBox.
    brew install bash dash
else
    echo "install-deps.sh: no supported package manager found" >&2
    exit 1
fi
