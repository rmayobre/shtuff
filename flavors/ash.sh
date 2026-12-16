# shellcheck shell=dash
# ash flavor: the basic POSIX flavor (spec 002). It covers dash, BusyBox ash, any other
# POSIX shell, and bash or zsh that are too old (spec 001). Plain POSIX sh plus `local`.
# Loaded by the root file after the shared modules.

_shtuff_newline='
'

# Checks the store name and key shared by the key-value primitives.
_check_kv_args() {
    case "$1" in
        ''|*[!A-Za-z0-9_]*)
            error "$2: invalid store name: '$1' (use letters, digits, and underscores)"
            return 64
            ;;
    esac
    case "$3" in
        *"$_shtuff_newline"*) error "$2: a key cannot contain a newline"; return 64 ;;
    esac
    return 0
}

# Key-value store without arrays (spec 002). Each store keeps its keys, one per line,
# in _shtuff_kvk_<store>. A key's line number N names the variable that holds its
# value, _shtuff_kvv_<store>_N. Store names are checked, so the names are safe to build.

# Sets _shtuff_kv_found to the line number of a key in a store (0 if missing), and
# _shtuff_kv_count to the number of keys.
_find_kv_key() {
    local rest line
    eval "rest=\${_shtuff_kvk_$1-}"
    _shtuff_kv_found=0
    _shtuff_kv_count=0
    while [ -n "$rest" ]; do
        line=${rest%%"$_shtuff_newline"*}
        rest=${rest#*"$_shtuff_newline"}
        _shtuff_kv_count=$((_shtuff_kv_count + 1))
        if [ "$_shtuff_kv_found" -eq 0 ] && [ "$line" = "$2" ]; then
            _shtuff_kv_found=$_shtuff_kv_count
        fi
    done
}

_set_kv() {
    [ $# -eq 3 ] || { error "_set_kv: expected STORE KEY VALUE"; return 64; }
    _check_kv_args "$1" _set_kv "$2" || return 64
    _find_kv_key "$1" "$2"
    if [ "$_shtuff_kv_found" -eq 0 ]; then
        _shtuff_kv_found=$((_shtuff_kv_count + 1))
        eval "_shtuff_kvk_$1=\${_shtuff_kvk_$1-}\$2\$_shtuff_newline"
    fi
    eval "_shtuff_kvv_$1_$_shtuff_kv_found=\$3"
}

_get_kv() {
    [ $# -eq 2 ] || { error "_get_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _get_kv "$2" || return 64
    _find_kv_key "$1" "$2"
    [ "$_shtuff_kv_found" -gt 0 ] || return 1
    eval "printf '%s\n' \"\$_shtuff_kvv_$1_$_shtuff_kv_found\""
}

# Removes a key. The key list and the value variables change in this one code path:
# every later value moves down one number, so line numbers and variables stay in step.
_unset_kv() {
    [ $# -eq 2 ] || { error "_unset_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _unset_kv "$2" || return 64
    _find_kv_key "$1" "$2"
    [ "$_shtuff_kv_found" -gt 0 ] || return 0
    local rest line kept="" number=0
    eval "rest=\$_shtuff_kvk_$1"
    while [ -n "$rest" ]; do
        line=${rest%%"$_shtuff_newline"*}
        rest=${rest#*"$_shtuff_newline"}
        number=$((number + 1))
        if [ "$number" -eq "$_shtuff_kv_found" ]; then
            continue
        fi
        kept="$kept$line$_shtuff_newline"
        if [ "$number" -gt "$_shtuff_kv_found" ]; then
            eval "_shtuff_kvv_$1_$((number - 1))=\$_shtuff_kvv_$1_$number"
        fi
    done
    unset "_shtuff_kvv_$1_$_shtuff_kv_count"
    eval "_shtuff_kvk_$1=\$kept"
}

_list_kv_keys() {
    [ $# -eq 1 ] || { error "_list_kv_keys: expected STORE"; return 64; }
    _check_kv_args "$1" _list_kv_keys "" || return 64
    eval "printf '%s' \"\${_shtuff_kvk_$1-}\""
}

# Signals that can be trapped, by name without the SIG prefix (spec 002).
_is_trap_signal() {
    case "$1" in
        EXIT|HUP|INT|QUIT|ILL|TRAP|ABRT|BUS|FPE|USR1|SEGV|USR2|PIPE|ALRM|TERM|CHLD|CONT|TSTP|TTIN|TTOU|URG|XCPU|XFSZ|VTALRM|PROF|WINCH|SYS) return 0 ;;
    esac
    return 1
}

# Receives one line of `trap` output, rewritten to call this function, and keeps the
# command when the signal matches. Shells print EXIT as EXIT or 0, and some add SIG.
_collect_trap() {
    [ "$1" = -- ] && shift
    case "$2" in
        "$_shtuff_trap_wanted"|"SIG$_shtuff_trap_wanted") _shtuff_trap=$1 ;;
        0) [ "$_shtuff_trap_wanted" = EXIT ] && _shtuff_trap=$1 ;;
    esac
}

_get_trap() {
    [ $# -eq 1 ] || { error "_get_trap: expected SIGNAL"; return 64; }
    _is_trap_signal "$1" || { error "_get_trap: invalid signal name: $1"; return 64; }
    _shtuff_trap=""
    local listing listing_file
    # `trap` must run in this shell: a subshell starts with no traps, and dash does not
    # support POSIX's special case for $(trap). So its output goes through a file.
    listing_file=$(mktemp) || { error "_get_trap: could not create a temporary file"; return 1; }
    trap >"$listing_file"
    listing=$(cat "$listing_file")
    rm -f "$listing_file"
    [ -n "$listing" ] || return 0
    _shtuff_trap_wanted=$1
    # Each entry reads: trap -- 'command' SIGNAL. Running it with trap replaced by
    # _collect_trap lets the shell undo its own quoting.
    eval "$(printf '%s\n' "$listing" | sed 's/^trap /_collect_trap /')"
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
        date -u '+%Y-%m-%d %H:%M:%S %z'
    else
        date '+%Y-%m-%d %H:%M:%S %z'
    fi
}

# Sleeps about a tenth of a second. The first call finds out whether this sleep
# accepts fractions; BusyBox builds without them fail at once, and get 1 second.
_sleep_short() {
    case "${_shtuff_sleep_seconds:-}" in
        '')
            if sleep 0.1 2>/dev/null; then
                _shtuff_sleep_seconds=0.1
            else
                _shtuff_sleep_seconds=1
                sleep 1
            fi
            ;;
        *) sleep "$_shtuff_sleep_seconds" ;;
    esac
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

# Reads a line with the typing hidden. ash has no read -s, so it turns echo off with
# stty and restores the terminal afterwards. Restoring on Ctrl-C is added with the
# prompts (spec 008). Without a terminal there is nothing to hide.
# Puts back the INT, TERM, and HUP traps saved by _read_secret. An empty saved trap
# means there was none.
_put_back_traps() {
    if [ -n "$1" ]; then _set_trap INT "$1"; else trap - INT; fi
    if [ -n "$2" ]; then _set_trap TERM "$2"; else trap - TERM; fi
    if [ -n "$3" ]; then _set_trap HUP "$3"; else trap - HUP; fi
}

# Runs when a signal arrives during a hidden read: restores the terminal and the traps,
# then ends with the code of that signal. _read_secret runs inside a command
# substitution (question --secret), so this ends only that subshell; the script itself
# got the same Ctrl-C or hangup and reacts with its own traps.
# Usage: _end_secret_read SIGNAL OLD_INT OLD_TERM OLD_HUP
_end_secret_read() {
    eval "$_shtuff_secret_restore"
    _put_back_traps "$2" "$3" "$4"
    case "$1" in
        HUP) exit 129 ;;
        INT) exit 130 ;;
        *) exit 143 ;;
    esac
}

