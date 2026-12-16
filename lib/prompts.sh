# shellcheck shell=dash
# shellcheck disable=SC2154 # _shtuff_setting is set by _read_setting in lib/logging.sh.
# lib/prompts.sh: prompts (spec 008). Plain POSIX sh; only defines functions.
#
# Every prompt prints to stderr and reads plain lines from standard input. When there is
# no terminal to ask, or SHTUFF_INTERACTIVE is off, the --default is used, or the prompt
# fails with 2. The answer goes into a variable: answer, or the name given with --into.
# Exit codes: 0 answered (confirm: yes), 1 confirm: no, 2 no answer, 64 usage error.

# Reads the flags and values shared by the prompts into pr_ variables of the caller:
# pr_into, pr_default (one value; for selections a newline list), pr_have_default,
# pr_secret, pr_text, and pr_choices (newline list), pr_choice_count.
# Usage: _read_prompt_args FUNCTION ARGS...
_read_prompt_args() {
    local ra_fn=$1 ra_list="" ra_ended=0 ra_newline='
'
    shift
    while [ $# -gt 0 ]; do
        if [ "$ra_ended" -eq 0 ]; then
            case "$1" in
                --into)
                    if [ $# -lt 2 ]; then
                        error "$ra_fn: --into needs a variable name"
                        return 64
                    fi
                    pr_into=$2
                    ra_list=""
                    shift 2
                    continue
                    ;;
                --default)
                    shift
                    pr_have_default=1
                    if [ "$ra_fn" = selections ]; then
                        ra_list=--default
                        case "${1---}" in
                            -?*)
                                error "$ra_fn: --default needs at least one value"
                                return 64
                                ;;
                        esac
                        continue
                    fi
                    if [ $# -lt 1 ]; then
                        error "$ra_fn: --default needs a value"
                        return 64
                    fi
                    pr_default=$1
                    shift
                    continue
                    ;;
                --secret)
                    if [ "$ra_fn" != question ]; then
                        error "$ra_fn: unknown flag: $1"
                        return 64
                    fi
                    pr_secret=1
                    ra_list=""
                    shift
                    continue
                    ;;
                --)
                    ra_ended=1
                    ra_list=""
                    shift
                    continue
                    ;;
                -?*)
                    error "$ra_fn: unknown flag: $1"
                    return 64
                    ;;
            esac
        fi
        case "$1" in
            *"$ra_newline"*)
                error "$ra_fn: a value cannot contain a newline"
                return 64
                ;;
        esac
        if [ "$ra_list" = --default ]; then
            pr_default="$pr_default$1$ra_newline"
        elif [ "${pr_have_text:-0}" -eq 0 ]; then
            pr_text=$1
            pr_have_text=1
        else
            pr_choices="$pr_choices$1$ra_newline"
            pr_choice_count=$((pr_choice_count + 1))
        fi
        shift
    done
    if [ "${pr_have_text:-0}" -eq 0 ] || [ -z "$pr_text" ]; then
        error "$ra_fn: the question text is required"
        return 64
    fi
    if ! _is_variable_name "$pr_into"; then
        error "$ra_fn: --into needs a valid variable name (letters, digits, underscores, not starting with a digit), not \"$pr_into\""
        return 64
    fi
    return 0
}

