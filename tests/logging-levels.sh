# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 003: the four levels, the cumulative threshold, terminal output, and the file.
SHTUFF_LOG_TERMINAL=on
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
echo "log path: $SHTUFF_LOG_PATH"
for level in debug info warn error; do
    SHTUFF_LOG_LEVEL=$level
    echo "--- level $level"
    debug "a debug message"
    info "an info message"
    warn "a warning with  two  spaces"
    error "an error" "in two arguments"; echo "error returns: $?"
done
SHTUFF_LOG_LEVEL=info
SHTUFF_LOG_TERMINAL=off
info "only in the file"
echo "--- terminal off printed nothing above"
SHTUFF_LOG_TERMINAL=on
SHTUFF_LOG_STREAM=stdout
info "on stdout" 2>/dev/null
SHTUFF_LOG_STREAM=stderr
info "on stderr" >/dev/null
info 2>/dev/null; echo "info with no message: $?"
echo "--- the log file"
cat "$SHTUFF_LOG_PATH"
