# zsh flavor (zsh 5.0 and newer): the private primitives from spec 002, as native zsh.
# Loaded by the root file after the shared modules. These functions are not wrapped in
# sh emulation. Shared code calls them while sh emulation is on, so each one starts
# with `emulate -L zsh` to run as native zsh until it returns.

zmodload -F zsh/datetime b:strftime p:EPOCHSECONDS 2>/dev/null

# One associative array holds every store. Its keys are "<store>|<key>": a store name
# has no "|", so the first "|" always splits them. The key order of each store is kept
# separately, one key per line, because associative arrays do not keep the order.
typeset -gA _shtuff_kv_values
typeset -gA _shtuff_kv_keys

# Checks the store name and key shared by the key-value primitives.
_check_kv_args() {
    emulate -L zsh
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
    emulate -L zsh
    [ $# -eq 3 ] || { error "_set_kv: expected STORE KEY VALUE"; return 64; }
    _check_kv_args "$1" _set_kv "$2" || return 64
    local slot="$1|$2"
    if (( ! ${+_shtuff_kv_values[$slot]} )); then
        _shtuff_kv_keys[$1]+="$2"$'\n'
    fi
    _shtuff_kv_values[$slot]=$3
}

_get_kv() {
    emulate -L zsh
    [ $# -eq 2 ] || { error "_get_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _get_kv "$2" || return 64
    local slot="$1|$2"
    (( ${+_shtuff_kv_values[$slot]} )) || return 1
    print -r -- "${_shtuff_kv_values[$slot]}"
}

_unset_kv() {
    emulate -L zsh
    [ $# -eq 2 ] || { error "_unset_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _unset_kv "$2" || return 64
    local slot="$1|$2"
    (( ${+_shtuff_kv_values[$slot]} )) || return 0
    # unset cannot name every key (a "]" in it breaks the subscript), so rebuild the
    # array without this one. Stores are small (spec 002).
    local -A kept_values
    local name
    for name in "${(@k)_shtuff_kv_values}"; do
        [[ $name == "$slot" ]] || kept_values[$name]=${_shtuff_kv_values[$name]}
    done
    _shtuff_kv_values=()
    for name in "${(@k)kept_values}"; do
        _shtuff_kv_values[$name]=${kept_values[$name]}
    done
    local line rest="${_shtuff_kv_keys[$1]}" kept=""
    while [[ -n $rest ]]; do
        line=${rest%%$'\n'*}
        rest=${rest#*$'\n'}
        [[ $line == "$2" ]] || kept+="$line"$'\n'
    done
    _shtuff_kv_keys[$1]=$kept
}

_list_kv_keys() {
    emulate -L zsh
    [ $# -eq 1 ] || { error "_list_kv_keys: expected STORE"; return 64; }
    _check_kv_args "$1" _list_kv_keys "" || return 64
    print -rn -- "${_shtuff_kv_keys[$1]}"
}

# Signals that can be trapped, by name without the SIG prefix (spec 002).
_is_trap_signal() {
    emulate -L zsh
    case "$1" in
        EXIT|HUP|INT|QUIT|ILL|TRAP|ABRT|BUS|FPE|USR1|SEGV|USR2|PIPE|ALRM|TERM|CHLD|CONT|TSTP|TTIN|TTOU|URG|XCPU|XFSZ|VTALRM|PROF|WINCH|SYS) return 0 ;;
    esac
    return 1
}

_get_trap() {
    emulate -L zsh
    [ $# -eq 1 ] || { error "_get_trap: expected SIGNAL"; return 64; }
    _is_trap_signal "$1" || { error "_get_trap: invalid signal name: $1"; return 64; }
    _shtuff_trap=""
    # A zsh function cannot see or change the script's own EXIT trap, so the framework
    # keeps its EXIT command itself and runs it from the zshexit hook (see _set_trap).
    if [[ $1 == EXIT ]]; then
        _shtuff_trap=${_shtuff_zsh_exit_command:-}
        return 0
    fi
    local listing listing_file
    # `trap` must run in this shell: in a subshell zsh lists no traps. So its output
    # goes through a file.
    listing_file=$(mktemp) || { error "_get_trap: could not create a temporary file"; return 1; }
    trap >"$listing_file"
    listing=$(<"$listing_file")
    rm -f "$listing_file"
    local line
    for line in "${(@f)listing}"; do
        # Each line reads: trap -- 'command' SIGNAL. Let the shell undo its own quoting.
        local -a words
        words=("${(@Q)${(z)line}}")
        if [[ ${words[1]} == trap && ${words[-1]} == "$1" ]]; then
            _shtuff_trap=${words[3]}
            return 0
        fi
    done
    return 0
}

_set_trap() {
    emulate -L zsh
    [ $# -eq 2 ] || { error "_set_trap: expected SIGNAL COMMAND"; return 64; }
    _is_trap_signal "$1" || { error "_set_trap: invalid signal name: $1"; return 64; }
    # Without POSIX_TRAPS, an EXIT trap set inside a function would run when the
    # function returns instead of when the script exits. emulate -L turns on
    # LOCAL_TRAPS, which would undo the trap when this function returns.
    # A zsh function cannot set the script's EXIT trap: inside a function, EXIT means the
    # end of that function. So EXIT is kept here and run from the zshexit hook, which
    # zsh runs when the shell or subshell exits. Limit: zsh runs the script's own EXIT
    # trap before that hook, and the framework cannot replace it.
    if [[ $1 == EXIT ]]; then
        if [[ $2 == - ]]; then
            _shtuff_zsh_exit_command=""
        else
            _shtuff_zsh_exit_command=$2
            (( ${zshexit_functions[(Ie)_run_zsh_exit_command]} )) || zshexit_functions+=(_run_zsh_exit_command)
        fi
        return 0
    fi
    unsetopt localtraps
    trap -- "$2" "$1"
}

_get_current_time() {
    emulate -L zsh
    if [[ ${SHTUFF_LOG_TIMEZONE:-local} == utc ]]; then
        local TZ=UTC0
        strftime '%Y-%m-%d %H:%M:%S %z' "$EPOCHSECONDS"
    else
        strftime '%Y-%m-%d %H:%M:%S %z' "$EPOCHSECONDS"
    fi
}

_sleep_short() {
    emulate -L zsh
    sleep 0.1
}

_quiet_jobs() {
    emulate -L zsh
    setopt localoptions no_monitor no_notify
    "$@"
}

# Reads a line with the typing hidden into _shtuff_secret, in the calling shell (spec
# 002). zsh's read -s does not turn echo back on before the script's own INT trap runs,
# so the caller (question --secret) saves the terminal and wraps the signal traps.
# At a terminal the read runs in its own child, so a signal always ends it: zsh would
# go on reading after a trap that does not exit, now with the typing shown.
# Returns 1 at the end of input, or when a signal ended the read.
_read_secret() {
    emulate -L zsh
    local line code
    _shtuff_secret=""
    if [[ -t 0 ]]; then
        line=$(IFS= read -rs line || exit 1; print -rn -- "$line.")
        code=$?
        line=${line%.}
    else
        IFS= read -r line
        code=$?
    fi
    (( code == 0 )) || return 1
    _shtuff_secret=$line
}

# The zshexit hook that runs the EXIT command kept by _set_trap.
_run_zsh_exit_command() {
    [[ -n ${_shtuff_zsh_exit_command:-} ]] && eval "$_shtuff_zsh_exit_command"
}

# Runs a function in sh emulation (spec 002). The emulation ends when this returns.
# The outermost call saves the user's own options first, so that task and async can
# restore them for the user's command (spec 002, boundary rule).
_run_posix() {
    if (( ! ${_shtuff_posix_depth:-0} )); then
        typeset -gA _shtuff_user_options
        _shtuff_user_options=("${(@kv)options}")
    fi
    (( _shtuff_posix_depth = ${_shtuff_posix_depth:-0} + 1 ))
    {
        emulate -L sh
        # emulate -L also turns on LOCAL_TRAPS, which would undo every trap a shared
        # function sets when it returns.
        unsetopt localtraps
        "$@"
    } always {
        (( _shtuff_posix_depth-- ))
    }
}

# Restores the user's own options, saved by _run_posix. Used in the background process
# of async just before the user's command runs, so user code runs as native zsh.
_restore_user_settings() {
    (( ${+_shtuff_user_options} )) || return 0
    # The loop must run as native zsh: under sh emulation the option values read back
    # empty. Not "emulate -L": LOCAL_OPTIONS would undo the restore when this returns.
    # Every option is set from the saved values below, so nothing of "emulate zsh"
    # remains, except that a user who keeps LOCAL_OPTIONS on gets sh emulation back.
    emulate zsh
    local name
    for name in "${(@k)_shtuff_user_options}"; do
        options[$name]=${_shtuff_user_options[$name]} 2>/dev/null
    done
    return 0
}

# Wraps every function recorded by _export so it runs through _run_posix, except the
# functions this flavor overrides, which are native zsh code.
_wrap_exports() {
    emulate -L zsh
    local name
    for name in ${=_shtuff_exports}; do
        (( ${+functions[$name]} )) || continue
        (( ${_shtuff_zsh_overrides[(Ie)$name]} )) && continue
        functions[_impl_$name]=${functions[$name]}
        eval "$name() { _run_posix _impl_$name \"\$@\"; }"
    done
}

# Shared functions this flavor replaces with native zsh code (none yet).
typeset -ga _shtuff_zsh_overrides
_shtuff_zsh_overrides=()
