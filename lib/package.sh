# shellcheck shell=dash
# shellcheck disable=SC2154 # _shtuff_setting is set by _read_setting in lib/logging.sh.
# lib/package.sh: package management (spec 006). Plain POSIX sh; only defines functions.
#
# Definitions live in key-value stores (spec 002), one store per field, keyed by the
# dependency or app name:
#   shtuff_dep_names, shtuff_dep_<installer>, shtuff_dep_default, shtuff_dep_prefer
#   shtuff_app_names, shtuff_app_<installer>, shtuff_app_order
# Package lists are stored as space-separated words; names cannot hold whitespace.
#
# Installer names: the system package managers apt dnf yum pacman zypper apk pkg brew
# (in detection order), and the app installers flatpak snap cask.

# Returns 0 when the word is a system package manager (an installer for dependencies).
_is_system_installer() {
    case "$1" in
        apt|dnf|yum|pacman|zypper|apk|pkg|brew) return 0 ;;
    esac
    return 1
}

# Returns 0 when the word is any installer an app definition can name.
_is_app_installer() {
    case "$1" in
        apt|dnf|yum|pacman|zypper|apk|pkg|brew|flatpak|snap|cask) return 0 ;;
    esac
    return 1
}

# Prints the command an installer runs.
_get_installer_command() {
    case "$1" in
        apt) echo apt-get ;;
        cask) echo brew ;;
        *) echo "$1" ;;
    esac
}

# Returns 0 when the installer can be used on this machine. Casks exist only on macOS.
# pkg counts only on FreeBSD: illumos and Solaris have an unrelated pkg command.
_is_installer_present() {
    if [ "$1" = cask ] && [ "${SHTUFF_PLATFORM:-}" != macos ]; then
        return 1
    fi
    if [ "$1" = pkg ] && [ "$(uname -s 2>/dev/null)" != FreeBSD ]; then
        return 1
    fi
    command -v "$(_get_installer_command "$1")" >/dev/null 2>&1
}

# Finds the system package manager, in the order of spec 006, and stores it in
# _shtuff_pkg_system. Returns 2 when there is none.
_find_system_manager() {
    local fs_name
    for fs_name in apt dnf yum pacman zypper apk pkg brew; do
        if _is_installer_present "$fs_name"; then
            _shtuff_pkg_system=$fs_name
            return 0
        fi
    done
    _shtuff_pkg_system=""
    return 2
}

# Returns 0 when the installer needs root and the script is not root.
_needs_sudo() {
    case "$1" in
        apt|dnf|yum|pacman|zypper|apk|pkg|snap) [ "$(id -u)" != 0 ] ;;
        *) return 1 ;;
    esac
}

# Returns 0 when a word is usable as a package, dependency, or app name.
_is_package_name() {
    local ip_newline='
'
    case "$1" in
        ''|-*|*" "*|*"	"*|*"$ip_newline"*) return 1 ;;
    esac
    return 0
}

# Returns 0 when the installer can do the operation (update, clean, orphans).
_is_operation_supported() {
    case "$1 $2" in
        "snap update"|"snap clean"|"zypper orphans") return 1 ;;
    esac
    return 0
}

