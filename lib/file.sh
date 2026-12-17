# shellcheck shell=dash
# shellcheck disable=SC2154 # _shtuff_setting is set by _read_setting in lib/logging.sh.
# lib/file.sh: file operations (spec 007). Plain POSIX sh; only defines functions.
#
# copy and move run through task (spec 004), one file at a time, with a count when there
# is more than one file. create, write, and delete are quick and log one line instead.
# Exit codes: 0 success, 1 failure, 2 refused by a safety rule, 64 usage error.

# Strips trailing slashes, keeping "/" itself.
_strip_slashes() {
    local ss_path=$1
    while :; do
        case "$ss_path" in
            /) break ;;
            */) ss_path=${ss_path%/} ;;
            *) break ;;
        esac
    done
    printf '%s' "$ss_path"
}

# Turns off file name globbing for a word split, remembering whether the script had it
# off already, so _restore_globbing puts back the script's own setting.
_disable_globbing() {
    case "$-" in
        *f*) _shtuff_glob_was_off=1 ;;
        *) _shtuff_glob_was_off=0 ;;
    esac
    set -f
}

_restore_globbing() {
    [ "${_shtuff_glob_was_off:-0}" -eq 1 ] || set +f
}

# Resolves a path for the protection check: symlinks are followed, and "..", ".", and
# trailing slashes are removed. Stores the result in _shtuff_resolved. Returns 1 when
# the folder holding the path does not exist.
_resolve_path() {
    local rv_path rv_link rv_dir rv_count=0
    rv_path=$(_strip_slashes "$1")
    while [ -L "$rv_path" ] && [ "$rv_count" -lt 40 ]; do
        rv_link=$(readlink "$rv_path") || break
        case "$rv_link" in
            /*) rv_path=$rv_link ;;
            *) rv_path="$(dirname "$rv_path")/$rv_link" ;;
        esac
        rv_count=$((rv_count + 1))
    done
    if [ -d "$rv_path" ]; then
        _shtuff_resolved=$(CDPATH='' cd -P -- "$rv_path" 2>/dev/null && pwd -P) || return 1
    else
        rv_dir=$(dirname "$rv_path")
        rv_dir=$(CDPATH='' cd -P -- "$rv_dir" 2>/dev/null && pwd -P) || return 1
        _shtuff_resolved="${rv_dir%/}/$(basename "$rv_path")"
    fi
    # bash keeps a leading "//" (POSIX allows it), so "//etc" must become "/etc".
    while :; do
        case "$_shtuff_resolved" in
            //*) _shtuff_resolved=${_shtuff_resolved#/} ;;
            *) break ;;
        esac
    done
    return 0
}

# Returns 0 when deleting the resolved TARGET would delete the protected ENTRY: the
# target is the entry, or a folder that holds it. Stores the entry in _shtuff_protected.
# Usage: _is_protected_by TARGET ENTRY
_is_protected_by() {
    local pb_entry=$2
    if [ -e "$pb_entry" ] && _resolve_path "$pb_entry"; then
        pb_entry=$_shtuff_resolved
    else
        pb_entry=$(_strip_slashes "$pb_entry")
    fi
    case "$pb_entry" in
        "$1"|"$1"/*) ;;
        *) [ "$1" = / ] || return 1 ;;
    esac
    _shtuff_protected=$pb_entry
    return 0
}

# Returns 0 when deleting the resolved path would delete a protected path: the path is
# protected itself, or it is a folder that holds one (spec 007). The built-in list
# cannot be turned off; SHTUFF_DELETE_PROTECTED adds paths, separated by colons like
# PATH. Stores the protected path it matched in _shtuff_protected.
_is_protected_path() {
    local pp_entry pp_old_ifs pp_target=$1
    for pp_entry in / /bin /boot /dev /etc /home /lib /lib64 /opt /proc /root /sbin \
        /srv /sys /usr /var; do
        _is_protected_by "$1" "$pp_entry" && return 0
    done
    if [ "${SHTUFF_PLATFORM:-}" = macos ]; then
        for pp_entry in /Applications /Library /private /System /Users; do
            _is_protected_by "$1" "$pp_entry" && return 0
        done
    fi
    # The home folder, and the current folder with its parents (the parents are covered
    # by the rule for folders that hold a protected path).
    _is_protected_by "$1" "${HOME:-/}" && return 0
    _is_protected_by "$1" "$(pwd -P)" && return 0
    [ -n "${SHTUFF_DELETE_PROTECTED:-}" ] || return 1
    pp_old_ifs=$IFS
    IFS=:
    _disable_globbing
    # shellcheck disable=SC2086 # Split on colons, like PATH, so spaces are kept.
    set -- $SHTUFF_DELETE_PROTECTED
    _restore_globbing
    IFS=$pp_old_ifs
    for pp_entry in "$@"; do
        [ -n "$pp_entry" ] || continue
        if _is_protected_by "$pp_target" "$pp_entry"; then
            return 0
        fi
    done
    return 1
}

# Prints how many files a path holds: 1 for a file or link, every file inside for a
# folder (spec 007 counts files, not folders).
_count_files() {
    if [ -d "$1" ] && [ ! -L "$1" ]; then
        find "$1" ! -type d | wc -l | tr -d ' '
    else
        echo 1
    fi
}

# Copies a folder file by file, so the count advances per file. Failed files are added
# to the failure file. Usage: _copy_tree SOURCE TARGET FAILFILE
_copy_tree() {
    local ct_source=$1 ct_target=$2 ct_fails=$3
    mkdir -p -- "$ct_target" || { echo "$ct_source" >>"$ct_fails"; return 1; }
    find "$ct_source" | while IFS= read -r ct_path; do
        ct_relative=${ct_path#"$ct_source"}
        [ -n "$ct_relative" ] || continue
        if [ -L "$ct_path" ]; then
            ln -sf -- "$(readlink "$ct_path")" "$ct_target$ct_relative" &&
                _advance_progress || echo "$ct_path" >>"$ct_fails"
        elif [ -d "$ct_path" ]; then
            mkdir -p -- "$ct_target$ct_relative" || echo "$ct_path" >>"$ct_fails"
        else
            cp -f -- "$ct_path" "$ct_target$ct_relative" &&
                _advance_progress || echo "$ct_path" >>"$ct_fails"
        fi
    done
}

# Moves a folder into an existing folder file by file, replacing files of the same name,
# then removes the source folders that are left empty. A folder that still holds a file
# that failed is kept. Usage: _merge_tree SOURCE TARGET FAILFILE
_merge_tree() {
    local mt_source=$1 mt_target=$2 mt_fails=$3
    find "$mt_source" | while IFS= read -r mt_path; do
        mt_relative=${mt_path#"$mt_source"}
        [ -n "$mt_relative" ] || continue
        if [ -d "$mt_path" ] && [ ! -L "$mt_path" ]; then
            mkdir -p -- "$mt_target$mt_relative" || echo "$mt_path" >>"$mt_fails"
        elif mv -f -- "$mt_path" "$mt_target$mt_relative"; then
            _advance_progress
        else
            echo "$mt_path" >>"$mt_fails"
        fi
    done
    # Deepest folders first; rmdir only removes empty ones.
    find "$mt_source" -depth -type d -exec rmdir {} \; 2>/dev/null
    return 0
}

# The work of copy and move, run inside one task. Failed paths go to the failure file.
# Usage: _transfer_files copy|move INTO(0|1) DEST FAILFILE SOURCE...
_transfer_files() {
    local tf_op=$1 tf_into=$2 tf_dest=$3 tf_fails=$4 tf_source tf_target tf_count
    shift 4
    for tf_source in "$@"; do
        tf_target=$tf_dest
        [ "$tf_into" -eq 0 ] || tf_target="${tf_dest%/}/$(basename "$(_strip_slashes "$tf_source")")"
        if [ ! -e "$tf_source" ] && [ ! -L "$tf_source" ]; then
            echo "$tf_op: $tf_source does not exist"
            echo "$tf_source" >>"$tf_fails"
            continue
        fi
        if [ "$tf_op" = copy ]; then
            if [ -d "$tf_source" ] && [ ! -L "$tf_source" ]; then
                _copy_tree "$(_strip_slashes "$tf_source")" "$tf_target" "$tf_fails"
            elif cp -f -- "$tf_source" "$tf_target"; then
                _advance_progress
            else
                echo "$tf_source" >>"$tf_fails"
            fi
            continue
        fi
        if [ -d "$tf_source" ] && [ ! -L "$tf_source" ] && [ -d "$tf_target" ] && [ ! -L "$tf_target" ]; then
            # The target folder exists (allowed by --force): merge into it, file by
            # file, as copy does, then remove the emptied source folders.
            _merge_tree "$(_strip_slashes "$tf_source")" "$tf_target" "$tf_fails"
            continue
        fi
        tf_count=$(_count_files "$tf_source")
        if mv -f -- "$(_strip_slashes "$tf_source")" "$tf_target"; then
            while [ "$tf_count" -gt 0 ]; do
                _advance_progress
                tf_count=$((tf_count - 1))
            done
        else
            echo "$tf_source" >>"$tf_fails"
        fi
    done
}

# Reads a failure file into _shtuff_failed (comma list) and _shtuff_failed_count.
_read_failures() {
    local rf_line
    _shtuff_failed=""
    _shtuff_failed_count=0
    [ -s "$1" ] || return 0
    while IFS= read -r rf_line; do
        _shtuff_failed="${_shtuff_failed:+$_shtuff_failed, }$rf_line"
        _shtuff_failed_count=$((_shtuff_failed_count + 1))
    done <"$1"
}

# Checks that a word may be used as a path value (not empty, not a flag).
_check_path_value() {
    case "$2" in
        '') error "$1: a path cannot be empty"; return 64 ;;
    esac
    return 0
}

# The work of copy and move (spec 007). Usage: _transfer_paths copy|move ARGS...
_transfer_paths() {
    local fo_fn=$1 fo_to="" fo_have_to=0 fo_force=0 fo_dry=0 fo_style="" fo_display=""
    local fo_pending="" fo_success="" fo_failure="" fo_sources="" fo_count=0 fo_into=0
    local fo_old_ifs fo_source fo_target fo_total=0 fo_doing fo_done fo_label fo_fails fo_status
    local fo_newline='
'
    shift
    case "$fo_fn" in
        copy) fo_doing=Copying; fo_done=Copied ;;
        *) fo_doing=Moving; fo_done=Moved ;;
    esac
    while [ $# -gt 0 ]; do
        case "$1" in
            --to|--style|--display|--pending|--success|--failure)
                if [ $# -lt 2 ]; then
                    error "$fo_fn: $1 needs a value"
                    return 64
                fi
                case "$1" in
                    --to) fo_to=$2; fo_have_to=1 ;;
                    --style) fo_style=$2 ;;
                    --display) fo_display=$2 ;;
                    --pending) fo_pending=$2 ;;
                    --success) fo_success=$2 ;;
                    --failure) fo_failure=$2 ;;
                esac
                shift 2
                continue
                ;;
            --force) fo_force=1; shift; continue ;;
            --dry-run) fo_dry=1; shift; continue ;;
            --) shift ;;
            -?*) error "$fo_fn: unknown flag: $1"; return 64 ;;
        esac
        [ $# -gt 0 ] || break
        _check_path_value "$fo_fn" "$1" || return 64
        case "$1" in
            *"$fo_newline"*) error "$fo_fn: a path cannot contain a newline"; return 64 ;;
        esac
        fo_sources="$fo_sources$1$fo_newline"
        fo_count=$((fo_count + 1))
        shift
    done
    if [ "$fo_count" -eq 0 ]; then
        error "$fo_fn: name at least one file"
        return 64
    fi
    if [ "$fo_have_to" -eq 0 ] || [ -z "$fo_to" ]; then
        error "$fo_fn: --to is required"
        return 64
    fi
    _check_task_values "$fo_fn" "$fo_style" "$fo_display" "" || return 64
    _read_setting SHTUFF_DRY_RUN off on off
    [ "$_shtuff_setting" = off ] || fo_dry=1

    # The destination: an existing folder receives the files inside it. With several
    # files it must be an existing folder, as with cp and mv.
    if [ -d "$fo_to" ]; then
        fo_into=1
    elif [ "$fo_count" -gt 1 ]; then
        error "$fo_fn: $fo_to must be an existing folder when there are several files"
        return 1
    else
        case "$fo_to" in
            */) error "$fo_fn: $fo_to is not an existing folder"; return 1 ;;
        esac
    fi

    # Every overwrite is checked before anything is done (spec 007).
    _disable_globbing
    fo_old_ifs=$IFS
    IFS=$fo_newline
    # shellcheck disable=SC2086 # Split on newlines only.
    set -- $fo_sources
    IFS=$fo_old_ifs
    _restore_globbing
    for fo_source in "$@"; do
        fo_target=$fo_to
        [ "$fo_into" -eq 0 ] || fo_target="${fo_to%/}/$(basename "$(_strip_slashes "$fo_source")")"
        if [ -e "$fo_target" ] || [ -L "$fo_target" ]; then
            if [ "$fo_force" -eq 0 ]; then
                error "$fo_fn: $fo_target already exists; use --force to overwrite it"
                return 2
            fi
            [ "$fo_dry" -eq 1 ] || warn "$fo_fn: overwriting $fo_target"
        fi
        if [ "$fo_dry" -eq 1 ]; then
            if [ -d "$fo_source" ] && [ ! -L "$fo_source" ]; then
                info "Dry run: would $fo_fn $fo_source to $fo_target ($(_count_files "$fo_source") files)"
            else
                info "Dry run: would $fo_fn $fo_source to $fo_target"
            fi
        fi
        if [ -e "$fo_source" ] || [ -L "$fo_source" ]; then
            fo_total=$((fo_total + $(_count_files "$fo_source")))
        else
            fo_total=$((fo_total + 1))
        fi
    done
    [ "$fo_dry" -eq 0 ] || return 0

    if [ "$fo_count" -eq 1 ]; then
        fo_label=$1
    else
        fo_label="$fo_total files"
    fi
    fo_fails=$(mktemp "${TMPDIR:-/tmp}/shtuff-fails.XXXXXX") || {
        error "$fo_fn: could not create a temporary file"
        return 1
    }
    if [ "$fo_count" -eq 1 ] && [ "$fo_total" -le 1 ]; then
        task ${fo_style:+--style "$fo_style"} ${fo_display:+--display "$fo_display"} \
            --pending "${fo_pending:-$fo_doing $fo_label}" --success "${fo_success:-$fo_done $fo_label}" \
            --failure "${fo_failure:-Failed to $fo_fn $fo_label}" \
            _transfer_files "$fo_fn" "$fo_into" "$fo_to" "$fo_fails" "$@"
    else
        # Several files: a count of files done drives the bar (spec 004).
        [ "$fo_count" -eq 1 ] || fo_label=files
        task ${fo_style:+--style "$fo_style"} ${fo_display:+--display "$fo_display"} \
            --total "$fo_total" --pending "${fo_pending:-$fo_doing $fo_label}" \
            --success "${fo_success:-$fo_done $fo_total files}" \
            --failure "${fo_failure:-Failed to $fo_fn $fo_label}" \
            _transfer_files "$fo_fn" "$fo_into" "$fo_to" "$fo_fails" "$@"
    fi
    fo_status=$?
    _read_failures "$fo_fails"
    rm -f "$fo_fails"
    if [ "$_shtuff_failed_count" -gt 0 ]; then
        if [ "$fo_total" -gt 1 ]; then
            error "Failed to $fo_fn $_shtuff_failed_count of $fo_total files: $_shtuff_failed"
        fi
        return 1
    fi
    [ "$fo_status" -eq 0 ] || return 1
    return 0
}

