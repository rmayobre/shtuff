# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 008: for_each runs a command per line with the item last, goes on after a
# failure, logs each failed item, and returns 1 at the end; usage errors return 64.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
tools="git
two words

curl"
greet() { echo "$1 [$2]"; }
for_each "$tools" greet hello; echo "exit $?"
echo "--- a function sees the caller's variables, and can set them"
count=0
add_one() { count=$((count + 1)); }
for_each "$tools" add_one; echo "count=$count"
echo "--- failures do not stop the loop"
check() { [ "$1" != git ] && [ "$1" != curl ]; }
for_each "$tools" check; echo "exit $?"
echo "--- under set -e the loop still finishes"
(set -e; for_each "$tools" check; echo "not reached"); echo "subshell exit $?"
echo "--- an empty list"
for_each "" greet hello; echo "exit $?"
echo "--- input is left alone for the command"
read_one() { IFS= read -r line; echo "$1 read: ${line:-nothing}"; }
printf 'from stdin\n' | for_each "only" read_one
echo "--- usage errors"
for_each "$tools"; echo "no command: $?"
for_each; echo "nothing: $?"
echo "--- the command sees the user's own shell settings (in that shell, no word splitting)"
count_words() {
    words="a b c"
    # shellcheck disable=SC2086 # Whether this splits is what the test checks.
    set -- $words
    echo "$#"
}
native=$(count_words)
seen=$(for_each "x" count_words)
echo "for_each sees native settings: $([ "$seen" = "$native" ] && echo yes || echo no)"
echo "and after for_each, settings are still native: $([ "$(count_words)" = "$native" ] && echo yes || echo no)"
