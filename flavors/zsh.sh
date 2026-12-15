# zsh flavor (zsh 5.0 and newer): the private primitives from spec 002, as native zsh.
# Loaded by the root file after the shared modules. These functions are not wrapped in
# sh emulation, so they use zsh syntax and set the options they rely on locally.

zmodload -F zsh/datetime b:strftime p:EPOCHSECONDS 2>/dev/null

# One associative array holds every store. Its keys are "<store>|<key>": a store name
# has no "|", so the first "|" always splits them. The key order of each store is kept
# separately, one key per line, because associative arrays do not keep the order.
typeset -gA _shtuff_kv_values
typeset -gA _shtuff_kv_keys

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
    if (( ! ${+_shtuff_kv_values[$slot]} )); then
        _shtuff_kv_keys[$1]+="$2"$'\n'
    fi
    _shtuff_kv_values[$slot]=$3
}

_get_kv() {
    [ $# -eq 2 ] || { error "_get_kv: expected STORE KEY"; return 64; }
    _check_kv_args "$1" _get_kv "$2" || return 64
    local slot="$1|$2"
    (( ${+_shtuff_kv_values[$slot]} )) || return 1
    print -r -- "${_shtuff_kv_values[$slot]}"
}

_unset_kv() {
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
    _shtuff_kv_values=("${(@kv)kept_values}")
    local line rest="${_shtuff_kv_keys[$1]}" kept=""
    while [[ -n $rest ]]; do
        line=${rest%%$'\n'*}
        rest=${rest#*$'\n'}
        [[ $line == "$2" ]] || kept+="$line"$'\n'
    done
    _shtuff_kv_keys[$1]=$kept
}

_list_kv_keys() {
    [ $# -eq 1 ] || { error "_list_kv_keys: expected STORE"; return 64; }
    _check_kv_args "$1" _list_kv_keys "" || return 64
    print -rn -- "${_shtuff_kv_keys[$1]}"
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
    [ $# -eq 2 ] || { error "_set_trap: expected SIGNAL COMMAND"; return 64; }
    _is_trap_signal "$1" || { error "_set_trap: invalid signal name: $1"; return 64; }
    # Without POSIX_TRAPS, an EXIT trap set inside a function would run when the
    # function returns instead of when the script exits.
    setopt localoptions posixtraps
    trap -- "$2" "$1"
}

_get_current_time() {
    if [[ ${SHTUFF_LOG_TIMEZONE:-local} == utc ]]; then
        local TZ=UTC0
        strftime '%Y-%m-%d %H:%M:%S %z' "$EPOCHSECONDS"
    else
        strftime '%Y-%m-%d %H:%M:%S %z' "$EPOCHSECONDS"
    fi
}

_sleep_short() {
    sleep 0.1
}

_quiet_jobs() {
    setopt localoptions no_monitor no_notify
    "$@"
}

_read_secret() {
    local line
    IFS= read -rs line || return 1
    print -r -- "$line"
}

# Runs a function in sh emulation (spec 002). The emulation ends when this returns.
_run_posix() {
    emulate -L sh
    "$@"
}

# Wraps every function recorded by _export so it runs through _run_posix, except the
# functions this flavor overrides, which are native zsh code.
_wrap_exports() {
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