# Runs one package manager command, or prints it with --print. Adds sudo when the
# installer needs root and the script is not root. When the calling operation has
# pk_interactive=1, the flags that answer prompts are left out. Operations: install, remove, update,
# upgrade, clean, orphans, query.
# Usage: _run_package_command [--print] INSTALLER OPERATION [PACKAGE...]
_run_package_command() {
    local rp_print=0 rp_installer rp_operation rp_orphans rp_first rp_word
    if [ "$1" = --print ]; then
        rp_print=1
        shift
    fi
    rp_installer=$1
    rp_operation=$2
    shift 2
    case "$rp_installer $rp_operation" in
        "apt install") set -- env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" ;;
        "apt remove") set -- env DEBIAN_FRONTEND=noninteractive apt-get remove -y "$@" ;;
        "apt update") set -- apt-get update ;;
        "apt upgrade") set -- env DEBIAN_FRONTEND=noninteractive apt-get upgrade -y ;;
        "apt clean") set -- apt-get clean ;;
        "apt orphans") set -- env DEBIAN_FRONTEND=noninteractive apt-get autoremove -y ;;
        "apt query")
            dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'
            return
            ;;
        "dnf install"|"yum install") set -- "$rp_installer" install -y "$@" ;;
        "dnf remove"|"yum remove") set -- "$rp_installer" remove -y "$@" ;;
        "dnf update"|"yum update") set -- "$rp_installer" makecache ;;
        "dnf upgrade") set -- dnf upgrade -y ;;
        "yum upgrade") set -- yum update -y ;;
        "dnf clean"|"yum clean") set -- "$rp_installer" clean all ;;
        "dnf orphans"|"yum orphans") set -- "$rp_installer" autoremove -y ;;
        "dnf query"|"yum query"|"zypper query")
            rpm -q "$1" >/dev/null 2>&1
            return
            ;;
        "pacman install") set -- pacman -S --noconfirm --needed "$@" ;;
        "pacman remove") set -- pacman -R --noconfirm "$@" ;;
        "pacman update") set -- pacman -Sy ;;
        "pacman upgrade") set -- pacman -Syu --noconfirm ;;
        "pacman clean") set -- pacman -Sc --noconfirm ;;
        "pacman orphans")
            if [ "$rp_print" -eq 0 ]; then
                # pacman lists orphans with -Qdtq, and fails when there are none.
                rp_orphans=$(pacman -Qdtq 2>/dev/null) || rp_orphans=""
                [ -n "$rp_orphans" ] || return 0
                # shellcheck disable=SC2086 # The orphan list is split on purpose.
                set -- pacman -Rns --noconfirm $rp_orphans
            else
                # shellcheck disable=SC2016 # Printed as written, for the dry run.
                set -- pacman -Rns --noconfirm '$(pacman -Qdtq)'
            fi
            ;;
        "pacman query")
            pacman -Q "$1" >/dev/null 2>&1
            return
            ;;
        "zypper install") set -- zypper --non-interactive install "$@" ;;
        "zypper remove") set -- zypper --non-interactive remove "$@" ;;
        "zypper update") set -- zypper --non-interactive refresh ;;
        "zypper upgrade") set -- zypper --non-interactive update ;;
        "zypper clean") set -- zypper --non-interactive clean --all ;;
        "apk install") set -- apk add "$@" ;;
        "apk remove") set -- apk del "$@" ;;
        "apk update") set -- apk update ;;
        "apk upgrade") set -- apk upgrade ;;
        "apk clean") set -- apk cache clean ;;
        "apk orphans") return 0 ;; # apk del already removes what nothing needs.
        "apk query")
            apk info -e "$1" >/dev/null 2>&1
            return
            ;;
        # ASSUME_ALWAYS_YES also answers the question pkg asks before it bootstraps.
        "pkg install") set -- env ASSUME_ALWAYS_YES=yes pkg install -y "$@" ;;
        "pkg remove") set -- env ASSUME_ALWAYS_YES=yes pkg delete -y "$@" ;;
        "pkg update") set -- env ASSUME_ALWAYS_YES=yes pkg update ;;
        "pkg upgrade") set -- env ASSUME_ALWAYS_YES=yes pkg upgrade -y ;;
        "pkg clean") set -- env ASSUME_ALWAYS_YES=yes pkg clean -y ;;
        "pkg orphans") set -- env ASSUME_ALWAYS_YES=yes pkg autoremove -y ;;
        "pkg query")
            # pkg -N checks that pkg is bootstrapped without offering to bootstrap it.
            pkg -N >/dev/null 2>&1 && pkg info -e "$1" >/dev/null 2>&1
            return
            ;;
        "brew install") set -- brew install "$@" ;;
        "brew remove") set -- brew uninstall "$@" ;;
        "brew update"|"cask update") set -- brew update ;;
        "brew upgrade") set -- brew upgrade ;;
        "brew clean"|"cask clean") set -- brew cleanup ;;
        "brew orphans"|"cask orphans") set -- brew autoremove ;;
        "brew query")
            brew list "$1" >/dev/null 2>&1
            return
            ;;
        "cask install") set -- brew install --cask "$@" ;;
        "cask remove") set -- brew uninstall --cask "$@" ;;
        "cask upgrade") set -- brew upgrade --cask ;;
        "flatpak install") set -- flatpak install --user --noninteractive -y "$@" ;;
        "flatpak remove") set -- flatpak uninstall --user --noninteractive -y "$@" ;;
        "flatpak update") set -- flatpak update --user --appstream --noninteractive -y ;;
        "flatpak upgrade") set -- flatpak update --user --noninteractive -y ;;
        "flatpak clean") set -- flatpak uninstall --user --unused --noninteractive -y ;;
        "flatpak orphans") return 0 ;; # clean already removes unused runtimes.
        "snap install") set -- snap install "$@" ;;
        "snap remove") set -- snap remove "$@" ;;
        "snap upgrade") set -- snap refresh ;;
        *)
            error "$rp_installer cannot $rp_operation"
            return 2
            ;;
    esac
    if [ "${pk_interactive:-0}" -eq 1 ]; then
        # Interactive mode lets the manager ask its questions (spec 006), so the flags
        # and the setting that answer them are left out. Package names never start
        # with a dash, so only flags are dropped.
        rp_first=1
        for rp_word in "$@"; do
            shift
            case "$rp_first $rp_word" in
                "1 env"|*" DEBIAN_FRONTEND=noninteractive"|*" ASSUME_ALWAYS_YES=yes"|*" -y"|*" --noconfirm"|*" --non-interactive"|*" --noninteractive")
                    rp_first=0
                    continue
                    ;;
            esac
            rp_first=0
            set -- "$@" "$rp_word"
        done
    fi
    if _needs_sudo "$rp_installer"; then
        set -- sudo "$@"
    fi
    if [ "$rp_print" -eq 1 ]; then
        printf '%s\n' "$*"
        return 0
    fi
    "$@"
}