_read_secret() {
    local line saved status old_int old_term old_hup
    if [ -t 0 ]; then
        saved=$(stty -g)
        # Ctrl-C, a hangup, or TERM while the typing is hidden must not leave the
        # terminal silent (spec 008). The traps put the terminal back and the caller's
        # own traps back (see _end_secret_read).
        _get_trap INT; old_int=$_shtuff_trap
        _get_trap TERM; old_term=$_shtuff_trap
        _get_trap HUP; old_hup=$_shtuff_trap
        _shtuff_secret_restore="stty '$saved'; printf '\\n' >&2"
        _set_trap INT "_end_secret_read INT \"\$old_int\" \"\$old_term\" \"\$old_hup\""
        _set_trap TERM "_end_secret_read TERM \"\$old_int\" \"\$old_term\" \"\$old_hup\""
        _set_trap HUP "_end_secret_read HUP \"\$old_int\" \"\$old_term\" \"\$old_hup\""
        stty -echo
        # The read runs in its own child: BusyBox ash holds a trap until its read
        # builtin returns, so Ctrl-C would wait for Enter. The child ends at once on
        # Ctrl-C, and the traps above run while this shell waits for it.
        line=$(
            IFS= read -r line || [ -n "$line" ] || exit 1
            printf '%s.' "$line"
        )
        status=$?
        line=${line%.}
        stty "$saved"
        _put_back_traps "$old_int" "$old_term" "$old_hup"
    else
        IFS= read -r line
        status=$?
    fi
    [ "$status" -eq 0 ] || return 1
    printf '%s\n' "$line"
}

# Nothing to wrap in a POSIX shell: shared functions run as written. A zsh older than
# 5.0 also uses this flavor (spec 001), and still needs every shared function to run in
# sh emulation (spec 002), so in zsh the functions are wrapped as in the zsh flavor.
# The zsh-only code is inside eval, so that other shells never parse it.
_wrap_exports() {
    [ -n "${ZSH_VERSION:-}" ] || return 0
    eval 'setopt localoptions shwordsplit'
    local name
    for name in ${_shtuff_exports:-}; do
        eval "_shtuff_body=\$(functions $name 2>/dev/null)" || continue
        [ -n "$_shtuff_body" ] || continue
        eval "$(printf '%s\n' "$_shtuff_body" | sed "1s/^$name /_impl_$name /")"
        eval "$name() { _run_posix _impl_$name \"\$@\"; }"
    done
    unset _shtuff_body
}

# zsh older than 5.0 only: runs a function in sh emulation, which ends when this returns.
_run_posix() {
    eval 'emulate -L sh'
    "$@"
}

# Nothing to restore in this shell: the user's code already runs with its own settings.
_restore_user_settings() {
    return 0
}
