# Spec 002: shared functions recorded with _export run as POSIX sh in every shell.
# In zsh this needs the sh-emulation wrapper; elsewhere the wrapper does nothing.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
count_words() {
    words="a b  c"
    # shellcheck disable=SC2086 # Splitting is the point of this test.
    set -- $words
    echo "words split: $#"
    return 3
}
pass_args() {
    echo "args: $#"
    for arg in "$@"; do echo "  [$arg]"; done
}
_export count_words
_export pass_args
_wrap_exports
count_words; echo "exit code kept: $?"
pass_args 'one two' '' '*' 'three'