# Runs the cache clean, then the orphan removal when asked. Used as one task.
# Usage: _clean_package_cache [--print] INSTALLER ORPHANS(0|1)
_clean_package_cache() {
    local cc_line
    if [ "$1" = --print ]; then
        shift
        cc_line=$(_run_package_command --print "$1" clean)
        if [ "$2" -eq 1 ]; then
            # Some installers have no separate orphan step, and print nothing for it.
            cc_line="$cc_line${cc_line:+; }$(_run_package_command --print "$1" orphans)"
        fi
        printf '%s\n' "${cc_line%; }"
        return 0
    fi
    _run_package_command "$1" clean || return
    [ "$2" -eq 1 ] || return 0
    _run_package_command "$1" orphans
}

# Prints a space-separated list with commas: "a b" becomes "a, b".
_join_with_commas() {
    local jc_word jc_out=""
    for jc_word in $1; do
        jc_out="${jc_out:+$jc_out, }$jc_word"
    done
    printf '%s' "$jc_out"
}

# Reads SHTUFF_APP_ORDER into _shtuff_app_order, dropping words that are not installers
# with one warning per word (Q9).
_read_app_order() {
    local ra_word
    _shtuff_app_order=""
    for ra_word in ${SHTUFF_APP_ORDER:-}; do
        if _is_app_installer "$ra_word"; then
            _shtuff_app_order="$_shtuff_app_order $ra_word"
            continue
        fi
        case "${_shtuff_warned_settings:-}" in
            *"<SHTUFF_APP_ORDER=$ra_word>"*) ;;
            *)
                _shtuff_warned_settings="${_shtuff_warned_settings:-}<SHTUFF_APP_ORDER=$ra_word>"
                warn "SHTUFF_APP_ORDER has \"$ra_word\", which is not an installer; ignoring it"
                ;;
        esac
    done
}

# Finds the installer and package names for a dependency, an app, or plain names, and
# stores them in _shtuff_pkg_installer and _shtuff_pkg_packages. With QUIET=1 it logs
# no warnings and no "not supported" errors (an unknown name is always an error).
# Usage: _resolve_packages FUNCTION KIND NAME INSTALLER_FLAG QUIET
#   KIND is dependency, app, or plain (NAME then holds the package names).
# Returns 0, 2 (not supported here), or 64 (unknown name).
_resolve_packages() {
    local rs_fn=$1 rs_kind=$2 rs_name=$3 rs_flag=$4 rs_quiet=$5 rs_wanted rs_list rs_word
    _shtuff_pkg_installer=""
    _shtuff_pkg_packages=""

    if [ "$rs_kind" = app ]; then
        rs_list=$(_get_kv shtuff_app_order "$rs_name")
        if [ -z "$rs_list" ]; then
            error "$rs_fn: unknown app: $rs_name"
            return 64
        fi
        _read_app_order
        for rs_word in $rs_flag $_shtuff_app_order $rs_list; do
            rs_wanted=$(_get_kv "shtuff_app_$rs_word" "$rs_name")
            if [ -n "$rs_wanted" ] && _is_installer_present "$rs_word"; then
                _shtuff_pkg_installer=$rs_word
                _shtuff_pkg_packages=$rs_wanted
                break
            fi
        done
        if [ -z "$_shtuff_pkg_installer" ]; then
            [ "$rs_quiet" = 1 ] || error "$rs_fn: none of the installers for $rs_name is available here ($rs_list)"
            return 2
        fi
        if [ -n "$rs_flag" ] && [ "$rs_flag" != "$_shtuff_pkg_installer" ] && [ "$rs_quiet" != 1 ]; then
            warn "$rs_fn: $rs_name cannot use $rs_flag here (not present, or no --$rs_flag entry); using $_shtuff_pkg_installer"
        fi
        return 0
    fi

    if [ "$rs_kind" = dependency ] && [ -z "$(_get_kv shtuff_dep_names "$rs_name")" ]; then
        error "$rs_fn: unknown dependency: $rs_name"
        return 64
    fi
    if ! _find_system_manager; then
        [ "$rs_quiet" = 1 ] || error "$rs_fn: no supported package manager found"
        return 2
    fi

    # Precedence (spec 006): the per-call flag, the definition, then the setting.
    rs_wanted=$rs_flag
    [ -n "$rs_wanted" ] || [ "$rs_kind" != dependency ] || rs_wanted=$(_get_kv shtuff_dep_prefer "$rs_name")
    if [ -z "$rs_wanted" ]; then
        _read_setting SHTUFF_DEPENDENCY_INSTALLER "" apt dnf yum pacman zypper apk pkg brew
        rs_wanted=$_shtuff_setting
    fi
    if [ -n "$rs_wanted" ] && [ "$rs_wanted" != "$_shtuff_pkg_system" ]; then
        if [ "$rs_kind" = plain ]; then rs_list=$rs_name; else rs_list=$(_get_kv "shtuff_dep_$rs_wanted" "$rs_name"); fi
        if _is_system_installer "$rs_wanted" && _is_installer_present "$rs_wanted" && [ -n "$rs_list" ]; then
            _shtuff_pkg_installer=$rs_wanted
            _shtuff_pkg_packages=$rs_list
            return 0
        fi
        if [ "$rs_quiet" != 1 ]; then
            if [ "$rs_kind" = plain ]; then
                warn "$rs_fn: $rs_wanted is not available here; using $_shtuff_pkg_system"
            else
                warn "$rs_fn: $rs_name cannot use $rs_wanted here (not present, or no --$rs_wanted list); using $_shtuff_pkg_system"
            fi
        fi
    fi

    if [ "$rs_kind" = plain ]; then
        rs_list=$rs_name
    else
        rs_list=$(_get_kv "shtuff_dep_$_shtuff_pkg_system" "$rs_name")
        [ -n "$rs_list" ] || rs_list=$(_get_kv shtuff_dep_default "$rs_name")
    fi
    if [ -z "$rs_list" ]; then
        [ "$rs_quiet" = 1 ] || error "$rs_fn: $rs_name has no package list for $_shtuff_pkg_system and no default list"
        return 2
    fi
    _shtuff_pkg_installer=$_shtuff_pkg_system
    _shtuff_pkg_packages=$rs_list
    return 0
}