# Prints the number of the first choice that matches the text, or returns 1.
_find_choice() {
    local fc_rest=$1 fc_item fc_number=0 fc_newline='
'
    while [ -n "$fc_rest" ]; do
        fc_item=${fc_rest%%"$fc_newline"*}
        fc_rest=${fc_rest#*"$fc_newline"}
        fc_number=$((fc_number + 1))
        if [ "$fc_item" = "$2" ]; then
            echo "$fc_number"
            return 0
        fi
    done
    return 1
}

# Prints choice number N (from 1) of a newline list.
_get_choice() {
    local gc_rest=$1 gc_item gc_number=0 gc_newline='
'
    while [ -n "$gc_rest" ]; do
        gc_item=${gc_rest%%"$gc_newline"*}
        gc_rest=${gc_rest#*"$gc_newline"}
        gc_number=$((gc_number + 1))
        if [ "$gc_number" -eq "$2" ]; then
            printf '%s' "$gc_item"
            return 0
        fi
    done
    return 1
}

# Prints the numbered menu of choices to stderr.
_print_choices() {
    local pc_rest=$1 pc_item pc_number=0 pc_newline='
'
    while [ -n "$pc_rest" ]; do
        pc_item=${pc_rest%%"$pc_newline"*}
        pc_rest=${pc_rest#*"$pc_newline"}
        pc_number=$((pc_number + 1))
        printf '  %s) %s\n' "$pc_number" "$pc_item" >&2
    done
}

# Returns 0 when the prompt may ask: a terminal on input, and SHTUFF_INTERACTIVE not off.
_can_ask() {
    _read_setting SHTUFF_INTERACTIVE auto auto on off
    [ "$_shtuff_setting" != off ] && [ -t 0 ]
}

# Handles a prompt that cannot ask: uses the default, or fails with 2. Stores the
# answer and logs it. Usage: _answer_without_asking FUNCTION LOGGED_DEFAULT
_answer_without_asking() {
    if [ "$pr_have_default" -eq 1 ]; then
        eval "$pr_into=\$pr_default"
        info "prompt $1 \"$pr_text\" -> $2 (default)"
        return 0
    fi
    unset "$pr_into"
    error "no terminal to ask \"$pr_text\": input is closed or not a terminal (this happens inside task and async)"
    return 2
}

# Reads one line of the user's answer into pr_line. Returns 1 at end of input (Ctrl-D).
_read_answer_line() {
    pr_line=""
    IFS= read -r pr_line && return 0
    # A last line without Enter still counts; an empty end of input is a cancel.
    [ -n "$pr_line" ]
}

# Stores the cancel: the variable is unset, the log says so, and the code is 2.
_cancel_prompt() {
    printf '\n' >&2
    unset "$pr_into"
    info "prompt $1 \"$pr_text\" -> cancelled"
    return 2
}

# Function: confirm
# Description: Asks a yes or no question. The answer is stored as yes or no, and also
#   given by the exit code, so it reads as a condition.
# Arguments:
#   $1 - question (string, required): The question to ask.
# Flags:
#   --default yes|no  The answer for a bare Enter, and when there is nobody to ask
#   --into NAME       Variable for the answer (default answer)
# Settings:
#   SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.
# Globals:
#   answer (write): yes or no, unless --into names another variable.
# Returns:
#   0  - Yes
#   1  - No
#   2  - No answer: cancelled, or nobody to ask and no default
#   64 - Usage error
# Examples:
#   if confirm "Continue?"; then info "going on"; fi
#   confirm --default no --into wipe "Delete the cache?"
confirm() {
    local pr_into=answer pr_default="" pr_have_default=0 pr_secret=0 pr_text="" pr_have_text=0
    local pr_choices="" pr_choice_count=0 pr_line pr_hint=""
    _read_prompt_args confirm "$@" || return 64
    if [ "$pr_choice_count" -gt 0 ]; then
        error "confirm: takes one question; quote the text"
        return 64
    fi
    if [ "$pr_have_default" -eq 1 ]; then
        case "$pr_default" in
            [yY]|[yY][eE][sS]) pr_default=yes ;;
            [nN]|[nN][oO]) pr_default=no ;;
            *) error "confirm: --default must be yes or no, not \"$pr_default\""; return 64 ;;
        esac
        pr_hint=" (default $pr_default)"
    fi
    if ! _can_ask; then
        _answer_without_asking confirm "$pr_default" || return
        [ "$pr_default" = yes ]
        return
    fi
    while :; do
        printf '%s [y/n]%s ' "$pr_text" "$pr_hint" >&2
        _read_answer_line || { _cancel_prompt confirm; return; }
        case "$pr_line" in
            [yY]|[yY][eE][sS]) pr_line=yes ;;
            [nN]|[nN][oO]) pr_line=no ;;
            '')
                [ "$pr_have_default" -eq 1 ] || continue
                pr_line=$pr_default
                ;;
            *)
                printf 'Please answer y or n.\n' >&2
                continue
                ;;
        esac
        break
    done
    eval "$pr_into=\$pr_line"
    info "prompt confirm \"$pr_text\" -> $pr_line"
    [ "$pr_line" = yes ]
}
_export confirm

