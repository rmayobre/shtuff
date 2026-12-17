#!/bin/sh
# shellcheck shell=dash
# website/snapshot-version.sh: records the documentation of a release as a website
# version (spec 012). Versions are named by minor line, so 2.1.0 and 2.1.3 share the
# version 2.1: a patch release replaces the snapshot of its line.
#
#   sh website/snapshot-version.sh VERSION      # VERSION is MAJOR.MINOR.PATCH
#   sh website/snapshot-version.sh --check VERSION
#
# Run it on the release commit, before tagging, and commit the result (website/
# versioned_docs, versioned_sidebars, and versions.json). --check changes nothing: it
# fails when the snapshot of VERSION's line is missing or differs from docs/, which the
# release workflow uses to stop a release whose documentation was not snapshotted.
# Needs Node and the packages from `npm ci` in website/.
#
# Exit codes: 0 done (or the snapshot matches), 1 a step failed (or the snapshot is
# missing or stale), 64 usage error.

set -eu
check=0
if [ "${1:-}" = "--check" ]; then
    check=1
    shift
fi
case "${1:-}" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) echo "usage: snapshot-version.sh [--check] MAJOR.MINOR.PATCH" >&2; exit 64 ;;
esac
line=$(printf '%s\n' "$1" | cut -d . -f 1-2)
site=$(unset CDPATH && cd -- "$(dirname -- "$0")" && pwd -P)
repo=$(dirname "$site")

sh "$site/prepare-docs.sh"
if [ "$check" -eq 1 ]; then
    if [ ! -d "$site/versioned_docs/version-$line" ]; then
        echo "error: no documentation snapshot for $line; run website/snapshot-version.sh $1" >&2
        exit 1
    fi
    if ! diff -r "$repo/docs" "$site/versioned_docs/version-$line" >/dev/null; then
        echo "error: the snapshot for $line differs from docs/; run website/snapshot-version.sh $1" >&2
        exit 1
    fi
    echo "documentation snapshot for $line matches docs/"
    exit 0
fi

# A patch release replaces the snapshot of its line.
if [ -d "$site/versioned_docs/version-$line" ]; then
    rm -rf "$site/versioned_docs/version-$line" "$site/versioned_sidebars/version-$line-sidebars.json"
    node -e '
        const fs = require("fs");
        const file = process.argv[1];
        const versions = JSON.parse(fs.readFileSync(file, "utf8")).filter((v) => v !== process.argv[2]);
        fs.writeFileSync(file, JSON.stringify(versions, null, 2) + "\n");
    ' "$site/versions.json" "$line"
fi
(cd "$site" && npx docusaurus docs:version "$line")
