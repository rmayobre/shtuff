#!/bin/sh
# shellcheck shell=dash
# website/snapshot-pr.sh: records the documentation of a release as a website version
# and proposes it as a pull request (spec 012). The release workflow runs it on the tag;
# merging the pull request deploys the website (docs-deploy.yml).
#
#   sh website/snapshot-pr.sh [--no-push] VERSION BASE_BRANCH
#
# It runs in a checkout of the release tag with the packages from `npm ci` in website/:
#   1. takes the versions already recorded on BASE_BRANCH (versions.json and the
#      versioned folders), so the snapshot adds to them;
#   2. snapshots the tag's docs/ as the version's minor line (snapshot-version.sh);
#   3. commits only those files on a branch docs/version-VERSION made from BASE_BRANCH,
#      pushes it, and opens a pull request into BASE_BRANCH (gh, with GH_TOKEN).
# --no-push stops after the commit, for trying it out locally.
#
# Exit codes: 0 done, or nothing changed; 1 a step failed; 64 usage error.

set -eu
push=1
if [ "${1:-}" = "--no-push" ]; then
    push=0
    shift
fi
if [ $# -ne 2 ]; then
    echo "usage: snapshot-pr.sh [--no-push] VERSION BASE_BRANCH" >&2
    exit 64
fi
version=$1
base=$2
line=$(printf '%s\n' "$version" | cut -d . -f 1-2)
branch=docs/version-$version
site=$(unset CDPATH && cd -- "$(dirname -- "$0")" && pwd -P)
repo=$(dirname "$site")
cd "$repo"

recorded="website/versions.json website/versioned_docs website/versioned_sidebars"

# 1. The versions already on the base branch.
git fetch --quiet origin "$base"
for path in $recorded; do
    rm -rf "$path"
    if git cat-file -e "origin/$base:$path" 2>/dev/null; then
        git checkout "origin/$base" -- "$path"
        git reset --quiet -- "$path"
    fi
done

# 2. The snapshot of this release.
sh "$site/snapshot-version.sh" "$version"

# 3. Only the recorded files, on a branch from the base branch.
saved=$(mktemp -d)
trap 'rm -rf "$saved"' EXIT
for path in $recorded; do
    [ ! -e "$path" ] || cp -R "$path" "$saved/"
done
git checkout --quiet -f -B "$branch" "origin/$base"
for path in $recorded; do
    rm -rf "$path"
    name=$(basename "$path")
    [ ! -e "$saved/$name" ] || cp -R "$saved/$name" "$path"
done
for path in $recorded; do
    [ ! -e "$path" ] || git add -A -- "$path"
done
if git diff --cached --quiet; then
    echo "the documentation of $line is already recorded on $base"
    exit 0
fi
git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit --quiet -m "Docs: record the documentation of $version as version $line"
[ "$push" -eq 1 ] || { echo "committed on $branch (not pushed)"; exit 0; }

git push --quiet --force origin "$branch"
gh pr create --base "$base" --head "$branch" \
    --title "Docs: version $line for release $version" \
    --body "Records the documentation of release $version as website version $line. Merging this pull request deploys the website.

Made by the release workflow (website/snapshot-pr.sh)."