# Checks sudo before any indicator appears (spec 006), so a password prompt is never
# hidden. Returns 3 when sudo is missing or the password check fails.
_check_sudo() {
    if ! command -v sudo >/dev/null 2>&1; then
        error "$1: root is needed for $2, and sudo is not available"
        return 3
    fi
    if ! sudo -v; then
        error "$1: root is needed for $2, and the sudo check failed"
        return 3
    fi
    return 0
}

# Runs one command for a package operation: as a task, or in the foreground when
# interactive. Reads the pk_ settings of the calling function. Returns 0 or 1.
# Usage: _run_package_step PENDING SUCCESS FAILURE COMMAND...
_run_package_step() {
    local ps_pending=$1 ps_success=$2 ps_failure=$3 ps_status
    shift 3
    if [ "$pk_interactive" -eq 1 ]; then
        info "$ps_pending"
        "$@"
        ps_status=$?
        if [ "$ps_status" -eq 0 ]; then
            info "$ps_success, exit code 0"
            return 0
        fi
        error "$ps_failure, exit code $ps_status"
        return 1
    fi
    task ${pk_style:+--style "$pk_style"} ${pk_display:+--display "$pk_display"} \
        --pending "$ps_pending" --success "$ps_success" --failure "$ps_failure" "$@"
    ps_status=$?
    [ "$ps_status" -eq 0 ] && return 0
    info "$pk_fn: $(_get_installer_command "$2") exited with code $ps_status"
    return 1
}

# Installs or removes one resolved item. Reads the pk_ settings of the calling function.
# Usage: _change_package_item LABEL DETAIL INSTALLER PACKAGES
_change_package_item() {
    local ci_label=$1 ci_detail=$2 ci_installer=$3 ci_packages=$4 ci_package ci_failed=""
    if [ "$pk_dry" -eq 1 ]; then
        # shellcheck disable=SC2086 # The package list is split on purpose.
        info "Dry run: would $pk_verb $ci_label with $ci_installer: $(_run_package_command --print "$ci_installer" "$pk_fn" $ci_packages)"
        return 0
    fi
    if [ "$pk_mode" = batch ]; then
        # shellcheck disable=SC2086 # The package list is split on purpose.
        _run_package_step "${pk_pending:-$pk_doing $ci_label}" "${pk_success:-$pk_done $ci_label}" \
            "${pk_failure:-Failed to $pk_verb $ci_label$ci_detail}" \
            _run_package_command "$ci_installer" "$pk_fn" $ci_packages
        return
    fi
    for ci_package in $ci_packages; do
        _run_package_step "${pk_pending:-$pk_doing $ci_package}" "${pk_success:-$pk_done $ci_package}" \
            "${pk_failure:-Failed to $pk_verb $ci_package}" \
            _run_package_command "$ci_installer" "$pk_fn" "$ci_package" ||
            ci_failed="$ci_failed $ci_package"
    done
    if [ -n "$ci_failed" ]; then
        error "Failed to $pk_verb $ci_label: $(_join_with_commas "$ci_failed")"
        return 1
    fi
    info "$pk_done $ci_label"
    return 0
}

# Reads the flags shared by every package operation and the SHTUFF_ settings into pk_
# variables of the calling function. A flag it does not know is left to the caller:
# it returns 1 and the caller checks $1. Returns 64 on a usage error.
# Usage: _read_package_flag FLAG [VALUE]   (sets _shtuff_shift to the words used)
_read_package_flag() {
    _shtuff_shift=1
    case "$1" in
        --installer|--style|--display|--pending|--success|--failure)
            if [ $# -lt 2 ]; then
                error "$pk_fn: $1 needs a value"
                return 64
            fi
            case "$1" in
                --installer) pk_installer=$2 ;;
                --style) pk_style=$2 ;;
                --display) pk_display=$2 ;;
                --pending) pk_pending=$2 ;;
                --success) pk_success=$2 ;;
                --failure) pk_failure=$2 ;;
            esac
            _shtuff_shift=2
            ;;
        --interactive) pk_interactive=1 ;;
        --dry-run) pk_dry=1 ;;
        *) return 1 ;;
    esac
    return 0
}

