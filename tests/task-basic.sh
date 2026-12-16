# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 004: task runs a command and reports success or failure with status lines that
# show even with terminal output off. Without a terminal the style is none.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
task sh -c 'echo "hidden output"'; echo "success: exit $?"
task sh -c 'echo "shown because it failed"; exit 3'; echo "failure: exit $?"
task --pending "Building" --success "Built" --failure "Build broke" sh -c 'exit 0'
task --failure "Build broke" sh -c 'exit 5'; echo "custom failure: exit $?"
task --display end sh -c 'echo "shown at the end"'
task --display none sh -c 'echo "never shown"; exit 1'; echo "display none: exit $?"
echo "--- stdin is closed"
# shellcheck disable=SC2016 # Expanded by the inner shell.
task --display end sh -c 'if read -r line; then echo "read: $line"; else echo "end of input"; fi'
echo "--- user functions run, and get their arguments"
greet() { echo "hello, $1 and $2"; }
task --display end greet "one two" three
echo "--- output to its own file is appended"
task --output out.txt sh -c 'echo first'
task --output out.txt sh -c 'echo second'
cat out.txt
echo "--- output goes to the log by default"
task sh -c 'echo "captured into the log"'
grep -c "captured into the log" "$SHTUFF_LOG_PATH"
echo "--- level filtering of status lines"
SHTUFF_LOG_LEVEL=error
task sh -c 'exit 0'
task sh -c 'exit 2'
SHTUFF_LOG_LEVEL=info
echo "--- usage errors"
task >/dev/null 2>&1; echo "no command: $?"
task --style fancy true >/dev/null 2>&1; echo "bad style: $?"
task --bogus true >/dev/null 2>&1; echo "unknown flag: $?"
task --display >/dev/null 2>&1; echo "flag without value: $?"
await 99999 >/dev/null 2>&1; echo "unknown handle: $?"
