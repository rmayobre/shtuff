# shellcheck shell=sh
# Test helper (spec 009): builds a fake system for package tests, so no test touches a
# real package manager or sudo. Source it from a test, then call make_fake_system with
# the package managers to pretend are installed.
#
#   . "$SHTUFF_HOME/tests/helpers/fake-system.sh"
#   make_fake_system apt-get flatpak
#
# It sets PATH to a folder that holds only common tools and the fakes. Each fake
# package manager, and sudo, appends its command line to calls.log in the working
# folder. Settings for the fakes:
#   FAKE_UID              What `id -u` prints (default 1000, a normal user)
#   FAKE_FAIL_PACKAGES    Package names that make a fake manager fail (exit 1)
#   FAKE_INSTALLED        Package names that the fake managers report as installed
#   FAKE_SUDO_FAIL        Set to 1 to make `sudo -v` fail
#   FAKE_UNAME            What `uname -s` prints (default: the real answer)

# Writes one fake package manager: it records its command line, fails for
# FAKE_FAIL_PACKAGES, and answers queries from FAKE_INSTALLED.
# Usage: make_fake_manager FOLDER NAME
make_fake_manager() {
    cat >"$1/$2" <<'FAKE'
#!/bin/sh
name=${0##*/}
echo "$name $*" >>"$FAKE_CALLS"
for arg in "$@"; do
    for bad in ${FAKE_FAIL_PACKAGES:-}; do
        [ "$arg" = "$bad" ] && { echo "$name: cannot handle $arg"; exit 1; }
    done
done
case "$name $1" in
    "pacman -Q"|"apk info"|"pkg info"|"brew list"|"flatpak info"|"snap list")
        for arg in "$@"; do
            for have in ${FAKE_INSTALLED:-}; do [ "$arg" = "$have" ] && exit 0; done
        done
        exit 1
        ;;
esac
case "$name" in dpkg-query|rpm) for arg in "$@"; do for have in ${FAKE_INSTALLED:-}; do [ "$arg" = "$have" ] && { echo "install ok installed"; exit 0; }; done; done; exit 1 ;; esac
exit 0
FAKE
}

make_fake_system() {
    fake_bin=$PWD/fakebin
    # A second call starts again from the real PATH.
    fake_real_path=${fake_real_path:-$PATH}
    PATH=$fake_real_path
    rm -rf "$fake_bin"
    mkdir -p "$fake_bin"
    for tool in sh awk sed cat rm wc tr date dirname basename stat chmod mkdir \
        sleep ls grep cut env head tail touch cp mv ps mktemp pwd find readlink sort; do
        # The standard folders come first, so a wrapper earlier in PATH is not linked.
        # Searched by hand: a BusyBox that prefers its applets (as on Arch) answers
        # `command -v` with the bare name, not a file to link.
        tool_path=""
        for tool_dir in /usr/bin /bin $(printf '%s' "$PATH" | tr ':' ' '); do
            if [ -x "$tool_dir/$tool" ] && [ ! -d "$tool_dir/$tool" ]; then
                tool_path=$tool_dir/$tool
                break
            fi
        done
        case "$tool_path" in /*) ln -sf "$tool_path" "$fake_bin/$tool" ;; esac
    done
    real_id=$(command -v id)
    cat >"$fake_bin/id" <<FAKE
#!/bin/sh
if [ "\$1" = -u ]; then echo "\${FAKE_UID:-1000}"; else exec "$real_id" "\$@"; fi
FAKE
    # A BusyBox built to prefer its own applets (as on Arch) runs its id applet even
    # when PATH has the fake one first; a shell function still comes before applets.
    fake_id_path=$fake_bin/id
    # shellcheck disable=SC2317,SC2329 # Called by the framework, not here.
    id() { "$fake_id_path" "$@"; }
    # Searched by hand like the tools above: `command -v` would find the function below
    # on a second call.
    real_uname=""
    for tool_dir in /usr/bin /bin $(printf '%s' "$PATH" | tr ':' ' '); do
        if [ -x "$tool_dir/uname" ] && [ ! -d "$tool_dir/uname" ]; then
            real_uname=$tool_dir/uname
            break
        fi
    done
    cat >"$fake_bin/uname" <<FAKE
#!/bin/sh
if [ "\$1" = -s ] && [ -n "\${FAKE_UNAME:-}" ]; then echo "\$FAKE_UNAME"; else exec "$real_uname" "\$@"; fi
FAKE
    # As for id: a function comes before a BusyBox applet.
    fake_uname_path=$fake_bin/uname
    # shellcheck disable=SC2317,SC2329 # Called by the framework, not here.
    uname() { "$fake_uname_path" "$@"; }
    cat >"$fake_bin/sudo" <<'FAKE'
#!/bin/sh
echo "sudo $*" >>"$FAKE_CALLS"
if [ "$1" = -v ]; then [ "${FAKE_SUDO_FAIL:-0}" = 1 ] && exit 1; exit 0; fi
exec "$@"
FAKE
    for manager in "$@"; do
        make_fake_manager "$fake_bin" "$manager"
        case "$manager" in
            apt-get) make_fake_manager "$fake_bin" dpkg-query ;;
            dnf|yum|zypper) make_fake_manager "$fake_bin" rpm ;;
        esac
    done
    # Only the fakes: the links point at system tools, which a normal user cannot change.
    for fake in "$fake_bin"/*; do
        [ -L "$fake" ] || chmod +x "$fake"
    done
    FAKE_CALLS=$PWD/calls.log
    : >"$FAKE_CALLS"
    export FAKE_CALLS FAKE_UID FAKE_FAIL_PACKAGES FAKE_INSTALLED FAKE_SUDO_FAIL FAKE_UNAME
    PATH=$fake_bin
    export PATH
}

# Each call starts a new fake system: make_fake_system with no names fakes a machine
# with no package manager.

# Prints and clears the calls the fakes recorded.
show_calls() {
    cat "$FAKE_CALLS"
    : >"$FAKE_CALLS"
}