# Checks the shared flags and reads the settings, after parsing.
_check_package_flags() {
    _check_task_values "$pk_fn" "$pk_style" "$pk_display" "" || return 64
    _read_setting SHTUFF_DRY_RUN off on off
    [ "$_shtuff_setting" = off ] || pk_dry=1
    _read_setting SHTUFF_INTERACTIVE auto auto on off
    [ "$_shtuff_setting" != on ] || pk_interactive=1
    _read_setting SHTUFF_PACKAGE_MODE batch batch each
    pk_mode=$_shtuff_setting
    return 0
}

# The work of install and remove (spec 006).
# Usage: _change_packages install|remove ARGS...
_change_packages() {
    local pk_fn=$1 pk_verb=$1 pk_doing pk_done pk_installer="" pk_style="" pk_display=""
    local pk_pending="" pk_success="" pk_failure="" pk_interactive=0 pk_dry=0 pk_mode
    local pk_deps="" pk_apps="" pk_plain="" pk_list="" pk_name pk_status=0 pk_sudo="" pk_pass
    local _shtuff_shift
    shift
    case "$pk_fn" in
        install) pk_doing=Installing; pk_done=Installed ;;
        *) pk_doing=Removing; pk_done=Removed ;;
    esac
    while [ $# -gt 0 ]; do
        case "$1" in
            --dependency|--app)
                pk_list=$1
                shift
                case "${1:-}" in
                    ''|-*) error "$pk_fn: $pk_list needs at least one name"; return 64 ;;
                esac
                continue
                ;;
            --)
                shift
                pk_list=--
                for pk_name in "$@"; do
                    _is_package_name "$pk_name" || { error "$pk_fn: invalid package name: \"$pk_name\""; return 64; }
                    pk_plain="$pk_plain $pk_name"
                done
                break
                ;;
            -*)
                _read_package_flag "$@"
                pk_status=$?
                if [ "$pk_status" -eq 1 ]; then
                    error "$pk_fn: unknown flag: $1"
                    return 64
                fi
                [ "$pk_status" -eq 0 ] || return 64
                shift "$_shtuff_shift"
                pk_list=""
                continue
                ;;
        esac
        _is_package_name "$1" || { error "$pk_fn: invalid name: \"$1\""; return 64; }
        case "$pk_list" in
            --dependency) pk_deps="$pk_deps $1" ;;
            --app) pk_apps="$pk_apps $1" ;;
            *) pk_plain="$pk_plain $1" ;;
        esac
        shift
    done
    if [ -z "$pk_deps$pk_apps$pk_plain" ]; then
        error "$pk_fn: name a dependency, an app, or packages"
        return 64
    fi
    if [ -n "$pk_installer" ] && ! _is_app_installer "$pk_installer"; then
        error "$pk_fn: unknown installer: $pk_installer"
        return 64
    fi
    _check_package_flags || return 64

    # Pass 1 checks every item before anything is installed: unknown names, platform
    # support, and whether sudo is needed. Pass 2 does the work.
    for pk_pass in 1 2; do
        for pk_name in $pk_deps; do
            _resolve_packages "$pk_fn" dependency "$pk_name" "$pk_installer" "$((pk_pass - 1))" || return
            if [ "$pk_pass" -eq 1 ]; then
                _needs_sudo "$_shtuff_pkg_installer" && pk_sudo="${pk_sudo:-$(_get_installer_command "$_shtuff_pkg_installer")}"
            else
                _change_package_item "$pk_name" " ($(_join_with_commas "$_shtuff_pkg_packages"))" \
                    "$_shtuff_pkg_installer" "$_shtuff_pkg_packages" || pk_status=1
            fi
        done
        for pk_name in $pk_apps; do
            _resolve_packages "$pk_fn" app "$pk_name" "$pk_installer" "$((pk_pass - 1))" || return
            if [ "$pk_pass" -eq 1 ]; then
                _needs_sudo "$_shtuff_pkg_installer" && pk_sudo="${pk_sudo:-$(_get_installer_command "$_shtuff_pkg_installer")}"
            else
                _change_package_item "$pk_name" " ($(_join_with_commas "$_shtuff_pkg_packages"))" \
                    "$_shtuff_pkg_installer" "$_shtuff_pkg_packages" || pk_status=1
            fi
        done
        if [ -n "$pk_plain" ]; then
            _resolve_packages "$pk_fn" plain "$pk_plain" "$pk_installer" "$((pk_pass - 1))" || return
            if [ "$pk_pass" -eq 1 ]; then
                _needs_sudo "$_shtuff_pkg_installer" && pk_sudo="${pk_sudo:-$(_get_installer_command "$_shtuff_pkg_installer")}"
            else
                _change_package_item "$(_join_with_commas "$_shtuff_pkg_packages")" "" \
                    "$_shtuff_pkg_installer" "$_shtuff_pkg_packages" || pk_status=1
            fi
        fi
        if [ "$pk_pass" -eq 1 ] && [ -n "$pk_sudo" ] && [ "$pk_dry" -eq 0 ]; then
            _check_sudo "$pk_fn" "$pk_sudo" || return 3
        fi
    done
    return "$pk_status"
}

