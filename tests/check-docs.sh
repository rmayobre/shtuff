#!/bin/sh
# shellcheck shell=dash
# Checks (spec 012) that the generated reference can be trusted:
#   headers   every public function (one with an `_export` line) has a header comment
#   settings  every SHTUFF_ variable the code uses is listed in a header's Settings or
#             Globals field, and every variable listed there is used by the code
#
# Usage: sh tests/check-docs.sh REPO_DIR
# Exit codes: 0 - both checks pass; 1 - a check failed (the output says why); 64 - usage.

if [ $# -ne 1 ] || [ ! -d "$1/lib" ]; then
    echo "usage: check-docs.sh REPO_DIR" >&2
    exit 64
fi
repo=$1
status=0

# --- headers ---
# shellcheck disable=SC2013 # Function names are single words.
for name in $(sed -n 's/^_export[[:space:]][[:space:]]*\([A-Za-z0-9_]*\).*/\1/p' "$repo"/lib/*.sh); do
    if ! grep -q "^# Function: $name\$" "$repo"/lib/*.sh; then
        printf 'check    %-28s %s has no header comment\n' "headers" "$name"
        status=1
    fi
done

[ "$status" -ne 0 ] || printf 'check    %-28s %s\n' "headers" "passed"
headers_status=$status

# --- settings ---
# Variables in code: every line that is not a whole-line comment.
in_code=$(cat "$repo/shtuff" "$repo"/lib/*.sh "$repo"/flavors/*.sh |
    grep -v '^[[:space:]]*#' |
    grep -o '[^A-Za-z0-9_]SHTUFF_[A-Z0-9_]*' | sed 's/^.//' | sort -u)
# Variables in headers: the Settings and Globals fields.
in_headers=$(cat "$repo/shtuff" "$repo"/lib/*.sh | awk '
    /^# Function:/ { inside = 1; field = ""; next }
    inside && /^# [A-Z][a-z]+:/ { field = $2; sub(/:.*/, "", field) }
    inside && /^#/ {
        if (field == "Settings" || field == "Globals") {
            line = $0
            while (match(line, /SHTUFF_[A-Z0-9_]+/)) {
                print substr(line, RSTART, RLENGTH)
                line = substr(line, RSTART + RLENGTH)
            }
        }
        next
    }
    inside { inside = 0 }
' | sort -u)
for name in $in_code; do
    case "
$in_headers
" in
        *"
$name
"*) ;;
        *)
            printf 'check    %-28s %s is used in the code but no header lists it\n' "settings" "$name"
            status=1
            ;;
    esac
done
for name in $in_headers; do
    case "
$in_code
" in
        *"
$name
"*) ;;
        *)
            printf 'check    %-28s %s is listed in a header but the code never uses it\n' "settings" "$name"
            status=1
            ;;
    esac
done
[ "$status" -ne "$headers_status" ] || [ "$status" -ne 0 ] || printf 'check    %-28s %s\n' "settings" "passed"
exit "$status"
