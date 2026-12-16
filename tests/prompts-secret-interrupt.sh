# Spec 008: Ctrl-C during hidden input puts the terminal back (echo on), and the
# script's own INT trap still runs.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
show_echo() {
    if stty -a | tr ' ;' '[\n*]' | grep -qx -- -echo; then echo "echo is off"; else echo "echo is on"; fi
}
trap 'echo "script trap ran"; show_echo; exit 0' INT
question --secret "Token?"
echo "not reached"
