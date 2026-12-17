#!/bin/sh
# shellcheck shell=dash
# website/snapshot-version.sh: records the documentation of a release as a website
# version (spec 012). Versions are named by minor line, so 2.1.0 and 2.1.3 share the
# version 2.1: a patch release replaces the snapshot of its line.
#
#   sh website/snapshot-version.sh VERSION      # VERSION is MAJOR.MINOR.PATCH
#
# The release workflow runs it through snapshot-pr.sh, which proposes the result
# (website/versioned_docs, versioned_sidebars, and versions.json) as a pull request.
# Needs Node and the packages from `npm ci` in website/.
#
# Exit codes: 0 done, 1 a step failed, 64 usage error.

set -eu
case "${1:-}" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) echo "usage: snapshot-version.sh MAJOR.MINOR.PATCH" >&2; exit 64 ;;
esac
line=$(printf '%s\n' "$1" | cut -d . -f 1-2)
site=$(unset CDPATH && cd -- "$(dirname -- "$0")" && pwd -P)

sh "$site/prepare-docs.sh"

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
