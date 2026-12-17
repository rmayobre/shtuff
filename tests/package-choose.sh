# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: choosing an installer. Dependencies: --installer, then --prefer, then
# SHTUFF_DEPENDENCY_INSTALLER, then detection, with a warning on fallback. Apps:
# --installer, then SHTUFF_APP_ORDER, then the order of the definition. Dry runs only.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
SHTUFF_DRY_RUN=on

echo "--- detection order"
for managers in "dnf yum" "yum pacman" "pacman zypper" "zypper apk" "apk brew" "brew" "apt-get dnf brew"; do
    # eval splits the list in every shell, zsh included.
    eval "make_fake_system $managers"
    install tool
done
echo "--- dependency preference"
make_fake_system apt-get brew
dependency jq --apt jq --brew jq
dependency fresh --prefer brew --apt jq --brew jq
dependency apt-only --prefer brew --apt jq
install --dependency jq
install --dependency fresh
install --installer apt --dependency fresh
SHTUFF_DEPENDENCY_INSTALLER=brew
install --dependency jq
echo "--- fallback to the detected manager warns"
install --dependency apt-only
install --installer dnf --dependency jq
install --installer flatpak --dependency jq
install --installer brew curl
SHTUFF_DEPENDENCY_INSTALLER=dnf
install curl
SHTUFF_DEPENDENCY_INSTALLER=nonsense
install curl
SHTUFF_DEPENDENCY_INSTALLER=""
echo "--- apps follow the order of the definition"
app firefox --flatpak org.mozilla.firefox --snap firefox --apt firefox
make_fake_system apt-get flatpak snap
install --app firefox
make_fake_system apt-get snap
install --app firefox
make_fake_system apt-get
install --app firefox
echo "--- SHTUFF_APP_ORDER and --installer override it"
make_fake_system apt-get flatpak snap
SHTUFF_APP_ORDER="snap flatpak"
install --app firefox
install --installer apt --app firefox
SHTUFF_APP_ORDER="bogus apt"
install --app firefox
SHTUFF_APP_ORDER=""
install --installer brew --app firefox
echo "--- casks are for macOS only"
app editor --cask visual-studio-code --flatpak com.visualstudio.code
make_fake_system brew flatpak
SHTUFF_PLATFORM=linux
install --app editor
SHTUFF_PLATFORM=macos
install --app editor
remove --app editor
SHTUFF_PLATFORM=linux
echo "--- no installer for the app returns 2"
make_fake_system dnf
install --app firefox editor; echo "exit $?"
echo "--- real runs: flatpak needs no sudo, snap does"
SHTUFF_DRY_RUN=off
make_fake_system apt-get flatpak snap
install --app firefox; echo "exit $?"
show_calls
install --installer snap --app firefox; echo "exit $?"
show_calls
