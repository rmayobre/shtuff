# Spec 007 and 009: the real "delete /" test. It runs only with tests/run.sh --install,
# in a disposable CI container, never on a development machine. Without dry run,
# delete must refuse / and the home folder, and delete nothing.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
delete --recursive /; echo "/: exit $?"
delete --recursive "$HOME"; echo "home: exit $?"
[ -d /usr/bin ] && echo "/usr/bin is still there"
