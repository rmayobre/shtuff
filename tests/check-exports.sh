#!/bin/sh
# Check (spec 002, spec 009): every public function defined in a shared module must be
# followed by an `_export <name>` line. A function is public when its name does not
# start with an underscore. Definitions start at the beginning of a line, as
# `name() {`, and end with a `}` at the beginning of a line.
#
# Usage: sh tests/check-exports.sh LIB_DIR
# Exit codes: 0 - every public function is exported; 1 - one or more are not; 64 - usage error.

if [ $# -ne 1 ] || [ ! -d "$1" ]; then
    echo "usage: check-exports.sh LIB_DIR" >&2
    exit 64
fi

status=0
for file in "$1"/*.sh; do
    [ -f "$file" ] || continue
    awk -v file="$file" '
        function report(name) { printf "check    %-28s %s: %s has no _export line after it\n", "exports", file, name; bad = 1 }
        pending != "" && $0 !~ /^[ \t]*$/ {
            if ($0 !~ ("^_export[ \t]+" pending "[ \t]*$")) report(pending)
            pending = ""
        }
        /^[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\)/ {
            name = $0; sub(/[ \t]*\(\).*/, "", name)
            current = name
        }
        /^}/ && current != "" {
            if (current !~ /^_/) pending = current
            current = ""
        }
        END { if (pending != "") report(pending); exit bad }
    ' "$file" || status=1
done
[ "$status" -eq 0 ] && printf 'check    %-28s %s\n' "exports" "passed"
exit "$status"
