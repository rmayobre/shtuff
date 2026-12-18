# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: update, upgrade, and clean for every installer, as dry runs, then real runs
# through the fakes: sudo, messages, orphans, and exit codes.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on

echo "--- dry runs for every system manager"
SHTUFF_DRY_RUN=on
for manager in apt-get dnf yum pacman zypper apk brew; do
    make_fake_system "$manager"
    update; upgrade; clean; clean --remove-orphans
done
echo "--- dry runs for the app installers"
make_fake_system apt-get flatpak snap
for operation in update upgrade clean "clean --remove-orphans"; do
    # eval splits the operation in every shell, zsh included.
    eval "$operation --installer flatpak"
done
upgrade --installer snap
update --installer snap; echo "snap update: $?"
clean --installer snap; echo "snap clean: $?"
SHTUFF_DRY_RUN=off
echo "--- real runs through the fakes"
make_fake_system apt-get
update; echo "exit $?"
upgrade; echo "exit $?"
clean; echo "exit $?"
clean --remove-orphans; echo "exit $?"
show_calls
FAKE_UID=0
clean --remove-orphans --pending "Tidying" --success "Tidy"; echo "as root: $?"
show_calls
FAKE_UID=1000
make_fake_system pacman
clean --remove-orphans; echo "pacman, no orphans: $?"
show_calls
make_fake_system brew
upgrade; echo "brew: $?"
show_calls
echo "--- failures"
make_fake_system apt-get
FAKE_FAIL_PACKAGES=autoremove
clean --remove-orphans; echo "failed: $?"
FAKE_FAIL_PACKAGES=""
FAKE_SUDO_FAIL=1
update; echo "sudo failed: $?"
FAKE_SUDO_FAIL=0
show_calls
update --installer flatpak; echo "flatpak missing: $?"
make_fake_system
update; echo "no manager: $?"
echo "--- usage errors"
make_fake_system apt-get
update now; echo "argument: $?"
update --remove-orphans; echo "orphans flag on update: $?"
upgrade --installer pip; echo "unknown installer: $?"
clean --installer cask; echo "cask: $?"
clean --installer; echo "flag without value: $?"
show_calls
