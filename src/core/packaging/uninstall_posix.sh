# Function: uninstall
# Description: Detects the system's package manager and removes one or more installed packages.
#              Runs the package manager command in the background and displays a loading
#              indicator via monitor while the removal is in progress.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove, separated by spaces.
#   --message MSG (string, optional): Message shown during the loading indicator.
#   --style STYLE (string, optional, default: DEFAULT_LOADING_STYLE): Loading indicator style.
#   --success_msg MSG (string, optional): Message shown on successful completion.
#   --error_msg MSG (string, optional): Message shown on failure.
#
# Globals:
#   DEFAULT_LOADING_STYLE (read): Fallback loading indicator style.
#   VERBOSE_FILE (write): monitor appends the raw package manager output here.
#
# Returns:
#   0 - All packages removed successfully.
#   1 - No packages specified, unknown option, or no supported package manager found.
#
# Examples:
#   uninstall nginx
#   uninstall nodejs npm
#   uninstall nginx --message "Removing nginx" --success_msg "nginx removed"
uninstall() {
    local message=""
    local style="$DEFAULT_LOADING_STYLE"
    local success_msg=""
    local error_msg=""

    # Options are consumed; everything else is a package name and is re-appended to "$@".
    # n counts the original arguments so appended packages are not processed twice.
    local n=$#
    local arg
    while [ "$n" -gt 0 ]; do
        arg="$1"
        shift
        n=$((n - 1))
        case "$arg" in
            -m|--message)      message="$1";     shift; n=$((n - 1)) ;;
            -s|--style)        style="$1";       shift; n=$((n - 1)) ;;
            -sm|--success_msg) success_msg="$1"; shift; n=$((n - 1)) ;;
            -e|--error_msg)    error_msg="$1";   shift; n=$((n - 1)) ;;
            -*)
                error "uninstall: unknown option: $arg"
                return 1
                ;;
            *)
                set -- "$@" "$arg"
                ;;
        esac
    done

    if [ $# -eq 0 ]; then
        error "Usage: uninstall <package1> [package2...] [--message MSG] [--style STYLE]"
        return 1
    fi

    [ -z "$message" ] && message="Uninstalling $*"
    [ -z "$success_msg" ] && success_msg="Packages removed"
    [ -z "$error_msg" ] && error_msg="Failed to remove packages"

    if [ "$(id -u)" -ne 0 ] && [ "$(uname -s)" != "Darwin" ]; then
        if command -v sudo >/dev/null 2>&1; then
            warn "Not running as root. Package removal may fail without elevated privileges."
        else
            warn "Not running as root and 'sudo' is not available. Package removal may fail."
        fi
    fi

    local fn
    if [ "$(uname -s)" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
        fn=_uninstall_brew
    elif command -v apt >/dev/null 2>&1; then
        fn=_uninstall_apt
    elif command -v dnf >/dev/null 2>&1; then
        fn=_uninstall_dnf
    elif command -v yum >/dev/null 2>&1; then
        fn=_uninstall_yum
    elif command -v zypper >/dev/null 2>&1; then
        fn=_uninstall_zypper
    elif command -v pacman >/dev/null 2>&1; then
        fn=_uninstall_pacman
    elif command -v apk >/dev/null 2>&1; then
        fn=_uninstall_apk
    elif command -v brew >/dev/null 2>&1; then
        fn=_uninstall_brew
    else
        error "Could not determine the primary package manager."
        error "Cannot proceed with dependency removal."
        return 1
    fi

    monitor \
        --style "$style" \
        --message "$message" \
        --success_msg "$success_msg" \
        --error_msg "$error_msg" \
        -- "$fn" "$@"
}

# Function: _uninstall_apt
# Description: Removes one or more packages using APT.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - apt remove failed.
#
# Examples:
#   _uninstall_apt nginx
_uninstall_apt() {
    apt remove -y "$@"
}

# Function: _uninstall_dnf
# Description: Removes one or more packages using DNF.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - dnf remove failed.
#
# Examples:
#   _uninstall_dnf nginx
_uninstall_dnf() {
    dnf remove -y "$@"
}

# Function: _uninstall_yum
# Description: Removes one or more packages using YUM.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - yum remove failed.
#
# Examples:
#   _uninstall_yum nginx
_uninstall_yum() {
    yum remove -y "$@"
}

# Function: _uninstall_zypper
# Description: Removes one or more packages using Zypper in non-interactive mode.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - zypper remove failed.
#
# Examples:
#   _uninstall_zypper nginx
_uninstall_zypper() {
    zypper --non-interactive remove "$@"
}

# Function: _uninstall_pacman
# Description: Removes one or more packages and their unique dependencies using Pacman.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - pacman remove failed.
#
# Examples:
#   _uninstall_pacman nginx
_uninstall_pacman() {
    pacman -Rs --noconfirm "$@"
}

# Function: _uninstall_apk
# Description: Removes one or more packages using APK.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - apk del failed.
#
# Examples:
#   _uninstall_apk nginx
_uninstall_apk() {
    apk del "$@"
}

# Function: _uninstall_brew
# Description: Removes one or more packages using Homebrew.
#
# Arguments:
#   $@ - packages (string, required): One or more formula names to remove.
# Returns:
#   0 - All packages removed successfully.
#   1 - brew uninstall failed.
#
# Examples:
#   _uninstall_brew jq
_uninstall_brew() {
    _brew uninstall "$@"
}
