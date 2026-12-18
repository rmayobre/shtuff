# Spec 008: Ctrl-C during hidden input when the script's own INT trap does not exit:
# the terminal is back (echo on), the trap ran, and the prompt is cancelled (code 2).
# Then the same without any trap of the script's own: the script ends with 130.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
show_echo() {
    if stty -a | tr ' ;' '[\n*]' | grep -qx -- -echo; then echo "echo is off"; else echo "echo is on"; fi
}
trap 'echo "script trap ran"' INT
code=0
question --secret "First?" || code=$?
show_echo
echo "question: $code"
trap - INT
question --secret "Second?"
echo "not reached"
