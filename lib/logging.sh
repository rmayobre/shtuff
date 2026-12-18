# shellcheck shell=dash
# lib/logging.sh: logging (spec 003). Plain POSIX sh; only defines functions.
#
# Every message is written to the log file. With SHTUFF_LOG_TERMINAL=on it is also
# printed to SHTUFF_LOG_STREAM, in color when that stream is a terminal. The log file is
# chosen and checked once, in the initialization step of the root file (_start_logging).

# Reads a setting that must be one of a fixed list of words, and stores it in
# _shtuff_setting. A value that is not allowed is replaced by the default, with one
# warning per setting and value (Q9). The warning is recorded before it is logged, so
# a bad logging setting cannot make the warning call itself forever.
_read_setting() {
    local rs_name=$1 rs_default=$2 rs_value
    shift 2
    eval "rs_value=\${$rs_name:-}"
    if [ -z "$rs_value" ]; then
        _shtuff_setting=$rs_default
        return 0
    fi
    case " $* " in
        *" $rs_value "*)
            _shtuff_setting=$rs_value
            return 0
            ;;
    esac
    case "${_shtuff_warned_settings:-}" in
        *"<$rs_name=$rs_value>"*) ;;
        *)
            _shtuff_warned_settings="${_shtuff_warned_settings:-}<$rs_name=$rs_value>"
            warn "$rs_name is \"$rs_value\", which is not one of: $*; using ${rs_default:-the default}"
            ;;
    esac
    # Set last: the warning above reads other settings through this same variable.
    _shtuff_setting=$rs_default
    return 0
}

# Prints the rank of a level, from 1 (error) to 4 (debug).
_rank_level() {
    case "$1" in
        error) echo 1 ;;
        warn) echo 2 ;;
        info) echo 3 ;;
        *) echo 4 ;;
    esac
}

# Writes one message at a level: to the log file, and to the terminal when it is on.
# After a failed write to the file, messages also go to the log stream, so nothing is
# lost (spec 003).
_write_log() {
    local wl_level=$1 wl_label wl_color wl_line wl_stream wl_terminal
    shift
    _read_setting SHTUFF_LOG_LEVEL info error warn info debug
    [ "$(_rank_level "$wl_level")" -le "$(_rank_level "$_shtuff_setting")" ] || return 0

    case "$wl_level" in
        error) wl_label=ERROR; wl_color='\033[0;31m' ;;
        warn) wl_label=WARN; wl_color='\033[0;33m' ;;
        info) wl_label=INFO; wl_color='\033[0;32m' ;;
        *) wl_label=DEBUG; wl_color='\033[0;36m' ;;
    esac
    _read_setting SHTUFF_LOG_TIMEZONE local local utc
    wl_line="$(SHTUFF_LOG_TIMEZONE=$_shtuff_setting _get_current_time) [$wl_label] $*"

    if [ -n "${SHTUFF_LOG_PATH:-}" ] && [ "${_shtuff_log_failed:-0}" -eq 0 ]; then
        if ! { printf '%s\n' "$wl_line" >>"$SHTUFF_LOG_PATH"; } 2>/dev/null; then
            _shtuff_log_failed=1
            _print_to_stream "shtuff: could not write to the log file $SHTUFF_LOG_PATH; messages now go to the terminal"
            # The note at the end of the script rides on the exit trap (spec 003).
            _read_setting SHTUFF_TASK_TRAP chain chain own off
            _install_task_traps "$_shtuff_setting"
        fi
    fi

    _read_setting SHTUFF_LOG_TERMINAL off on off
    wl_terminal=$_shtuff_setting
    if [ "$wl_terminal" = on ] || [ "${_shtuff_log_failed:-0}" -eq 1 ] || [ "${_shtuff_force_terminal:-0}" -eq 1 ]; then
        _read_setting SHTUFF_LOG_STREAM stderr stderr stdout
        wl_stream=$_shtuff_setting
        if [ "$wl_stream" = stdout ]; then
            if [ -t 1 ]; then printf "$wl_color%s\\033[0m\\n" "$wl_line"; else printf '%s\n' "$wl_line"; fi
        else
            if [ -t 2 ]; then printf "$wl_color%s\\033[0m\\n" "$wl_line" >&2; else printf '%s\n' "$wl_line" >&2; fi
        fi
    fi
    return 0
}

# Prints a line to the log stream, whatever SHTUFF_LOG_TERMINAL says. Used when the log
# file cannot hold the message (spec 003).
_print_to_stream() {
    if [ "${SHTUFF_LOG_STREAM:-stderr}" = stdout ]; then
        printf '%s\n' "$1"
    else
        printf '%s\n' "$1" >&2
    fi
}

# Checks a log call's arguments; a call with no message is a usage error (spec 005).
_check_log_message() {
    [ "$2" -gt 0 ] && return 0
    error "$1: a message is required"
    return 64
}

