# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: interactive mode runs the package manager in the foreground, without task:
# its output goes straight to the screen, with a start line and a result line.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
make_fake_system apt-get
dependency web --apt apache2 curl
echo "--- the flag"
install --interactive --dependency web; echo "exit $?"
show_calls
echo "--- the setting, with a failure"
SHTUFF_INTERACTIVE=on
FAKE_FAIL_PACKAGES=curl
install --dependency web; echo "exit $?"
FAKE_FAIL_PACKAGES=""
update; echo "update: $?"
show_calls
echo "--- auto and off are not interactive"
SHTUFF_INTERACTIVE=auto
install curl; echo "exit $?"
SHTUFF_INTERACTIVE=off
install curl; echo "exit $?"
SHTUFF_INTERACTIVE=sometimes
install curl; echo "invalid value: $?"
echo "--- a dry run shows the interactive command"
SHTUFF_INTERACTIVE=off
install --dry-run --interactive --dependency web
clean --dry-run --interactive --remove-orphans
