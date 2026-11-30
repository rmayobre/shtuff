# Function: install
# Description: Detects the system's package manager and installs one or more packages.
#              Runs the package manager command in the background and displays a loading
#              indicator via monitor while the installation is in progress.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install, separated by spaces.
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
#   0 - All packages installed successfully.
#   1 - No packages specified, unknown option, or no supported package manager found.
#
# Examples:
#   install curl
#   install nodejs npm unzip
#   install nodejs npm --message "Installing Node.js" --success_msg "Node.js installed"
install() {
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
                error "install: unknown option: $arg"
                return 1
                ;;
            *)
                set -- "$@" "$arg"
                ;;
        esac
    done

    if [ $# -eq 0 ]; then
        error "Usage: install <package1> [package2...] [--message MSG] [--style STYLE]"
        return 1
    fi

    [ -z "$message" ] && message="Installing $*"
    [ -z "$success_msg" ] && success_msg="Packages installed"
    [ -z "$error_msg" ] && error_msg="Failed to install packages"

    if [ "$(id -u)" -ne 0 ] && [ "$(uname -s)" != "Darwin" ]; then
        if command -v sudo >/dev/null 2>&1; then
            warn "Not running as root. Package installation may fail without elevated privileges."
        else
            warn "Not running as root and 'sudo' is not available. Package installation may fail."
        fi
    fi

    local fn
    if [ "$(uname -s)" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
        fn=_install_brew
    elif command -v apt >/dev/null 2>&1; then
        fn=_install_apt
    elif command -v dnf >/dev/null 2>&1; then
        fn=_install_dnf
    elif command -v yum >/dev/null 2>&1; then
        fn=_install_yum
    elif command -v zypper >/dev/null 2>&1; then
        fn=_install_zypper
    elif command -v pacman >/dev/null 2>&1; then
        fn=_install_pacman
    elif command -v apk >/dev/null 2>&1; then
        fn=_install_apk
    elif command -v brew >/dev/null 2>&1; then
        fn=_install_brew
    else
        error "Could not determine the primary package manager."
        error "Cannot proceed with installation."
        return 1
    fi

    monitor \
        --style "$style" \
        --message "$message" \
        --success_msg "$success_msg" \
        --error_msg "$error_msg" \
        -- "$fn" "$@"
}

# Function: _install_apt
# Description: Installs one or more packages using APT after refreshing the package lists.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - apt update or apt install failed.
#
# Examples:
#   _install_apt curl git
_install_apt() {
    apt update || return 1
    apt install -y "$@"
}

# Function: _install_dnf
# Description: Installs one or more packages using DNF.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - dnf install failed.
#
# Examples:
#   _install_dnf curl git
_install_dnf() {
    dnf install -y "$@"
}

# Function: _install_yum
# Description: Installs one or more packages using YUM.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - yum install failed.
#
# Examples:
#   _install_yum curl git
_install_yum() {
    yum install -y "$@"
}

# Function: _install_zypper
# Description: Installs one or more packages using Zypper in non-interactive mode.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - zypper install failed.
#
# Examples:
#   _install_zypper curl git
_install_zypper() {
    zypper --non-interactive install "$@"
}

# Function: _install_pacman
# Description: Installs one or more packages using Pacman, syncing the database first.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - pacman install failed.
#
# Examples:
#   _install_pacman curl git
_install_pacman() {
    pacman -Sy --noconfirm "$@"
}

# Function: _install_apk
# Description: Installs one or more packages using APK.
#
# Arguments:
#   $@ - packages (string, required): One or more package names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - apk add failed.
#
# Examples:
#   _install_apk curl git
_install_apk() {
    apk add --no-cache "$@"
}

# Function: _install_brew
# Description: Installs one or more packages using Homebrew (macOS or Linux).
#
# Arguments:
#   $@ - packages (string, required): One or more formula names to install.
# Returns:
#   0 - All packages installed successfully.
#   1 - brew install failed.
#
# Examples:
#   _install_brew jq
_install_brew() {
    _brew install "$@"
}
