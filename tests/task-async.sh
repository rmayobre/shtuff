# shellcheck disable=SC2154 # Handles are set by async through --handle.
# Spec 004: async and await, several handles, $!, --all, and finished jobs noticed fast.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
async --handle first sh -c 'sleep 1; exit 0'
async --handle second sh -c 'exit 4'
async --handle third sh -c 'sleep 1; exit 6'
echo "async returns at once"
await "$first" "$second" "$third"; echo "several handles: exit $?"
async sh -c 'exit 0'
await $!; echo "default handle \$!: exit $?"
async sh -c 'exit 0'
async sh -c 'exit 7'
await --all; echo "await --all: exit $?"
await --all; echo "nothing pending: exit $?"
async --handle quick sh -c 'exit 9'
started=$(date +%s)
await --display none "$quick"; code=$?
elapsed=$(( $(date +%s) - started ))
echo "finished job noticed: exit $code, fast: $([ "$elapsed" -le 2 ] && echo yes || echo "no (${elapsed}s)")"
async --handle bad --handle2 x true 2>/dev/null; echo "unknown flag: $?"
async --handle '1bad' true 2>/dev/null; echo "bad handle name: $?"
async --handle ok true
await "$ok" 99999 >/dev/null 2>&1; echo "one unknown handle: $?"
await "$ok"; echo "the known one was not awaited: exit $?"
