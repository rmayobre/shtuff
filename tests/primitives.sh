# Spec 002: time, short sleep, quiet jobs, and reading a secret without a terminal.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
echo "local time: $(_get_current_time)"
utc=$(SHTUFF_LOG_TIMEZONE=utc _get_current_time)
echo "utc time: $utc"
case "$utc" in *' +0000') echo "utc offset: +0000" ;; *) echo "utc offset: wrong" ;; esac
_sleep_short; echo "first short sleep: exit $?"
_sleep_short; echo "second short sleep: exit $?"
_quiet_jobs sh -c 'exit 7'; echo "quiet jobs passes the exit code: $?"
# shellcheck disable=SC2016 # Expanded by the inner shell.
_quiet_jobs sh -c 'echo "  arguments: $#, $1"' _ 'one arg'
# _read_secret runs in this shell and stores the line in _shtuff_secret.
_read_secret <<EOF
hunter2
EOF
# shellcheck disable=SC2154 # Set by _read_secret in the flavor.
echo "secret without a terminal: $_shtuff_secret (exit $?)"
_read_secret </dev/null; echo "secret at end of input: exit $?"