# The work of update, upgrade, and clean (spec 006).
# Usage: _maintain_packages update|upgrade|clean ARGS...
_maintain_packages() {
    local pk_fn=$1 pk_installer="" pk_style="" pk_display="" pk_pending="" pk_success=""
    local pk_failure="" pk_interactive=0 pk_dry=0 pk_mode pk_orphans=0 pk_status
    local pk_doing pk_done pk_what _shtuff_shift
    shift
    while [ $# -gt 0 ]; do
        if [ "$1" = --remove-orphans ] && [ "$pk_fn" = clean ]; then
            pk_orphans=1
            shift
            continue
        fi
        _read_package_flag "$@"
        pk_status=$?
        if [ "$pk_status" -eq 1 ]; then
            case "$1" in
                -*) error "$pk_fn: unknown flag: $1" ;;
                *) error "$pk_fn: takes no arguments, got \"$1\"" ;;
            esac
            return 64
        fi
        [ "$pk_status" -eq 0 ] || return 64
        shift "$_shtuff_shift"
    done
    if [ -n "$pk_installer" ]; then
        if ! _is_app_installer "$pk_installer" || [ "$pk_installer" = cask ]; then
            error "$pk_fn: unknown installer: $pk_installer"
            return 64
        fi
    fi
    _check_package_flags || return 64

    if [ -z "$pk_installer" ]; then
        if ! _find_system_manager; then
            error "$pk_fn: no supported package manager found"
            return 2
        fi
        pk_installer=$_shtuff_pkg_system
    elif ! _is_installer_present "$pk_installer"; then
        error "$pk_fn: $pk_installer is not available here"
        return 2
    fi
    if ! _is_operation_supported "$pk_installer" "$pk_fn"; then
        error "$pk_fn: $pk_installer has nothing to $pk_fn"
        return 2
    fi
    if [ "$pk_orphans" -eq 1 ] && ! _is_operation_supported "$pk_installer" orphans; then
        warn "clean: $pk_installer cannot remove orphans; cleaning the package cache only"
        pk_orphans=0
    fi

    case "$pk_fn" in
        update) pk_doing=Updating; pk_done=Updated; pk_what="package index" ;;
        upgrade) pk_doing=Upgrading; pk_done=Upgraded; pk_what=packages ;;
        *) pk_doing=Cleaning; pk_done=Cleaned; pk_what="package cache" ;;
    esac
    [ "$pk_orphans" -eq 0 ] || pk_what="$pk_what and orphans"

    if [ "$pk_dry" -eq 1 ]; then
        if [ "$pk_fn" = clean ]; then
            info "Dry run: would clean the $pk_what with $pk_installer: $(_clean_package_cache --print "$pk_installer" "$pk_orphans")"
        else
            info "Dry run: would $pk_fn the $pk_what with $pk_installer: $(_run_package_command --print "$pk_installer" "$pk_fn")"
        fi
        return 0
    fi
    if _needs_sudo "$pk_installer"; then
        _check_sudo "$pk_fn" "$(_get_installer_command "$pk_installer")" || return 3
    fi
    if [ "$pk_fn" = clean ]; then
        set -- _clean_package_cache "$pk_installer" "$pk_orphans"
    else
        set -- _run_package_command "$pk_installer" "$pk_fn"
    fi
    _run_package_step "${pk_pending:-$pk_doing $pk_what}" "${pk_success:-$pk_done $pk_what}" \
        "${pk_failure:-Failed to $pk_fn $pk_what}" "$@"
}