# Function: copy
# Description: Copies files and folders, one file at a time inside one task. A folder is
#   copied with everything inside it. Refuses to overwrite unless --force is given.
# Arguments:
#   $@ - sources (string, required): The files and folders to copy.
# Flags:
#   --to DEST         Destination; an existing folder receives the files (required)
#   --force           Overwrite what exists, with a warning
#   --dry-run         Log what would be copied, change nothing
#   --style, --display, --pending, --success, --failure  As for task (spec 004)
# Settings:
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Copied (or a dry run)
#   1  - A file could not be copied, or a source does not exist
#   2  - Refused: the destination exists and --force was not given
#   64 - Usage error
# Examples:
#   copy notes.txt --to backup/
#   copy a.txt b.txt c.txt --to backup/
copy() {
    _transfer_paths copy "$@"
}
_export copy

# Function: move
# Description: Moves files and folders inside one task. Refuses to overwrite unless
#   --force is given. With --force, a folder moved onto an existing folder is merged
#   into it, replacing files of the same name.
# Arguments:
#   $@ - sources (string, required): The files and folders to move.
# Flags:
#   --to DEST         Destination; an existing folder receives the files (required)
#   --force           Overwrite what exists, with a warning
#   --dry-run         Log what would be moved, change nothing
#   --style, --display, --pending, --success, --failure  As for task (spec 004)
# Settings:
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Moved (or a dry run)
#   1  - A file could not be moved, or a source does not exist
#   2  - Refused: the destination exists and --force was not given
#   64 - Usage error
# Examples:
#   move notes.txt --to archive/
move() {
    _transfer_paths move "$@"
}
_export move

