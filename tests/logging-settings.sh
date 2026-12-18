# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 003 and Q9: a setting with a value that is not allowed warns once and uses the
# default. Also the detection notice and the UTC time zone.
SHTUFF_LOG_TERMINAL=on
SHTUFF_LOG_LEVEL=loud
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
info "first message"
info "second message, no second warning"
debug "hidden: the default level is info"
SHTUFF_LOG_STREAM=sideways
info "the stream falls back to stderr" 2>&1
SHTUFF_LOG_TERMINAL=maybe
info "terminal falls back to off, so this is only in the file"
SHTUFF_LOG_TERMINAL=on
SHTUFF_LOG_TIMEZONE=mars
info "time zone falls back to local"
SHTUFF_LOG_TIMEZONE=utc
info "in utc" 2>&1 | grep -c ' +0000 \[INFO\] in utc'
