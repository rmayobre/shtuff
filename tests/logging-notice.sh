# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 001: the fallback notice is logged once logging is ready. In dash and BusyBox ash
# it is a debug line; bash and zsh print nothing.
SHTUFF_LOG_TERMINAL=on
SHTUFF_LOG_LEVEL=debug
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
echo "loaded"
