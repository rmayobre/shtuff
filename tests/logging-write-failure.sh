# Spec 003: a write that fails mid-run does not stop the script. One error goes to the
# log stream, later messages go there too, even with terminal output off, and a note
# at the end says the log is incomplete.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
info "written to the file"
rm -rf "$(dirname "$SHTUFF_LOG_PATH")"
info "the file is gone" 2>&1
echo "info still returns: $?"
warn "later messages reach the stream" 2>&1
echo "script carried on"
