# shellcheck shell=dash
# shellcheck disable=SC2154 # _shtuff_trap and _shtuff_setting are set by the flavor and logging.
# lib/task.sh: tasks (spec 004). Plain POSIX sh; only defines functions.
#
# async starts a command in the background with its input closed and its output
# captured, and records it in a registry (key-value stores shtuff_task_*). await waits,
# shows an indicator and status lines, and collects the exit code. task is async then
# await. Traps (chain, own, off) clean up tasks that were never awaited.

# --- Registry -----------------------------------------------------------------

# Records a started task under its process ID.
_remember_task() {
    _set_kv shtuff_task_capture "$1" "$2"
    _set_kv shtuff_task_output "$1" "$3"
    _set_kv shtuff_task_command "$1" "$4"
}

# Moves a task's captured output to its destination (the log or its own file, appended)
# and removes the capture and progress files and the registry entry.
_forget_task() {
    local ft_capture ft_output
    ft_capture=$(_get_kv shtuff_task_capture "$1")
    ft_output=$(_get_kv shtuff_task_output "$1")
    if [ -n "$ft_capture" ] && [ -s "$ft_capture" ]; then
        if [ "$ft_output" = log ]; then
            if [ -n "${SHTUFF_LOG_PATH:-}" ] && [ "${_shtuff_log_failed:-0}" -eq 0 ]; then
                cat "$ft_capture" >>"$SHTUFF_LOG_PATH" 2>/dev/null
            fi
        else
            cat "$ft_capture" >>"$ft_output" 2>/dev/null || error "could not write task output to $ft_output"
        fi
    fi
    [ -n "$ft_capture" ] && rm -f "$ft_capture" "$ft_capture.progress"
    _unset_kv shtuff_task_capture "$1"
    _unset_kv shtuff_task_output "$1"
    _unset_kv shtuff_task_command "$1"
}

# Prints a process and all its descendants, one ID per line, using POSIX ps.
_list_process_tree() {
    ps -A -o pid= -o ppid= 2>/dev/null | awk -v root="$1" '
        { parent[$1] = $2; ids[NR] = $1 }
        END {
            keep[root] = 1; print root
            changed = 1
            while (changed) {
                changed = 0
                for (i = 1; i <= NR; i++) {
                    id = ids[i]
                    if (!(id in keep) && (parent[id] in keep)) { keep[id] = 1; print id; changed = 1 }
                }
            }
        }'
}

# Ends a task and everything it started: a terminate signal first, then a force kill
# after a short grace period (spec 004).
_end_task_process() {
    local et_pid et_tries=0
    for et_pid in $(_list_process_tree "$1"); do
        kill -TERM "$et_pid" 2>/dev/null
    done
    while kill -0 "$1" 2>/dev/null && [ "$et_tries" -lt 10 ]; do
        _sleep_short
        et_tries=$((et_tries + 1))
    done
    for et_pid in $(_list_process_tree "$1"); do
        kill -KILL "$et_pid" 2>/dev/null
    done
}

# --- Traps --------------------------------------------------------------------

# Installs the framework's handlers for EXIT, INT, TERM, and HUP, once, in the given
# mode. chain keeps the script's own handlers to run after the framework's; own
# replaces them; off installs nothing (spec 004).
_install_task_traps() {
    local it_signal
    [ "$1" = off ] && return 0
    [ -n "${_shtuff_trap_mode:-}" ] && return 0
    for it_signal in EXIT INT TERM HUP; do
        _get_trap "$it_signal"
        _set_kv shtuff_saved_trap "$it_signal" "$_shtuff_trap"
        _set_trap "$it_signal" "_run_shared _handle_task_signal $it_signal"
    done
    _shtuff_trap_mode=$1
}

