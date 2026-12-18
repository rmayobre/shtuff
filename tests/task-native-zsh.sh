# shellcheck disable=SC2154 # Handles are set by async through --handle.
# Spec 002 and 004: a user function run through task and async sees the user's own
# shell settings, not sh emulation. In zsh, word splitting stays off for user code.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
count_words() {
    words="a b c"
    # shellcheck disable=SC2086 # Whether this splits is what the test checks.
    set -- $words
    echo "$#"
}
native=$(count_words)
task --output via-task.txt count_words 2>/dev/null
async --output via-async.txt --handle job count_words
await --display none "$job" 2>/dev/null
echo "task sees native settings: $([ "$(cat via-task.txt)" = "$native" ] && echo yes || echo no)"
echo "async sees native settings: $([ "$(cat via-async.txt)" = "$native" ] && echo yes || echo no)"
