# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: FreeBSD's pkg (added in 2.1). It is found only when uname says FreeBSD,
# after apk and before brew; it takes --pkg lists and uses sudo. Fakes only.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on

echo "--- detection: only on FreeBSD, after apk and before brew"
SHTUFF_DRY_RUN=on
FAKE_UNAME=FreeBSD
for managers in "pkg" "pkg brew" "apk pkg" "apt-get pkg"; do
    # eval splits the list in every shell, zsh included.
    eval "make_fake_system $managers"
    install tool
done
FAKE_UNAME=SunOS
make_fake_system pkg brew
install tool
make_fake_system pkg
install tool; echo "pkg off FreeBSD: $?"
FAKE_UNAME=FreeBSD

echo "--- definitions take --pkg, and --prefer pkg"
make_fake_system pkg
dependency web --apt apache2 curl --pkg apache24 curl -- apache curl
dependency other --apt jq -- jq
dependency only-apt --apt jq
install --dependency web other
is_supported --dependency web; echo "web supported: $?"
is_supported --dependency only-apt; echo "only-apt supported: $?"
make_fake_system apt-get pkg
dependency fresh --prefer pkg --apt jq --pkg jq
install --dependency fresh
SHTUFF_DEPENDENCY_INSTALLER=pkg
install --dependency web
SHTUFF_DEPENDENCY_INSTALLER=""
app editor --flatpak org.vim.Vim --pkg vim
make_fake_system pkg
install --app editor

echo "--- dry runs of every operation"
remove --dependency web
update; upgrade; clean; clean --remove-orphans
install --interactive --dependency web
clean --interactive --remove-orphans

echo "--- real runs through the fakes use sudo"
SHTUFF_DRY_RUN=off
install --dependency web; echo "exit $?"
remove curl; echo "exit $?"
update; echo "exit $?"
clean --remove-orphans; echo "exit $?"
show_calls
echo "--- as root there is no sudo"
FAKE_UID=0
upgrade; echo "exit $?"
show_calls
FAKE_UID=1000
echo "--- interactive mode drops the answers"
install --interactive curl; echo "exit $?"
show_calls
echo "--- no sudo returns 3"
make_fake_system pkg
rm -f fakebin/sudo
install curl; echo "exit $?"
show_calls
echo "--- is_installed asks pkg info"
FAKE_INSTALLED=curl
is_installed curl; echo "curl: $?"
is_installed jq; echo "jq: $?"
show_calls