# Stores a definition for dependency or app. Usage: _define_packages KIND NAME ARGS...
_define_packages() {
    local dp_kind=$1 dp_name=$2 dp_flag="" dp_word dp_order="" dp_prefer="" dp_default=""
    local dp_have_default=0 dp_store dp_prefix
    # shellcheck disable=SC2034 # The lists are read through eval, by installer name.
    local dp_l_apt="" dp_l_dnf="" dp_l_yum="" dp_l_pacman="" dp_l_zypper="" dp_l_apk="" dp_l_pkg=""
    # shellcheck disable=SC2034 # As above.
    local dp_l_brew="" dp_l_flatpak="" dp_l_snap="" dp_l_cask=""
    shift 2
    while [ $# -gt 0 ]; do
        case "$1" in
            --prefer)
                if [ "$dp_kind" != dependency ]; then
                    error "$dp_kind: unknown flag: $1"
                    return 64
                fi
                if [ $# -lt 2 ] || ! _is_system_installer "$2"; then
                    error "$dp_kind: --prefer needs one of: apt dnf yum pacman zypper apk pkg brew"
                    return 64
                fi
                dp_prefer=$2
                dp_flag=""
                shift 2
                continue
                ;;
            --)
                if [ "$dp_kind" != dependency ]; then
                    error "app: takes no default list; name each installer"
                    return 64
                fi
                shift
                for dp_word in "$@"; do
                    _is_package_name "$dp_word" || { error "$dp_kind: invalid package name: \"$dp_word\""; return 64; }
                    dp_default="$dp_default $dp_word"
                done
                dp_have_default=1
                break
                ;;
            --*)
                dp_word=${1#--}
                if { [ "$dp_kind" = dependency ] && ! _is_system_installer "$dp_word"; } ||
                    ! _is_app_installer "$dp_word"; then
                    error "$dp_kind: unknown flag: $1"
                    return 64
                fi
                dp_flag=$dp_word
                case " $dp_order " in
                    *" $dp_word "*) ;;
                    *) dp_order="$dp_order $dp_word" ;;
                esac
                shift
                case "${1:-}" in
                    ''|-*) error "$dp_kind: --$dp_flag needs at least one package"; return 64 ;;
                esac
                continue
                ;;
        esac
        if [ -z "$dp_flag" ] || ! _is_package_name "$1"; then
            error "$dp_kind: unexpected value \"$1\"; package names follow an installer flag"
            return 64
        fi
        eval "dp_l_$dp_flag=\"\$dp_l_$dp_flag \$1\""
        shift
    done
    if [ -z "$dp_order" ] && [ -z "$dp_default" ]; then
        error "$dp_kind: $dp_name needs at least one package list"
        return 64
    fi
    [ "$dp_have_default" -eq 1 ] || dp_default=""

    # A new definition replaces the old one completely.
    case "$dp_kind" in dependency) dp_prefix=shtuff_dep ;; *) dp_prefix=shtuff_app ;; esac
    for dp_word in apt dnf yum pacman zypper apk pkg brew flatpak snap cask; do
        _unset_kv "${dp_prefix}_$dp_word" "$dp_name"
        eval "dp_store=\$dp_l_$dp_word"
        if [ -n "$dp_store" ]; then
            _set_kv "${dp_prefix}_$dp_word" "$dp_name" "${dp_store# }"
        fi
    done
    if [ "$dp_kind" = dependency ]; then
        _unset_kv shtuff_dep_default "$dp_name"
        _unset_kv shtuff_dep_prefer "$dp_name"
        [ -z "$dp_default" ] || _set_kv shtuff_dep_default "$dp_name" "${dp_default# }"
        [ -z "$dp_prefer" ] || _set_kv shtuff_dep_prefer "$dp_name" "$dp_prefer"
        _set_kv shtuff_dep_names "$dp_name" 1
    else
        _set_kv shtuff_app_order "$dp_name" "${dp_order# }"
        _set_kv shtuff_app_names "$dp_name" 1
    fi
    return 0
}

