# shellcheck disable=SC2154 # _shtuff_trap is set by _get_trap in the flavor.
# Spec 002: reading and setting traps. _get_trap stores the command in _shtuff_trap
# (Q39), because a subshell starts with no traps in most shells.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
_set_trap INT "echo 'it''s an interrupt'"; echo "set INT: exit $?"
_get_trap INT; echo "INT: $_shtuff_trap"
_get_trap TERM; echo "TERM (none): [$_shtuff_trap] exit $?"
set_in_function() { _set_trap EXIT 'echo "exit trap ran at script exit"'; }
set_in_function
echo "after the function returned"
_get_trap EXIT; echo "EXIT: $_shtuff_trap"
_set_trap HUP ''; _get_trap HUP; echo "HUP ignored: [$_shtuff_trap]"
_get_trap EXIT; _get_trap QUIT; echo "cleared between calls: [$_shtuff_trap]"
_set_trap BOGUS 'echo x' 2>/dev/null; echo "invalid signal: exit $?"
_set_trap SIGINT 'echo x' 2>/dev/null; echo "SIG prefix: exit $?"
_get_trap 2>/dev/null; echo "get without signal: exit $?"
_set_trap INT 2>/dev/null; echo "set without command: exit $?"
echo "end of script"