# Puts the script's own handlers back once no task is pending. The EXIT handler stays
# while a log write has failed, so the "log incomplete" note still appears (spec 003).
_restore_task_traps() {
    local rt_signal rt_saved
    [ -n "${_shtuff_trap_mode:-}" ] || return 0
    [ -z "$(_list_kv_keys shtuff_task_capture)" ] || return 0
    for rt_signal in EXIT INT TERM HUP; do
        if [ "$rt_signal" = EXIT ] && [ "${_shtuff_log_failed:-0}" -eq 1 ]; then
            continue
        fi
        rt_saved=$(_get_kv shtuff_saved_trap "$rt_signal")
        if [ -n "$rt_saved" ]; then
            _set_trap "$rt_signal" "$rt_saved"
        else
            _set_trap "$rt_signal" -
        fi
    done
    _shtuff_trap_mode=""
}

# Prints the note about an incomplete log once, at the end of the script (spec 003).
_report_log_incomplete() {
    [ "${_shtuff_log_failed:-0}" -eq 1 ] || return 0
    [ "${_shtuff_log_note_done:-0}" -eq 0 ] || return 0
    _shtuff_log_note_done=1
    _print_to_stream "shtuff: log incomplete, some messages were not written to $SHTUFF_LOG_PATH"
}

# The framework's handler for a signal or the end of the script. It cleans up, then
# runs the script's own handler in chain mode. A signal with no handler of the
# script's own ends the script with the usual code (128 plus the signal number).
_handle_task_signal() {
    local hs_status=$? hs_mode=${_shtuff_trap_mode:-chain} hs_saved
    hs_saved=$(_get_kv shtuff_saved_trap "$1")
    close_async_processes
    _report_log_incomplete
    if [ "$hs_mode" = chain ] && [ -n "$hs_saved" ]; then
        eval "$hs_saved"
        return
    fi
    case "$1" in
        HUP) exit 129 ;;
        INT) exit 130 ;;
        TERM) exit 143 ;;
    esac
    return "$hs_status"
}

# Function: close_async_processes
# Description: Stops the indicator, restores the cursor, and ends every task started
#   with async that was never awaited. Call it from your own trap when the trap
#   handling setting is off; otherwise the framework calls it at exit.
# Settings:
#   SHTUFF_TASK_TRAP (chain|own|off, default chain): With off, scripts call this themselves.
# Returns:
#   0 - Done
# Examples:
#   trap 'close_async_processes; rm -f "$tmp"' EXIT
close_async_processes() {
    local ca_pid ca_command
    if [ "${_shtuff_drawing:-0}" -eq 1 ]; then
        printf '\r\033[K\033[?25h' >&2
        _shtuff_drawing=0
    fi
    for ca_pid in $(_list_kv_keys shtuff_task_capture); do
        ca_command=$(_get_kv shtuff_task_command "$ca_pid")
        if kill -0 "$ca_pid" 2>/dev/null; then
            # Quiet while ending and reaping it: bash 4.2 reports a killed background
            # job ("Terminated") on the shell's error output when it notices it ended.
            {
                _end_task_process "$ca_pid"
                wait "$ca_pid"
            } 2>/dev/null
            warn "A task was never awaited and was ended: $ca_command"
        else
            wait "$ca_pid" 2>/dev/null
            warn "A task was never awaited: $ca_command"
        fi
        _forget_task "$ca_pid"
    done
    _restore_task_traps
    return 0
}
_export close_async_processes

# --- Starting a task ----------------------------------------------------------

# Starts the command in the background: input closed, output captured, and the user's
# own shell settings restored first (zsh, spec 002).
_start_background() {
    local sb_capture=$1
    shift
    (
        # shellcheck disable=SC2030 # Meant for the background process only.
        _SHTUFF_PROGRESS_FILE=$sb_capture.progress
        export _SHTUFF_PROGRESS_FILE
        _restore_user_settings
        "$@"
    ) </dev/null >"$sb_capture" 2>&1 &
}

# Reports one more unit of work done, for a task started with a total (spec 004). Called
# from inside the task; does nothing elsewhere.
_advance_progress() {
    # shellcheck disable=SC2031 # Set in the background process that calls this.
    [ -n "${_SHTUFF_PROGRESS_FILE:-}" ] || return 0
    # shellcheck disable=SC2031 # Set in the background process that calls this.
    echo . >>"$_SHTUFF_PROGRESS_FILE"
}