# Function: options
# Description: Asks the user to pick one of several choices from a numbered list, and
#   stores the chosen text.
# Arguments:
#   $1 - question (string, required): The question to ask.
#   $@ - choices (string, required): The choices, in order. One that starts with a dash
#        goes after --.
# Flags:
#   --default CHOICE  The choice for a bare Enter, and when there is nobody to ask
#   --into NAME       Variable for the answer (default answer)
# Settings:
#   SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.
# Globals:
#   answer (write): The chosen text, unless --into names another variable.
# Returns:
#   0  - Answered
#   2  - No answer: cancelled, or nobody to ask and no default
#   64 - Usage error
# Examples:
#   options "Which editor?" nano vim code
#   options --default vim --into editor "Which editor?" nano vim code
options() {
    local pr_into=answer pr_default="" pr_have_default=0 pr_secret=0 pr_text="" pr_have_text=0
    local pr_choices="" pr_choice_count=0 pr_line pr_hint="" pr_number
    _read_prompt_args options "$@" || return 64
    if [ "$pr_choice_count" -eq 0 ]; then
        error "options: give at least one choice after the question"
        return 64
    fi
    if [ "$pr_have_default" -eq 1 ]; then
        if ! pr_number=$(_find_choice "$pr_choices" "$pr_default"); then
            error "options: the default \"$pr_default\" is not one of the choices"
            return 64
        fi
        pr_hint=" (default $pr_number)"
    fi
    if ! _can_ask; then
        _answer_without_asking options "$pr_default"
        return
    fi
    printf '%s\n' "$pr_text" >&2
    _print_choices "$pr_choices"
    while :; do
        printf 'Enter a number%s: ' "$pr_hint" >&2
        _read_answer_line || { _cancel_prompt options; return; }
        case "$pr_line" in
            '')
                [ "$pr_have_default" -eq 1 ] || continue
                pr_line=$pr_default
                break
                ;;
            *[!0-9]*) ;;
            *)
                pr_number=${pr_line#"${pr_line%%[!0]*}"}
                if [ -n "$pr_number" ] && [ "${#pr_number}" -le 9 ] && [ "$pr_number" -le "$pr_choice_count" ]; then
                    pr_line=$(_get_choice "$pr_choices" "$pr_number")
                    break
                fi
                ;;
        esac
        printf 'Please enter a number from 1 to %s.\n' "$pr_choice_count" >&2
    done
    eval "$pr_into=\$pr_line"
    info "prompt options \"$pr_text\" -> $pr_line"
    return 0
}
_export options

# Function: question
# Description: Reads one line of free text. With --secret the typing is hidden. The
#   answer itself is never logged.
# Arguments:
#   $1 - question (string, required): The question to ask.
# Flags:
#   --default TEXT    The answer for a bare Enter, and when there is nobody to ask
#   --into NAME       Variable for the answer (default answer)
#   --secret          Hide the typing
# Settings:
#   SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.
# Globals:
#   answer (write): The text typed, unless --into names another variable.
# Returns:
#   0  - Answered
#   2  - No answer: cancelled, or nobody to ask and no default
#   64 - Usage error
# Examples:
#   question "Project name?"
#   question --secret --into token "API token?"
question() {
    local pr_into=answer pr_default="" pr_have_default=0 pr_secret=0 pr_text="" pr_have_text=0
    local pr_choices="" pr_choice_count=0 pr_line pr_hint="" pr_status
    _read_prompt_args question "$@" || return 64
    if [ "$pr_choice_count" -gt 0 ]; then
        error "question: takes one question; quote the text"
        return 64
    fi
    if ! _can_ask; then
        _answer_without_asking question answered
        return
    fi
    if [ "$pr_secret" -eq 1 ]; then
        printf '%s (input hidden) ' "$pr_text" >&2
        pr_line=$(_read_secret)
        pr_status=$?
        # The Enter was not echoed, so the next output starts on a new line.
        [ "$pr_status" -ne 0 ] || printf '\n' >&2
    else
        [ "$pr_have_default" -eq 0 ] || pr_hint=" (default $pr_default)"
        printf '%s%s ' "$pr_text" "$pr_hint" >&2
        _read_answer_line
        pr_status=$?
    fi
    [ "$pr_status" -eq 0 ] || { _cancel_prompt question; return; }
    if [ -z "$pr_line" ] && [ "$pr_have_default" -eq 1 ]; then
        pr_line=$pr_default
    fi
    eval "$pr_into=\$pr_line"
    info "prompt question \"$pr_text\" -> answered"
    return 0
}
_export question