# Function: error
# Description: Logs a message at the error level. It never stops the script.
# Arguments:
#   $@ - message (string, required): The message. Several arguments are joined with spaces.
# Settings:
#   SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
#   SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
#   SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
#   SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.
# Globals:
#   SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.
# Returns:
#   0 - Logged, or skipped because of the level
# Examples:
#   error "Could not reach the server"
error() {
    _check_log_message error $# || return 64
    _write_log error "$@"
}
_export error

# Function: warn
# Description: Logs a message at the warn level.
# Arguments:
#   $@ - message (string, required): The message. Several arguments are joined with spaces.
# Settings:
#   SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
#   SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
#   SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
#   SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.
# Globals:
#   SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.
# Returns:
#   0 - Logged, or skipped because of the level
# Examples:
#   warn "No config found, using defaults"
warn() {
    _check_log_message warn $# || return 64
    _write_log warn "$@"
}
_export warn

# Function: info
# Description: Logs a message at the info level.
# Arguments:
#   $@ - message (string, required): The message. Several arguments are joined with spaces.
# Settings:
#   SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
#   SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
#   SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
#   SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.
# Globals:
#   SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.
# Returns:
#   0 - Logged, or skipped because of the level
# Examples:
#   info "Installed version $version"
info() {
    _check_log_message info $# || return 64
    _write_log info "$@"
}
_export info

# Function: debug
# Description: Logs a message at the debug level, shown only with SHTUFF_LOG_LEVEL=debug.
# Arguments:
#   $@ - message (string, required): The message. Several arguments are joined with spaces.
# Settings:
#   SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
#   SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
#   SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
#   SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.
# Globals:
#   SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.
# Returns:
#   0 - Logged, or skipped because of the level
# Examples:
#   debug "Resolved path: $path"
debug() {
    _check_log_message debug $# || return 64
    _write_log debug "$@"
}
_export debug

# --- Choosing and checking the log file (initialization) ----------------------

# Prints "<owner uid> <mode>" for a path. GNU and BusyBox stat take -c; BSD stat on
# macOS (and, for now, other Unix systems) takes -f. A platform shim (spec 002).
_get_path_owner_mode() {
    case "$SHTUFF_PLATFORM" in
        linux) stat -c '%u %a' "$1" 2>/dev/null ;;
        *) stat -f '%u %Lp' "$1" 2>/dev/null ;;
    esac
}

# Chooses the log file, creates its folder, checks it, and sets SHTUFF_LOG_PATH. On a
# problem it prints the reason to the log stream and returns 1, and the root file then
# stops the script (spec 003). Runs in a dry run too.
_start_logging() {
    local sl_dir sl_file sl_uid sl_found
    if [ -n "${SHTUFF_LOG_FILE:-}" ]; then
        case "$SHTUFF_LOG_FILE" in
            /*) sl_file=$SHTUFF_LOG_FILE ;;
            *) sl_file=$(pwd -P)/$SHTUFF_LOG_FILE ;;
        esac
        sl_dir=$(dirname -- "$sl_file")
        if ! mkdir -p -- "$sl_dir" 2>/dev/null || [ ! -d "$sl_dir" ]; then
            _print_to_stream "shtuff: cannot use the log file $sl_file: could not create the folder $sl_dir"
            return 1
        fi
        sl_file=$(cd -- "$sl_dir" && pwd -P)/$(basename -- "$sl_file")
    else
        sl_uid=$(id -u)
        sl_dir=${TMPDIR:-/tmp}
        sl_dir=${sl_dir%/}/shtuff-$sl_uid
        if [ ! -d "$sl_dir" ]; then
            if ! (umask 077 && mkdir -p -- "$sl_dir") 2>/dev/null; then
                _print_to_stream "shtuff: cannot use the log folder $sl_dir: could not create it"
                return 1
            fi
            chmod 700 "$sl_dir" 2>/dev/null
        fi
        sl_found=$(_get_path_owner_mode "$sl_dir")
        if [ "${sl_found%% *}" != "$sl_uid" ]; then
            _print_to_stream "shtuff: cannot use the log folder $sl_dir: it belongs to another user"
            return 1
        fi
        if [ "${sl_found#* }" != 700 ]; then
            _print_to_stream "shtuff: cannot use the log folder $sl_dir: it must be open only to its owner (mode 700), but its mode is ${sl_found#* }"
            return 1
        fi
        sl_file=$sl_dir/$(date '+%Y%m%d-%H%M%S')-$$.log
    fi
    if ! { : >>"$sl_file"; } 2>/dev/null; then
        _print_to_stream "shtuff: cannot use the log file $sl_file: it cannot be written"
        return 1
    fi
    SHTUFF_LOG_PATH=$sl_file
    _shtuff_log_failed=0
    return 0
}