# Checks that a variable name is safe to assign with eval.
_is_variable_name() {
    case "$1" in
        ''|[0-9]*|*[!A-Za-z0-9_]*) return 1 ;;
    esac
    return 0
}

# Function: async
# Description: Starts a command in the background and hands back a handle to await later.
# Arguments:
#   $@ - command (string, required): The command and its arguments. It comes last.
# Flags:
#   --handle NAME     Variable that receives the handle (default: use $!)
#   --trap MODE       Trap handling: chain, own, or off
#   --output TARGET   Where captured output goes: log, or a file path (appended)
# Settings:
#   SHTUFF_TASK_TRAP (chain|own|off, default chain): Trap handling.
#   SHTUFF_TASK_OUTPUT (log or a path, default log): Where captured output goes.
# Returns:
#   0 - Started
#   1 - The capture file could not be created
# Examples:
#   async --handle build make build
#   await "$build"
async() {
    local as_handle="" as_trap="" as_output="" as_capture
    while [ $# -gt 0 ]; do
        case "$1" in
            --handle|--trap|--output)
                [ $# -ge 2 ] || { error "async: $1 needs a value"; return 64; }
                case "$1" in
                    --handle) as_handle=$2 ;;
                    --trap) as_trap=$2 ;;
                    --output) as_output=$2 ;;
                esac
                shift 2
                ;;
            --) shift; break ;;
            --*) error "async: unknown flag: $1"; return 64 ;;
            *) break ;;
        esac
    done
    [ $# -gt 0 ] || { error "async: a command is required"; return 64; }
    if [ -n "$as_handle" ] && ! _is_variable_name "$as_handle"; then
        error "async: --handle needs a variable name (letters, digits, underscores): $as_handle"
        return 64
    fi
    if [ -n "$as_trap" ]; then
        case "$as_trap" in
            chain|own|off) ;;
            *) error "async: --trap must be chain, own, or off, not \"$as_trap\""; return 64 ;;
        esac
    else
        _read_setting SHTUFF_TASK_TRAP chain chain own off
        as_trap=$_shtuff_setting
    fi
    [ -n "$as_output" ] || as_output=${SHTUFF_TASK_OUTPUT:-log}

    as_capture=$(mktemp "${TMPDIR:-/tmp}/shtuff-task.XXXXXX") || {
        error "async: could not create a capture file"
        return 1
    }
    : >"$as_capture.progress"
    _install_task_traps "$as_trap"
    _quiet_jobs _start_background "$as_capture" "$@"
    _shtuff_last_task=$!
    _remember_task "$_shtuff_last_task" "$as_capture" "$as_output" "$*"
    debug "async: started process $_shtuff_last_task: $*"
    [ -n "$as_handle" ] && eval "$as_handle=\$_shtuff_last_task"
    return 0
}
_export async

# --- Waiting for tasks --------------------------------------------------------

# Prints a status line: logged at the level, and shown on the log stream even when
# terminal output is off (spec 004).
_print_status() {
    _shtuff_force_terminal=1
    _write_log "$1" "$2"
    _shtuff_force_terminal=0
}

# Prints a task's captured output to the log stream, below its status line.
_show_task_output() {
    local so_capture
    so_capture=$(_get_kv shtuff_task_capture "$1")
    [ -s "$so_capture" ] || return 0
    if [ "${SHTUFF_LOG_STREAM:-stderr}" = stdout ]; then cat "$so_capture"; else cat "$so_capture" >&2; fi
}

