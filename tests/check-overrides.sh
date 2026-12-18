#!/bin/sh
# Check (spec 002, spec 009): every flavor override must have a parity test. An
# override is marked in the flavor with a line `# override: <name> — <reason>`, and
# its test is tests/override-<name>.sh with an expected file beside it.
#
# Usage: sh tests/check-overrides.sh FLAVORS_DIR TESTS_DIR
# Exit codes: 0 - every override has a test; 1 - one or more do not; 64 - usage error.

if [ $# -ne 2 ] || [ ! -d "$1" ] || [ ! -d "$2" ]; then
    echo "usage: check-overrides.sh FLAVORS_DIR TESTS_DIR" >&2
    exit 64
fi

status=0
count=0
names=$(sed -n 's/^#[[:space:]]*override:[[:space:]]*\([A-Za-z_][A-Za-z0-9_]*\).*/\1/p' "$1"/*.sh 2>/dev/null)
for name in $names; do
    count=$((count + 1))
    test_file=$2/override-$name.sh
    if [ ! -f "$test_file" ] || { [ ! -f "$2/override-$name.expected" ] && [ ! -f "$2/override-$name.steps" ]; }; then
        printf 'check    %-28s %s\n' "overrides" "$name is overridden in a flavor but has no test (tests/override-$name.sh)"
        status=1
    fi
done
[ "$status" -eq 0 ] && printf 'check    %-28s %s\n' "overrides" "passed ($count overrides)"
exit "$status"
