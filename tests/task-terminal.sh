# Spec 004: at a terminal, auto shows an animation with the pending message, and a
# function that reports progress drives a count.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
unset CI
TERM=xterm
three_steps() {
    for _ in 1 2 3; do sleep 0.4; _advance_progress; done
}
task --pending "Working" --success "All done" sleep 1
task --total 3 --pending "Counting" three_steps
task --style bar --pending "Sliding" sleep 1
echo "finished"