# Function: delete
# Description: Deletes files, and folders with --recursive. Refuses protected paths and
#   any folder that holds one, even with --recursive.
# Arguments:
#   $@ - paths (string, required): The files and folders to delete.
# Flags:
#   --recursive       Allow deleting folders and everything inside them
#   --dry-run         Log what would be deleted, change nothing
# Settings:
#   SHTUFF_DELETE_PROTECTED (paths separated by colons): Extra protected paths.
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Deleted (or a dry run)
#   1  - A path could not be deleted, does not exist, or is a folder without --recursive
#   2  - Refused: a path is protected
#   64 - Usage error
# Examples:
#   delete notes.txt
#   delete --recursive build/
delete() {
    local dl_old_ifs dl_resolved dl_recursive=0 dl_dry=0 dl_paths="" dl_count=0 dl_path dl_failed="" dl_failed_count=0
    local dl_newline='
'
    while [ $# -gt 0 ]; do
        case "$1" in
            --recursive) dl_recursive=1; shift; continue ;;
            --dry-run) dl_dry=1; shift; continue ;;
            --) shift ;;
            -?*) error "delete: unknown flag: $1"; return 64 ;;
        esac
        [ $# -gt 0 ] || break
        _check_path_value delete "$1" || return 64
        case "$1" in
            *"$dl_newline"*) error "delete: a path cannot contain a newline"; return 64 ;;
        esac
        dl_paths="$dl_paths$1$dl_newline"
        dl_count=$((dl_count + 1))
        shift
    done
    if [ "$dl_count" -eq 0 ]; then
        error "delete: name at least one path"
        return 64
    fi
    _read_setting SHTUFF_DRY_RUN off on off
    [ "$_shtuff_setting" = off ] || dl_dry=1

    _disable_globbing
    dl_old_ifs=$IFS
    IFS=$dl_newline
    # shellcheck disable=SC2086 # Split on newlines only.
    set -- $dl_paths
    IFS=$dl_old_ifs
    _restore_globbing
    # Protection is checked for every path before anything is deleted.
    for dl_path in "$@"; do
        _resolve_path "$dl_path" || continue
        dl_resolved=$_shtuff_resolved
        if _is_protected_path "$dl_resolved"; then
            if [ "$_shtuff_protected" = "$dl_resolved" ]; then
                error "delete: refusing to delete $dl_path, which is protected"
            else
                error "delete: refusing to delete $dl_path, which holds the protected path $_shtuff_protected"
            fi
            return 2
        fi
    done

    for dl_path in "$@"; do
        if [ ! -e "$dl_path" ] && [ ! -L "$dl_path" ]; then
            error "Failed to delete $dl_path: it does not exist"
        elif [ -d "$dl_path" ] && [ ! -L "$dl_path" ] && [ "$dl_recursive" -eq 0 ]; then
            error "Failed to delete $dl_path: it is a folder; use --recursive"
        elif [ "$dl_dry" -eq 1 ]; then
            info "Dry run: would delete $dl_path"
            continue
        elif rm -rf -- "$(_strip_slashes "$dl_path")"; then
            info "Deleted $dl_path"
            continue
        else
            error "Failed to delete $dl_path"
        fi
        dl_failed="${dl_failed:+$dl_failed, }$dl_path"
        dl_failed_count=$((dl_failed_count + 1))
    done
    if [ "$dl_failed_count" -gt 0 ]; then
        [ "$dl_count" -eq 1 ] || error "Failed to delete $dl_failed_count of $dl_count paths: $dl_failed"
        return 1
    fi
    return 0
}
_export delete

