#!/bin/sh
# shellcheck shell=dash
# tests/ci/release-notes.sh VERSION: prints the release notes for a release (spec 010):
# the section of MIGRATION.md whose heading names VERSION, or, for a release with no
# breaking changes, a line that says so.
set -eu
version=$1
notes=$(awk -v version="$version" '
    /^## / { inside = ($2 == version || $2 == "v" version); next }
    inside { print }
' MIGRATION.md)
if [ -n "$(printf '%s' "$notes" | tr -d '[:space:]')" ]; then
    printf '## Breaking changes\n%s\n' "$notes"
else
    printf 'No changes that break scripts in this release.\n'
fi
