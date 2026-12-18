# Spec 006 and 009: a real install and removal through the system package manager. It
# runs only with tests/run.sh --install, as root, in a disposable CI container.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
dependency tools --apt tree --dnf tree --yum tree --pacman tree --zypper tree --apk tree --pkg tree -- tree
is_supported --dependency tools; echo "supported: $?"
update --style none >/dev/null; echo "update: $?"
install --style none --dependency tools >/dev/null; echo "install: $?"
is_installed tree; echo "installed: $?"
tree --version >/dev/null 2>&1; echo "runs: $?"
remove --style none --dependency tools >/dev/null; echo "remove: $?"
is_installed tree; echo "installed after remove: $?"