# Function: create
# Description: Creates a new, empty file, or a folder with --directory. Missing parent
#   folders are created. An existing folder counts as success.
# Arguments:
#   $1 - path (string, required): The file or folder to create.
# Flags:
#   --directory       Create a folder instead of a file
#   --force           Replace an existing file with an empty one, with a warning
#   --dry-run         Log what would be created, change nothing
# Settings:
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Created, or the folder already exists (or a dry run)
#   1  - Could not be created
#   2  - Refused: the file exists and --force was not given
#   64 - Usage error
# Examples:
#   create notes.txt
#   create --directory logs/
create() {
    local cr_directory=0 cr_force=0 cr_dry=0 cr_path="" cr_have=0 cr_parent
    while [ $# -gt 0 ]; do
        case "$1" in
            --directory) cr_directory=1; shift; continue ;;
            --force) cr_force=1; shift; continue ;;
            --dry-run) cr_dry=1; shift; continue ;;
            --) shift ;;
            -?*) error "create: unknown flag: $1"; return 64 ;;
        esac
        [ $# -gt 0 ] || break
        if [ "$cr_have" -eq 1 ]; then
            error "create: takes one path"
            return 64
        fi
        _check_path_value create "$1" || return 64
        cr_path=$1
        cr_have=1
        shift
    done
    if [ "$cr_have" -eq 0 ]; then
        error "create: a path is required"
        return 64
    fi
    _read_setting SHTUFF_DRY_RUN off on off
    [ "$_shtuff_setting" = off ] || cr_dry=1

    if [ "$cr_directory" -eq 1 ]; then
        if [ -d "$cr_path" ]; then
            info "$cr_path already exists"
            return 0
        fi
        if [ -e "$cr_path" ]; then
            error "Failed to create $cr_path: a file with that name exists"
            return 1
        fi
        if [ "$cr_dry" -eq 1 ]; then
            info "Dry run: would create the folder $cr_path"
            return 0
        fi
        if mkdir -p -- "$cr_path"; then
            info "Created $cr_path"
            return 0
        fi
        error "Failed to create $cr_path"
        return 1
    fi

    if [ -d "$cr_path" ]; then
        error "Failed to create $cr_path: a folder with that name exists"
        return 1
    fi
    if [ -e "$cr_path" ] || [ -L "$cr_path" ]; then
        if [ "$cr_force" -eq 0 ]; then
            error "create: $cr_path already exists; use --force to overwrite it"
            return 2
        fi
        [ "$cr_dry" -eq 1 ] || warn "create: overwriting $cr_path"
    fi
    if [ "$cr_dry" -eq 1 ]; then
        info "Dry run: would create $cr_path"
        return 0
    fi
    cr_parent=$(dirname "$cr_path")
    if { [ -d "$cr_parent" ] || mkdir -p -- "$cr_parent"; } && { : >"$cr_path"; } 2>/dev/null; then
        info "Created $cr_path"
        return 0
    fi
    error "Failed to create $cr_path"
    return 1
}
_export create

