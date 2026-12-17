#!/bin/sh
# shellcheck shell=dash
# website/prepare-docs.sh: writes the generated pages into docs/ before a Docusaurus
# build or a version snapshot (spec 012). Both are ignored by git.
#   - docs/reference/: the function, settings, and exit code reference, from the header
#     comments (website/generate-reference.sh);
#   - docs/migration.md: MIGRATION.md from the repository root, published as a page.
#
#   sh website/prepare-docs.sh
#
# Exit codes: 0 written, 1 a step failed.

set -eu
repo=$(unset CDPATH && cd -- "$(dirname -- "$0")/.." && pwd -P)

rm -rf "$repo/docs/reference"
sh "$repo/website/generate-reference.sh" "$repo/docs/reference"
printf '{\n  "label": "Reference",\n  "position": 4\n}\n' >"$repo/docs/reference/_category_.json"

{
    printf -- '---\ntitle: Migration\nsidebar_position: 5\n---\n\n'
    printf '<!-- Generated from MIGRATION.md by website/prepare-docs.sh. Do not edit. -->\n\n'
    cat "$repo/MIGRATION.md"
} >"$repo/docs/migration.md"
