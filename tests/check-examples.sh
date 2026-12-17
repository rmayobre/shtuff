#!/bin/sh
# shellcheck shell=dash
# Check (spec 012): the examples in the documentation work.
# Every ```sh block of every Markdown page under DOCS_DIR is an example. A runnable
# example (the default) runs under each shell from a temporary folder that holds a link
# named shtuff.sh to the framework, so it sources it with `. ./shtuff.sh`, with
# SHTUFF_DRY_RUN=on and input closed; it must exit 0. An example whose first line holds
# `# no-run` (downloads, real installs, a person answering) is only parsed with -n.
# A first line that holds `only: SHELL...` limits the example to those shells, for the
# few pages about features of one shell, such as process substitution in bash and zsh.
# With --syntax-only, every example is only parsed: used for the generated reference,
# whose examples come from the header comments and are fragments of a script.
#
# Usage: sh tests/check-examples.sh [--syntax-only] DOCS_DIR FRAMEWORK_FILE SHELL...
#   DOCS_DIR is searched recursively; a reference/ folder in it is skipped, because the
#   reference is checked separately with --syntax-only.
#   SHELL is bash, zsh, dash, or busybox.
# Exit codes: 0 - every example passed; 1 - one or more failed; 64 - usage error.

syntax_only=0
if [ "${1:-}" = "--syntax-only" ]; then
    syntax_only=1
    shift
fi
if [ $# -lt 3 ] || [ ! -d "$1" ] || [ ! -f "$2" ]; then
    echo "usage: check-examples.sh [--syntax-only] DOCS_DIR FRAMEWORK_FILE SHELL..." >&2
    exit 64
fi
docs=$1
framework=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
shift 2
shells=$*
# The root file finds lib/ and flavors/ through SHTUFF_HOME (the link hides the real
# folder); the single built file ignores it.
SHTUFF_HOME=$(dirname "$framework")
export SHTUFF_HOME

blocks=$(mktemp -d "${TMPDIR:-/tmp}/shtuff-examples.XXXXXX") || exit 1
trap 'rm -rf "$blocks"' EXIT

# Write each ```sh block to its own file, named after the page and the block's number.
if [ "$syntax_only" -eq 1 ]; then
    pages=$(find "$docs" -name '*.md' | sort)
else
    pages=$(find "$docs" -path "$docs/reference" -prune -o -name '*.md' -print | sort)
fi
for page in $pages; do
    name=$(printf '%s\n' "${page#"$docs"/}" | sed 's/\.md$//; s|/|-|g')
    awk -v out="$blocks/$name" '
        /^```sh[ \t]*$/ { n++; file = sprintf("%s-%02d.sh", out, n); inside = 1; next }
        /^```/ && inside { inside = 0; close(file); next }
        inside { print > file }
    ' "$page"
done

status=0
for example in "$blocks"/*.sh; do
    [ -f "$example" ] || continue
    name=$(basename "$example" .sh)
    no_run=$syntax_only
    first_line=$(head -n 1 "$example")
    case "$first_line" in *'# no-run'*) no_run=1 ;; esac
    only=""
    case "$first_line" in *'only:'*) only=" ${first_line#*only:} " ;; esac
    for shell_name in $shells; do
        case "$only" in ""|*" $shell_name "*) ;; *) continue ;; esac
        case "$shell_name" in
            busybox) set -- busybox sh ;;
            *) set -- "$shell_name" ;;
        esac
        if [ "$no_run" -eq 1 ]; then
            if output=$("$@" -n "$example" 2>&1); then result=PASS; else result=FAIL; fi
        else
            work=$(mktemp -d "${TMPDIR:-/tmp}/shtuff-example.XXXXXX") || exit 1
            mkdir "$work/home" "$work/tmp" "$work/run"
            ln -s "$framework" "$work/run/shtuff.sh"
            if output=$(cd "$work/run" && HOME=$work/home TMPDIR=$work/tmp SHTUFF_DRY_RUN=on \
                "$@" "$example" </dev/null 2>&1); then
                result=PASS
            else
                result="FAIL (exit $?)"
            fi
            rm -rf "$work"
        fi
        note=""
        [ "$no_run" -eq 1 ] && note=" (syntax only)"
        printf '%-8s example  %-34s %s%s\n' "${result%% *}" "$name" "$shell_name" "$note"
        if [ "$result" != PASS ]; then
            status=1
            printf '%s\n' "$output" | sed 's/^/    /'
        fi
    done
done
exit "$status"
