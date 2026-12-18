# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 006: dependency and app definitions, is_supported, is_installed, and usage errors.
# Every package manager here is a fake from tests/helpers/fake-system.sh.
# shellcheck disable=SC1090,SC1091 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
. "$SHTUFF_HOME/tests/helpers/fake-system.sh"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
make_fake_system apt-get

echo "--- definitions"
dependency web --apt apache2 curl --dnf httpd curl -- apache curl; echo "web: $?"
dependency only-dnf --dnf httpd; echo "only-dnf: $?"
dependency fallback -- tool; echo "fallback: $?"
app firefox --flatpak org.mozilla.firefox --snap firefox --apt firefox; echo "firefox: $?"
echo "--- is_supported"
is_supported --dependency web; echo "web: $?"
is_supported --dependency only-dnf; echo "only-dnf: $?"
is_supported --dependency fallback web; echo "fallback and web: $?"
is_supported --dependency web only-dnf; echo "web and only-dnf: $?"
echo "--- a new definition replaces the old one"
dependency web --dnf httpd
is_supported --dependency web; echo "web without apt: $?"
echo "--- is_installed"
FAKE_INSTALLED="curl"
is_installed curl; echo "curl: $?"
is_installed nano; echo "nano: $?"
show_calls
echo "--- usage errors"
dependency; echo "no name: $?"
dependency --apt curl; echo "flag first: $?"
dependency web; echo "no lists: $?"
dependency web --apt; echo "empty list: $?"
dependency web --apt curl --flatpak x; echo "app installer: $?"
dependency web --prefer snap --apt curl; echo "bad prefer: $?"
dependency web curl; echo "value before a flag: $?"
app firefox --flatpak; echo "app empty list: $?"
app firefox --prefer brew --brew f; echo "app prefer: $?"
app firefox -- firefox; echo "app default list: $?"
is_supported web; echo "is_supported without flag: $?"
is_supported --dependency nothing; echo "unknown dependency: $?"
is_installed; echo "is_installed without name: $?"
is_installed a b; echo "is_installed two names: $?"
echo "--- no package manager"
make_fake_system
is_installed curl; echo "is_installed: $?"
is_supported --dependency fallback; echo "is_supported: $?"
