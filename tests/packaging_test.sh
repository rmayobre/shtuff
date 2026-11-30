#!/usr/bin/env bash
# Tests install/uninstall/update/clean under every installed interpreter (bash, zsh,
# busybox ash, dash) using a fake `apt` that records its arguments, so no real packages
# are touched. Skipped on macOS, where Homebrew would be chosen over the fake apt.
#
#   bash tests/packaging_test.sh

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname -s)" == "Darwin" ]] && { echo "SKIP  packaging tests (macOS uses Homebrew)"; exit 0; }

FAKE="$(mktemp -d)"
trap 'rm -rf "$FAKE"' EXIT
cat > "$FAKE/apt" <<'EOS'
#!/bin/sh
echo "FAKE-APT $*"
case " $* " in *" bad-pkg "*) echo "E: Unable to locate package bad-pkg" >&2; exit 100 ;; esac
exit 0
EOS
chmod +x "$FAKE/apt"

read -r -d '' CHECKS <<'EOS'
. "$SHTUFF_DIR/shtuff-core.sh" 2>/dev/null
LOG_TIMESTAMP=false
VERBOSE_FILE="$(mktemp)"
export VERBOSE_FILE

out=$(install curl git 2>&1); echo "install_rc=$?"
case "$out" in *"Packages installed"*) echo "install_msg=yes" ;; *) echo "install_msg=no" ;; esac
grep -q "FAKE-APT install -y curl git" "$VERBOSE_FILE" && echo "args=yes" || echo "args=no"
install bad-pkg >/dev/null 2>&1; echo "badpkg_rc=$?"
install >/dev/null 2>&1; echo "nopkgs_rc=$?"
install --bogus x >/dev/null 2>&1; echo "badopt_rc=$?"
uninstall curl >/dev/null 2>&1; echo "uninstall_rc=$?"
update >/dev/null 2>&1; echo "update_rc=$?"
clean >/dev/null 2>&1; echo "clean_rc=$?"
rm -f "$VERBOSE_FILE"
EOS

expected="install_rc=0
install_msg=yes
args=yes
badpkg_rc=100
nopkgs_rc=1
badopt_rc=1
uninstall_rc=0
update_rc=0
clean_rc=0"

failures=0
for shell in bash zsh "busybox ash" dash; do
    set -- $shell
    command -v "$1" >/dev/null 2>&1 || { echo "SKIP  $shell (not installed)"; continue; }
    actual=$(PATH="$FAKE:$PATH" SHTUFF_DIR="$ROOT" $shell -c "$CHECKS" 2>/dev/null)
    if [[ "$actual" == "$expected" ]]; then
        echo "PASS  $shell"
    else
        echo "FAIL  $shell"
        diff <(echo "$expected") <(echo "$actual") | sed 's/^/        /'
        failures=$((failures + 1))
    fi
done

(( failures > 0 )) && { echo "packaging tests FAILED ($failures)"; exit 1; }
echo "packaging tests passed"
