# shellcheck shell=dash
# lib/util.sh: general helpers (spec 008). Plain POSIX sh; only defines functions.

# Function: for_each
# Description: Runs a command once for each line of a list, with the line added as the
#   last argument. It goes through every line even when some fail, logs an error for
#   each failed line, and returns 1 at the end if any failed. Empty lines are skipped.
# Arguments:
#   $1 - list (string, required): Items, one per line, such as a selections answer.
#   $@ - command (string, required): The command and its first arguments.
# Returns:
#   0  - The command succeeded for every item (an empty list is 0)
#   1  - It failed for one or more items
#   64 - Usage error, such as no command
# Examples:
#   for_each "$answer" setup_tool
#   if for_each "$tools" install --dry-run; then info "all done"; fi
for_each() {
    local fe_rest fe_item fe_status fe_failed=0 fe_newline='
'
    if [ $# -lt 2 ] || [ -z "$2" ]; then
        error "for_each: expected a list and a command"
        return 64
    fi
    fe_rest=$1
    shift
    # In zsh the user's own settings are put back before the command runs (spec 002),
    # and stay in place for the rest of the loop. So this loop only uses quoted
    # expansions, which behave the same with zsh's own settings and in sh emulation.
    _restore_user_settings
    while [ -n "$fe_rest" ]; do
        case "$fe_rest" in
            *"$fe_newline"*)
                fe_item=${fe_rest%%"$fe_newline"*}
                fe_rest=${fe_rest#*"$fe_newline"}
                ;;
            *)
                fe_item=$fe_rest
                fe_rest=""
                ;;
        esac
        [ -n "$fe_item" ] || continue
        # The || keeps a failure from stopping the loop under set -e.
        fe_status=0
        "$@" "$fe_item" || fe_status=$?
        if [ "$fe_status" -ne 0 ]; then
            error "for_each: $1 failed for \"$fe_item\" with exit code $fe_status"
            fe_failed=1
        fi
    done
    return "$fe_failed"
}
_export for_each