# Function: dependency
# Description: Defines a dependency: a named set of packages, with the package names for
#   each system package manager. Installing it installs every package in it.
# Arguments:
#   $1 - name (string, required): The dependency name. It comes first.
#   $@ - defaults (string, optional): After --, the package names for any manager
#        without its own list.
# Flags:
#   --apt, --dnf, --yum, --pacman, --zypper, --apk, --pkg, --brew NAMES...
#                       Package names for that manager
#   --prefer INSTALLER  Try this system manager first wherever it is present
# Returns:
#   0  - Defined
# Examples:
#   dependency web --apt apache2 curl --dnf httpd curl -- apache curl
#   dependency jq --prefer brew --brew jq -- jq
dependency() {
    if [ $# -eq 0 ] || ! _is_package_name "$1"; then
        error "dependency: a name is required first"
        return 64
    fi
    _define_packages dependency "$@"
}
_export dependency

# Function: app
# Description: Defines an app: an application with its name for each installer. The
#   order of the flags is the order of preference.
# Arguments:
#   $1 - name (string, required): The app name. It comes first.
# Flags:
#   --flatpak NAMES...  The app's name for Flatpak
#   --snap NAMES...     The app's name for Snap
#   --cask NAMES...     The app's Homebrew cask, used on macOS only
#   --brew, --apt, --dnf, --yum, --pacman, --zypper, --apk, --pkg NAMES...  The app's name for that manager
# Settings:
#   SHTUFF_APP_ORDER (installer names): Machine-wide order that wins over the definition.
# Returns:
#   0  - Defined
# Examples:
#   app firefox --flatpak org.mozilla.firefox --snap firefox --apt firefox
#   app firefox --cask firefox --flatpak org.mozilla.firefox
app() {
    if [ $# -eq 0 ] || ! _is_package_name "$1"; then
        error "app: a name is required first"
        return 64
    fi
    _define_packages app "$@"
}
_export app

# Function: install
# Description: Installs dependencies, apps, or plain package names, each as a task with
#   its own status lines. Every name is checked before anything is installed, and sudo
#   is checked before any indicator appears.
# Arguments:
#   $@ - packages (string, optional): Plain package names for the system manager.
# Flags:
#   --dependency NAMES...  Defined dependencies to install
#   --app NAMES...         Defined apps to install
#   --installer NAME       Preferred installer for this call
#   --interactive          Run the package manager in the foreground
#   --dry-run              Log what would be done, change nothing
#   --style, --display, --pending, --success, --failure  As for task
# Settings:
#   SHTUFF_DEPENDENCY_INSTALLER (system manager name): Machine-wide preferred installer.
#   SHTUFF_APP_ORDER (installer names): Machine-wide app installer order.
#   SHTUFF_PACKAGE_MODE (batch|each, default batch): One transaction, or one per package.
#   SHTUFF_INTERACTIVE (auto|on|off, default auto): on runs in the foreground.
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Installed (or a dry run)
#   1  - The package manager failed
#   2  - Not supported here: no installer, or no list for it
#   3  - Root is needed and sudo is missing or failed
# Examples:
#   install curl jq
#   install --dependency web db --app firefox
install() {
    _change_packages install "$@"
}
_export install

# Function: remove
# Description: Removes dependencies, apps, or plain package names. Takes the same flags
#   and settings as install.
# Arguments:
#   $@ - packages (string, optional): Plain package names for the system manager.
# Flags:
#   --dependency NAMES...  Defined dependencies to remove
#   --app NAMES...         Defined apps to remove
#   --installer NAME       Preferred installer for this call
#   --interactive          Run the package manager in the foreground
#   --dry-run              Log what would be done, change nothing
#   --style, --display, --pending, --success, --failure  As for task
# Settings:
#   SHTUFF_DEPENDENCY_INSTALLER, SHTUFF_APP_ORDER, SHTUFF_PACKAGE_MODE, SHTUFF_INTERACTIVE,
#   SHTUFF_DRY_RUN: As for install.
# Returns:
#   0  - Removed (or a dry run)
#   1  - The package manager failed
#   2  - Not supported here
#   3  - Root is needed and sudo is missing or failed
# Examples:
#   remove --dependency web
remove() {
    _change_packages remove "$@"
}
_export remove

# Function: update
# Description: Refreshes the package index of the system manager, or of --installer.
# Flags:
#   --installer NAME  Another installer, such as flatpak
#   --interactive     Run in the foreground
#   --dry-run         Log what would be done, change nothing
#   --style, --display, --pending, --success, --failure  As for task
# Settings:
#   SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.
# Returns:
#   0  - Updated (or a dry run)
#   1  - The package manager failed
#   2  - Not supported here
#   3  - Root is needed and sudo is missing or failed
# Examples:
#   update
update() {
    _maintain_packages update "$@"
}
_export update

# Function: upgrade
# Description: Upgrades what is installed through the system manager, or --installer.
# Flags:
#   --installer NAME  Another installer, such as flatpak or snap
#   --interactive     Run in the foreground
#   --dry-run         Log what would be done, change nothing
#   --style, --display, --pending, --success, --failure  As for task
# Settings:
#   SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.
# Returns:
#   0  - Upgraded (or a dry run)
#   1  - The package manager failed
#   2  - Not supported here
#   3  - Root is needed and sudo is missing or failed
# Examples:
#   upgrade
#   upgrade --installer flatpak
upgrade() {
    _maintain_packages upgrade "$@"
}
_export upgrade

# Function: clean
# Description: Removes cached package files of the system manager, or --installer, and
#   with --remove-orphans also the packages nothing needs anymore.
# Flags:
#   --remove-orphans  Also remove orphaned packages
#   --installer NAME  Another installer, such as flatpak
#   --interactive     Run in the foreground
#   --dry-run         Log what would be done, change nothing
#   --style, --display, --pending, --success, --failure  As for task
# Settings:
#   SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.
# Returns:
#   0  - Cleaned (or a dry run)
#   1  - The package manager failed
#   2  - Not supported here
#   3  - Root is needed and sudo is missing or failed
# Examples:
#   clean
#   clean --remove-orphans
clean() {
    _maintain_packages clean "$@"
}
_export clean

# Function: is_installed
# Description: Checks whether a package is installed, by its name for the system
#   package manager.
# Arguments:
#   $1 - package (string, required): The package name.
# Returns:
#   0  - Installed
#   1  - Not installed
#   2  - No supported package manager
# Examples:
#   if is_installed curl; then info "curl is here"; fi
is_installed() {
    if [ $# -ne 1 ] || ! _is_package_name "$1"; then
        error "is_installed: expected one package name"
        return 64
    fi
    if ! _find_system_manager; then
        error "is_installed: no supported package manager found"
        return 2
    fi
    _run_package_command "$_shtuff_pkg_system" query "$1" || return 1
}
_export is_installed

# Function: is_supported
# Description: Checks whether every named dependency has a package list for the system
#   package manager here, or a default list.
# Flags:
#   --dependency NAMES...  The dependencies to check
# Returns:
#   0  - Supported
#   1  - Not supported, or no supported package manager
# Examples:
#   if is_supported --dependency web; then install --dependency web; fi
is_supported() {
    local su_names="" su_name
    if [ "${1:-}" != --dependency ]; then
        error "is_supported: expected --dependency NAMES"
        return 64
    fi
    shift
    for su_name in "$@"; do
        _is_package_name "$su_name" || { error "is_supported: invalid name: \"$su_name\""; return 64; }
        su_names="$su_names $su_name"
    done
    if [ -z "$su_names" ]; then
        error "is_supported: --dependency needs at least one name"
        return 64
    fi
    for su_name in $su_names; do
        if [ -z "$(_get_kv shtuff_dep_names "$su_name")" ]; then
            error "is_supported: unknown dependency: $su_name"
            return 64
        fi
    done
    _find_system_manager || return 1
    for su_name in $su_names; do
        [ -n "$(_get_kv "shtuff_dep_$_shtuff_pkg_system" "$su_name")" ] ||
            [ -n "$(_get_kv shtuff_dep_default "$su_name")" ] || return 1
    done
    return 0
}
_export is_supported