# Prints new lines of a task's capture for live display, and records how many were shown.
_show_new_output() {
    local sn_capture sn_shown sn_total
    sn_capture=$(_get_kv shtuff_task_capture "$1")
    sn_shown=$(_get_kv shtuff_task_shown "$1") || sn_shown=0
    sn_total=$(wc -l <"$sn_capture" 2>/dev/null | tr -d ' ')
    [ "${sn_total:-0}" -gt "$sn_shown" ] || return 0
    [ "${_shtuff_drawing:-0}" -eq 1 ] && printf '\r\033[K' >&2
    if [ "${SHTUFF_LOG_STREAM:-stderr}" = stdout ]; then
        sed -n "$((sn_shown + 1)),${sn_total}p" "$sn_capture"
    else
        sed -n "$((sn_shown + 1)),${sn_total}p" "$sn_capture" >&2
    fi
    _set_kv shtuff_task_shown "$1" "$sn_total"
}

# Draws one frame of the indicator on stderr.
_draw_frame() {
    local df_style=$1 df_frame=$2 df_text=$3 df_done=$4 df_total=$5 df_bar="" df_i=0 df_fill
    case "$df_style" in
        spinner)
            case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
                *UTF-8*|*utf-8*|*UTF8*|*utf8*) set -- ⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏ ;;
                *) set -- '|' '/' '-' "\\" ;;
            esac
            shift $((df_frame % $#))
            printf '\r\033[K%s %s' "$1" "$df_text" >&2
            ;;
        bar)
            if [ -n "$df_total" ]; then
                df_fill=$((df_done * 20 / (df_total > 0 ? df_total : 1)))
                while [ "$df_i" -lt 20 ]; do
                    if [ "$df_i" -lt "$df_fill" ]; then df_bar="$df_bar#"; else df_bar="$df_bar "; fi
                    df_i=$((df_i + 1))
                done
                printf '\r\033[K[%s] %s %s of %s' "$df_bar" "$df_text" "$df_done" "$df_total" >&2
            else
                df_fill=$((df_frame % 17))
                while [ "$df_i" -lt 20 ]; do
                    if [ "$df_i" -ge "$df_fill" ] && [ "$df_i" -lt $((df_fill + 4)) ]; then df_bar="$df_bar="; else df_bar="$df_bar "; fi
                    df_i=$((df_i + 1))
                done
                printf '\r\033[K[%s] %s' "$df_bar" "$df_text" >&2
            fi
            ;;
    esac
}

