# shellcheck shell=bash
# bash flavor (bash 4.2 and newer, spec 001): the private primitives from spec 002, built on
# bash's own features. Loaded by the root file after the shared modules.

# One associative array holds every store. Its keys are "<store>|<key>": a store name
# has no "|", so the first "|" always splits them. The key order of each store is kept
# separately, one key per line, because associative arrays do not keep the order.
declare -gA _shtuff_kv_values=()
declare -gA _shtuff_kv_keys=()

# Checks the store name and key shared by the key-value primitives.
_check_kv_args() {
    case "$1" in
        ''|*[!A-Za-z0-9_]*)
            error "$2: invalid store name: '$1' (use letters, digits, and underscores)"
            return 64
            ;;
    esac
    case "$3" in
        *$'\n'*) error "$2: a key cannot contain a newline"; return 64 ;;
    esac
    return 0
}

_set_kv() {
    [ $# -eq 3 ] || { error "_set_kv: expected STORE KEY VALUE"; return 64; }
    _check_kv_args "$1" _set_kv "$2" || return 64
    local slot="$1|$2"
    if [ -z "${_shtuff_kv_values[$slot]+set}" ]; then
        _shtuff_kv_keys[$1]+="$2"$'\n'
    fi
    _shtuff_kv_values[$slot]=$3
}

_get_kv() {
    [ $# -eq 2 ] || { error "_get_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _get_kv "$2" || return 64
    local slot="$1|$2"
    [ -n "${_shtuff_kv_values[$slot]+set}" ] || return 1
    printf '%s\n' "${_shtuff_kv_values[$slot]}"
}

_unset_kv() {
    [ $# -eq 2 ] || { error "_unset_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _unset_kv "$2" || return 64
    local slot="$1|$2"
    [ -n "${_shtuff_kv_values[$slot]+set}" ] || return 0
    unset "_shtuff_kv_values[\$slot]"
    local line rest="${_shtuff_kv_keys[$1]}" kept=""
    while [ -n "$rest" ]; do
        line=${rest%%$'\n'*}
        rest=${rest#*$'\n'}
        [ "$line" = "$2" ] || kept+="$line"$'\n'
    done
    _shtuff_kv_keys[$1]=$kept
}

_list_kv_keys() {
    [ $# -eq 1 ] || { error "_list_kv_keys: expected STORE"; return 64; }
    _check_kv_args "$1" _list_kv_keys "" || return 64
    printf '%s' "${_shtuff_kv_keys[$1]}"
}

# Signals that can be trapped, by name without the SIG prefix (spec 002).
_is_trap_signal() {
    case "$1" in
        EXIT|HUP|INT|QUIT|ILL|TRAP|ABRT|BUS|FPE|USR1|SEGV|USR2|PIPE|ALRM|TERM|CHLD|CONT|TSTP|TTIN|TTOU|URG|XCPU|XFSZ|VTALRM|PROF|WINCH|SYS) return 0 ;;
    esac
    return 1
}

_get_trap() {
    [ $# -eq 1 ] || { error "_get_trap: expected SIGNAL"; return 64; }
    _is_trap_signal "$1" || { error "_get_trap: invalid signal name: $1"; return 64; }
    _shtuff_trap=""
    local listing listing_file
    # `trap -p` must run in this shell: a subshell does not always report the
    # caller's traps (INT was missing in a test). So its output goes through a file.
    listing_file=$(mktemp) || { error "_get_trap: could not create a temporary file"; return 1; }
    trap -p "$1" >"$listing_file"
    listing=$(<"$listing_file")
    rm -f "$listing_file"
    [ -n "$listing" ] || return 0
    # trap -p prints: trap -- 'command' SIGNAL. Let the shell undo its own quoting.
    eval "set -- $listing"
    _shtuff_trap=$3
    return 0
}

_set_trap() {
    [ $# -eq 2 ] || { error "_set_trap: expected SIGNAL COMMAND"; return 64; }
    _is_trap_signal "$1" || { error "_set_trap: invalid signal name: $1"; return 64; }
    # shellcheck disable=SC2064 # The command is meant to be stored as given.
    trap -- "$2" "$1"
}

_get_current_time() {
    if [ "${SHTUFF_LOG_TIMEZONE:-local}" = utc ]; then
        TZ=UTC0 _print_time
    else
        _print_time
    fi
}

# Prints the time with bash's built-in formatter (bash 4.2 and newer, spec 001).
_print_time() {
    printf '%(%Y-%m-%d %H:%M:%S %z)T\n' -1
}

_sleep_short() {
    sleep 0.1
}

_quiet_jobs() {
    local had_monitor=0 status
    case $- in *m*) had_monitor=1 ;; esac
    set +m
    "$@"
    status=$?
    [ "$had_monitor" -eq 1 ] && set -m
    return "$status"
}

# Reads a line with the typing hidden into _shtuff_secret, in the calling shell (spec
# 002). The caller (question --secret) saved the terminal and wrapped the signal traps.
# At a terminal the read runs in its own child, so a signal always ends it: bash would
# go on reading after a trap that does not exit, now with the typing shown.
# Returns 1 at the end of input, or when a signal ended the read.
_read_secret() {
    local line status
    _shtuff_secret=""
    if [[ -t 0 ]]; then
        line=$(IFS= read -rs line || exit 1; printf '%s.' "$line")
        status=$?
        line=${line%.}
    else
        IFS= read -r line
        status=$?
    fi
    (( status == 0 )) || return 1
    _shtuff_secret=$line
}

# Nothing to wrap in bash: shared functions run as written.
_wrap_exports() {
    return 0
}

# Nothing to restore in this shell: the user's code already runs with its own settings.
_restore_user_settings() {
    return 0
}