# Function: write
# Description: Puts content into a file: the content argument followed by a newline, or
#   the piped input as it is. Replaces the file, or adds to it with --append. Missing
#   parent folders are created.
# Arguments:
#   $1 - content (string, optional): The text to write. Without it, the piped input.
# Flags:
#   --to FILE         The file to write (required)
#   --append          Add to the end of the file; creates it if needed
#   --force           Replace an existing file, with a warning
#   --dry-run         Log what would be written, change nothing
# Settings:
#   SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.
# Returns:
#   0  - Written (or a dry run)
#   1  - Could not be written
#   2  - Refused: the file exists and neither --force nor --append was given
#   64 - Usage error
# Examples:
#   write --to notes.txt "hello"
#   echo "hello" | write --to notes.txt --append
write() {
    local wr_to="" wr_have_to=0 wr_append=0 wr_force=0 wr_dry=0 wr_content="" wr_have=0
    local wr_parent wr_status
    while [ $# -gt 0 ]; do
        case "$1" in
            --to)
                if [ $# -lt 2 ]; then
                    error "write: --to needs a value"
                    return 64
                fi
                wr_to=$2
                wr_have_to=1
                shift 2
                continue
                ;;
            --append) wr_append=1; shift; continue ;;
            --force) wr_force=1; shift; continue ;;
            --dry-run) wr_dry=1; shift; continue ;;
            --) shift ;;
            -?*) error "write: unknown flag: $1"; return 64 ;;
        esac
        [ $# -gt 0 ] || break
        if [ "$wr_have" -eq 1 ]; then
            error "write: takes one content argument; quote the text"
            return 64
        fi
        wr_content=$1
        wr_have=1
        shift
    done
    if [ "$wr_have_to" -eq 0 ] || [ -z "$wr_to" ]; then
        error "write: --to is required"
        return 64
    fi
    if [ "$wr_have" -eq 0 ] && [ -t 0 ]; then
        error "write: give the content as an argument, or pipe it in"
        return 64
    fi
    _read_setting SHTUFF_DRY_RUN off on off
    [ "$_shtuff_setting" = off ] || wr_dry=1

    if [ -d "$wr_to" ]; then
        error "Failed to write $wr_to: it is a folder"
        return 1
    fi
    if [ "$wr_append" -eq 0 ] && { [ -e "$wr_to" ] || [ -L "$wr_to" ]; }; then
        if [ "$wr_force" -eq 0 ]; then
            error "write: $wr_to already exists; use --force to overwrite it, or --append"
            return 2
        fi
        [ "$wr_dry" -eq 1 ] || warn "write: overwriting $wr_to"
    fi
    if [ "$wr_dry" -eq 1 ]; then
        if [ "$wr_append" -eq 1 ]; then
            info "Dry run: would append to $wr_to"
        else
            info "Dry run: would write $wr_to"
        fi
        return 0
    fi
    wr_parent=$(dirname "$wr_to")
    if [ ! -d "$wr_parent" ] && ! mkdir -p -- "$wr_parent"; then
        error "Failed to write $wr_to"
        return 1
    fi
    if [ "$wr_have" -eq 1 ]; then
        if [ "$wr_append" -eq 1 ]; then
            { printf '%s\n' "$wr_content" >>"$wr_to"; } 2>/dev/null
        else
            { printf '%s\n' "$wr_content" >"$wr_to"; } 2>/dev/null
        fi
    elif [ "$wr_append" -eq 1 ]; then
        { cat >>"$wr_to"; } 2>/dev/null
    else
        { cat >"$wr_to"; } 2>/dev/null
    fi
    wr_status=$?
    if [ "$wr_status" -eq 0 ]; then
        info "Wrote $wr_to"
        return 0
    fi
    error "Failed to write $wr_to"
    return 1
}
_export write

# Function: is_file
# Description: Checks whether a path is a file (or a link to one).
# Arguments:
#   $1 - path (string, required): The path to check.
# Returns:
#   0  - It is a file
#   1  - It is not
#   64 - Usage error
# Examples:
#   if is_file notes.txt; then info "found it"; fi
is_file() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        error "is_file: expected one path"
        return 64
    fi
    [ -f "$1" ]
}
_export is_file

# Function: is_directory
# Description: Checks whether a path is a folder (or a link to one).
# Arguments:
#   $1 - path (string, required): The path to check.
# Returns:
#   0  - It is a folder
#   1  - It is not
#   64 - Usage error
# Examples:
#   if is_directory logs; then info "logs exist"; fi
is_directory() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        error "is_directory: expected one path"
        return 64
    fi
    [ -d "$1" ]
}
_export is_directory
