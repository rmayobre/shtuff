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
echo "secret without a terminal: $(printf 'hunter2\n' | _read_secret) (exit $?)"
printf '' | _read_secret; echo "secret at end of input: exit $?"