# Function: selections
# Description: Asks the user to pick several choices from a numbered list, by typing
#   their numbers separated by spaces or commas. Stores the chosen texts one per line,
#   in the order of the list.
# Arguments:
#   $1 - question (string, required): The question to ask.
#   $@ - choices (string, required): The choices, in order. One that starts with a dash
#        goes after --.
# Flags:
#   --default CHOICES...  The choices for a bare Enter, and when there is nobody to ask;
#                         the list ends at the next flag or --
#   --into NAME           Variable for the answer (default answer)
# Settings:
#   SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.
# Globals:
#   answer (write): The chosen texts, one per line, unless --into names another variable.
# Returns:
#   0  - Answered
#   2  - No answer: cancelled, or nobody to ask and no default
#   64 - Usage error
# Examples:
#   selections "Which packages?" nodejs curl unzip
#   selections --default curl unzip -- "Which packages?" nodejs curl unzip
selections() {
    local pr_into=answer pr_default="" pr_have_default=0 pr_secret=0 pr_text="" pr_have_text=0
    local pr_choices="" pr_choice_count=0 pr_line pr_hint="" pr_rest pr_item pr_number
    local pr_picked pr_result pr_logged pr_valid pr_newline='
'
    _read_prompt_args selections "$@" || return 64
    if [ "$pr_choice_count" -eq 0 ]; then
        error "selections: give at least one choice after the question"
        return 64
    fi
    # Defaults are matched as text, and kept as the numbers they match.
    pr_picked=" "
    if [ "$pr_have_default" -eq 1 ]; then
        pr_rest=$pr_default
        while [ -n "$pr_rest" ]; do
            pr_item=${pr_rest%%"$pr_newline"*}
            pr_rest=${pr_rest#*"$pr_newline"}
            if ! pr_number=$(_find_choice "$pr_choices" "$pr_item"); then
                error "selections: the default \"$pr_item\" is not one of the choices"
                return 64
            fi
            case "$pr_picked" in
                *" $pr_number "*) ;;
                *) pr_picked="$pr_picked$pr_number " ;;
            esac
        done
        pr_hint=" (default$(echo "$pr_picked" | sed 's/ *$//'))"
    fi
    pr_default=$pr_picked

    if _can_ask; then
        printf '%s\n' "$pr_text" >&2
        _print_choices "$pr_choices"
        while :; do
            printf 'Enter numbers separated by spaces or commas%s: ' "$pr_hint" >&2
            _read_answer_line || { _cancel_prompt selections; return; }
            pr_line=$(printf '%s' "$pr_line" | tr ',' ' ')
            pr_picked=" "
            pr_valid=1
            _disable_globbing
            # shellcheck disable=SC2086 # The numbers are split on spaces on purpose.
            set -- $pr_line
            _restore_globbing
            for pr_item in "$@"; do
                pr_number=${pr_item#"${pr_item%%[!0]*}"}
                case "$pr_item" in
                    *[!0-9]*) pr_valid=0; break ;;
                esac
                if [ -z "$pr_number" ] || [ "${#pr_number}" -gt 9 ] || [ "$pr_number" -gt "$pr_choice_count" ]; then
                    pr_valid=0
                    break
                fi
                case "$pr_picked" in
                    *" $pr_number "*) ;;
                    *) pr_picked="$pr_picked$pr_number " ;;
                esac
            done
            if [ "$pr_valid" -eq 1 ] && [ "$pr_picked" = " " ]; then
                [ "$pr_have_default" -eq 1 ] || continue
                pr_picked=$pr_default
            fi
            [ "$pr_valid" -eq 1 ] && break
            printf 'Please enter numbers from 1 to %s.\n' "$pr_choice_count" >&2
        done
    elif [ "$pr_have_default" -eq 0 ]; then
        _answer_without_asking selections ""
        return
    fi

    # Build the answer in the order of the list, not the order typed.
    pr_result=""
    pr_logged=""
    pr_number=0
    pr_rest=$pr_choices
    while [ -n "$pr_rest" ]; do
        pr_item=${pr_rest%%"$pr_newline"*}
        pr_rest=${pr_rest#*"$pr_newline"}
        pr_number=$((pr_number + 1))
        case "$pr_picked" in
            *" $pr_number "*)
                pr_result="${pr_result:+$pr_result$pr_newline}$pr_item"
                pr_logged="${pr_logged:+$pr_logged, }$pr_item"
                ;;
        esac
    done
    eval "$pr_into=\$pr_result"
    if _can_ask; then
        info "prompt selections \"$pr_text\" -> $pr_logged"
    else
        info "prompt selections \"$pr_text\" -> $pr_logged (default)"
    fi
    return 0
}
_export selections