# Function: await
# Description: Waits for tasks started with async, showing an indicator and status
#   lines, and returns the exit code (the first non-zero one when there are several).
# Arguments:
#   $@ - handles (string, required unless --all): Handles from async.
# Flags:
#   --all             Await every pending task
#   --style STYLE     Indicator: auto, spinner, bar, or none
#   --display WHEN    Captured output: live, end, failure, or none
#   --pending TEXT    Message while waiting (default Pending...)
#   --success TEXT    Message on success (default Success)
#   --failure TEXT    Message on failure (default Failure (exit code N))
#   --total N         Units of work, for a count driven by the task
# Settings:
#   SHTUFF_TASK_STYLE (auto|spinner|bar|none, default auto): Indicator style.
#   SHTUFF_TASK_DISPLAY (live|end|failure|none, default failure): When output is shown.
# Returns:
#   0 - Every task succeeded, or nothing was pending with --all
#   N - The first non-zero exit code of the tasks
# Examples:
#   async --handle build make build
#   await --pending "Building" "$build"
await() {
    local aw_style="" aw_display="" aw_pending="" aw_success="" aw_failure="" aw_total="" aw_all=0
    local aw_handles="" aw_handle aw_count=0 aw_done aw_frame=0 aw_animate=0 aw_text aw_progress
    local aw_status aw_result=0 aw_failed=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --all) aw_all=1; shift ;;
            --style|--display|--pending|--success|--failure|--total)
                [ $# -ge 2 ] || { error "await: $1 needs a value"; return 64; }
                case "$1" in
                    --style) aw_style=$2 ;;
                    --display) aw_display=$2 ;;
                    --pending) aw_pending=$2 ;;
                    --success) aw_success=$2 ;;
                    --failure) aw_failure=$2 ;;
                    --total) aw_total=$2 ;;
                esac
                shift 2
                ;;
            --) shift; break ;;
            --*) error "await: unknown flag: $1"; return 64 ;;
            *) break ;;
        esac
    done
    _check_task_values await "$aw_style" "$aw_display" "$aw_total" || return 64
    if [ "$aw_all" -eq 1 ]; then
        [ $# -eq 0 ] || { error "await: give handles or --all, not both"; return 64; }
        aw_handles=$(_list_kv_keys shtuff_task_capture)
        [ -n "$aw_handles" ] || return 0
    else
        [ $# -gt 0 ] || { error "await: a handle is required"; return 64; }
        for aw_handle in "$@"; do
            aw_handles="$aw_handles $aw_handle"
        done
    fi
    for aw_handle in $aw_handles; do
        if ! _get_kv shtuff_task_capture "$aw_handle" >/dev/null; then
            error "await: unknown handle: $aw_handle (it was never started with async, or was already awaited)"
            return 64
        fi
        aw_count=$((aw_count + 1))
    done

    [ -n "$aw_style" ] || { _read_setting SHTUFF_TASK_STYLE auto auto spinner bar none; aw_style=$_shtuff_setting; }
    [ -n "$aw_display" ] || { _read_setting SHTUFF_TASK_DISPLAY failure live end failure none; aw_display=$_shtuff_setting; }
    [ -n "$aw_pending" ] || aw_pending="Pending..."
    [ -n "$aw_success" ] || aw_success="Success"
    # The animation is drawn only on a real terminal (spec 004). auto also skips CI and
    # dumb terminals; an explicit style overrides those two.
    if [ -t 2 ]; then
        case "$aw_style" in
            auto)
                if [ -z "${CI:-}" ] && [ "${TERM:-}" != dumb ]; then
                    aw_animate=1
                    if [ -n "$aw_total" ]; then aw_style=bar; else aw_style=spinner; fi
                fi
                ;;
            spinner|bar) aw_animate=1 ;;
        esac
    fi

    if [ "$aw_animate" -eq 1 ]; then
        printf '\033[?25l' >&2
        _shtuff_drawing=1
    else
        _print_status info "$aw_pending"
    fi
    while :; do
        aw_done=0
        for aw_handle in $aw_handles; do
            kill -0 "$aw_handle" 2>/dev/null || aw_done=$((aw_done + 1))
            [ "$aw_display" = live ] && _show_new_output "$aw_handle"
        done
        [ "$aw_done" -lt "$aw_count" ] || break
        if [ "$aw_animate" -eq 1 ]; then
            aw_text=$aw_pending
            [ "$aw_count" -gt 1 ] && aw_text="$aw_pending ($aw_done of $aw_count done)"
            aw_progress=""
            if [ -n "$aw_total" ]; then
                # shellcheck disable=SC2086 # One handle when a total is given.
                aw_progress=$(wc -l <"$(_get_kv shtuff_task_capture $aw_handles).progress" 2>/dev/null | tr -d ' ')
            fi
            _draw_frame "$aw_style" "$aw_frame" "$aw_text" "${aw_progress:-0}" "$aw_total"
            aw_frame=$((aw_frame + 1))
        fi
        _sleep_short
    done
    if [ "$aw_animate" -eq 1 ]; then
        printf '\r\033[K\033[?25h' >&2
        _shtuff_drawing=0
    fi

    for aw_handle in $aw_handles; do
        wait "$aw_handle" 2>/dev/null
        aw_status=$?
        _set_kv shtuff_task_status "$aw_handle" "$aw_status"
        if [ "$aw_status" -ne 0 ] && [ "$aw_failed" -eq 0 ]; then
            aw_result=$aw_status
            aw_failed=1
        fi
    done
    if [ "$aw_failed" -eq 0 ]; then
        _print_status info "$aw_success"
    fi
    for aw_handle in $aw_handles; do
        aw_status=$(_get_kv shtuff_task_status "$aw_handle")
        if [ "$aw_status" -ne 0 ]; then
            _print_status error "${aw_failure:-Failure (exit code $aw_status)}"
            case "$aw_display" in failure|end) _show_task_output "$aw_handle" ;; esac
        elif [ "$aw_display" = end ]; then
            _show_task_output "$aw_handle"
        fi
        debug "await: process $aw_handle ended with exit code $aw_status"
        _unset_kv shtuff_task_status "$aw_handle"
        _unset_kv shtuff_task_shown "$aw_handle"
        _forget_task "$aw_handle"
    done
    _restore_task_traps
    return "$aw_result"
}
_export await

