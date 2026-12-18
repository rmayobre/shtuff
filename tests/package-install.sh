# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: install and remove through fake package managers: sudo, messages, the
# batch and each modes, dry run, and exit codes 1, 2, and 3. Nothing real is installed.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
make_fake_system apt-get
dependency web --apt apache2 curl --dnf httpd curl -- apache curl

echo "--- install as a normal user uses sudo, checked first"
install --dependency web; echo "exit $?"
show_calls
echo "--- as root there is no sudo"
FAKE_UID=0
install --dependency web; echo "exit $?"
show_calls
FAKE_UID=1000
echo "--- plain names, flags on either side"
install curl jq --style none; echo "exit $?"
show_calls
echo "--- several definitions in one call"
dependency db --apt postgresql
install --dependency web db; echo "exit $?"
show_calls
echo "--- remove"
remove --dependency web -- jq; echo "exit $?"
show_calls
echo "--- custom messages"
install --pending "Getting curl" --success "Got curl" --failure "No curl" curl; echo "exit $?"
show_calls
echo "--- a failure names the packages, and returns 1"
FAKE_FAIL_PACKAGES=curl
install --dependency web; echo "exit $?"
show_calls
echo "--- each mode reports every failed package"
SHTUFF_PACKAGE_MODE=each
install --dependency web; echo "exit $?"
show_calls
FAKE_FAIL_PACKAGES=""
install --dependency web; echo "exit $?"
show_calls
SHTUFF_PACKAGE_MODE="batch"
echo "--- dry run runs nothing and checks no sudo"
install --dry-run --dependency web; echo "exit $?"
SHTUFF_DRY_RUN=on
remove curl; echo "exit $?"
FAKE_UID=0
install curl; echo "exit $?"
FAKE_UID=1000
SHTUFF_DRY_RUN=off
show_calls
echo "--- sudo failures return 3 and install nothing"
FAKE_SUDO_FAIL=1
install --dependency web; echo "exit $?"
show_calls
FAKE_SUDO_FAIL=0
make_fake_system apt-get
rm -f fakebin/sudo
install --dependency web; echo "no sudo: exit $?"
show_calls
echo "--- not supported returns 2 before anything is installed"
dependency only-dnf --dnf httpd
install --dependency db only-dnf; echo "exit $?"
show_calls
make_fake_system
install curl; echo "no manager: exit $?"
echo "--- usage errors"
make_fake_system apt-get
install; echo "nothing named: $?"
install --dependency; echo "empty list: $?"
install --dependency nothing; echo "unknown dependency: $?"
install --app nothing; echo "unknown app: $?"
install --installer pip curl; echo "unknown installer: $?"
install --style fancy curl; echo "bad style: $?"
install --bogus curl; echo "unknown flag: $?"
install --pending; echo "flag without value: $?"
install -- -y; echo "flag-like name: $?"
show_calls