# Checks the values of the style, display, and total flags; a bad one is a usage error.
_check_task_values() {
    case "$2" in
        ''|auto|spinner|bar|none) ;;
        *) error "$1: --style must be auto, spinner, bar, or none, not \"$2\""; return 64 ;;
    esac
    case "$3" in
        ''|live|end|failure|none) ;;
        *) error "$1: --display must be live, end, failure, or none, not \"$3\""; return 64 ;;
    esac
    case "$4" in
        '') ;;
        *[!0-9]*) error "$1: --total must be a whole number, not \"$4\""; return 64 ;;
    esac
    return 0
}

# Function: task
# Description: Runs a command with an indicator and status lines, and returns its exit
#   code. It is async followed at once by await, and takes the flags of both.
# Arguments:
#   $@ - command (string, required): The command and its arguments. It comes last.
# Flags:
#   --style STYLE     Indicator: auto, spinner, bar, or none
#   --display WHEN    Captured output: live, end, failure, or none
#   --pending TEXT    Message while waiting (default Pending...)
#   --success TEXT    Message on success (default Success)
#   --failure TEXT    Message on failure (default Failure (exit code N))
#   --total N         Units of work, for a count driven by the task
#   --trap MODE       Trap handling: chain, own, or off
#   --output TARGET   Where captured output goes: log, or a file path (appended)
# Settings:
#   SHTUFF_TASK_STYLE (auto|spinner|bar|none, default auto): Indicator style.
#   SHTUFF_TASK_DISPLAY (live|end|failure|none, default failure): When output is shown.
#   SHTUFF_TASK_TRAP (chain|own|off, default chain): Trap handling.
#   SHTUFF_TASK_OUTPUT (log or a path, default log): Where captured output goes.
# Returns:
#   0 - The command succeeded
#   N - The command's own exit code
# Examples:
#   task make build
#   task --style none --display live make build
task() {
    local tk_style="" tk_display="" tk_pending="" tk_success="" tk_failure="" tk_total=""
    local tk_trap="" tk_output="" tk_handle
    while [ $# -gt 0 ]; do
        case "$1" in
            --style|--display|--pending|--success|--failure|--total|--trap|--output)
                [ $# -ge 2 ] || { error "task: $1 needs a value"; return 64; }
                case "$1" in
                    --style) tk_style=$2 ;;
                    --display) tk_display=$2 ;;
                    --pending) tk_pending=$2 ;;
                    --success) tk_success=$2 ;;
                    --failure) tk_failure=$2 ;;
                    --total) tk_total=$2 ;;
                    --trap) tk_trap=$2 ;;
                    --output) tk_output=$2 ;;
                esac
                shift 2
                ;;
            --) shift; break ;;
            --*) error "task: unknown flag: $1"; return 64 ;;
            *) break ;;
        esac
    done
    [ $# -gt 0 ] || { error "task: a command is required"; return 64; }
    _check_task_values task "$tk_style" "$tk_display" "$tk_total" || return 64
    async ${tk_trap:+--trap "$tk_trap"} ${tk_output:+--output "$tk_output"} \
        --handle tk_handle -- "$@" || return $?
    await ${tk_style:+--style "$tk_style"} ${tk_display:+--display "$tk_display"} \
        ${tk_pending:+--pending "$tk_pending"} ${tk_success:+--success "$tk_success"} \
        ${tk_failure:+--failure "$tk_failure"} ${tk_total:+--total "$tk_total"} \
        "$tk_handle"
}
_export task
