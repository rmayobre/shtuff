#!/bin/sh
# Parity test runner for shtuff (spec 009).
#
# Usage:
#   tests/run.sh [--shell NAME]... [--install] [--built FILE] [--timeout SECONDS] [TEST...]
#
# Runs each test under every installed interpreter (bash, zsh, dash, busybox), cleans
# its output, and compares it with the expected file beside it. A test is a top-level
# tests/NAME.sh with a NAME.expected, NAME.expected.SHELL, or NAME.steps file beside it.
# Tests with a .steps file run under a pseudo-terminal through tests/pty-run.py.
#
# Options:
#   --shell NAME       Run only under this shell (bash, zsh, dash, busybox). Repeatable.
#   --install          Also run the real-install tests in tests/install/ (CI only).
#   --built FILE       Test the single built file instead of the source tree.
#   --timeout SECONDS  One time limit for every test (default 30, 600 in tests/install/).
#   TEST               Run only these tests, by name (copy, copy.sh, or tests/copy.sh).
#
# Exit codes:
#   0  - every test and check passed
#   1  - a test or check failed (the output says which)
#   64 - usage error

# zsh does not split unquoted variables by default; run this script as POSIX sh there.
if [ -n "${ZSH_VERSION:-}" ]; then emulate sh; fi

TESTS_DIR=$(unset CDPATH && cd -- "$(dirname -- "$0")" && pwd -P) || exit 1
REPO_DIR=$(dirname -- "$TESTS_DIR")

ALL_SHELLS="bash zsh dash busybox"
GRACE_SECONDS=2

usage_error() {
    printf 'run.sh: %s\n' "$1" >&2
    printf 'usage: tests/run.sh [--shell NAME]... [--install] [--built FILE] [--timeout SECONDS] [TEST...]\n' >&2
    exit 64
}

# --- Running a test in its shell ---------------------------------------------
# Runs a script file under the named shell, with any extra arguments.
run_in_shell() {
    run_shell=$1
    shift
    case "$run_shell" in
        busybox) busybox sh "$@" ;;
        *) "$run_shell" "$@" ;;
    esac
}

# Runs a test script inside the per-test directory, with input closed.
run_plain_test() {
    (cd "$work_dir" && run_in_shell "$1" "$2" </dev/null >"$out_file" 2>&1)
}

# Runs a terminal test through the pseudo-terminal helper.
run_steps_test() {
    case "$1" in
        busybox) set -- "$3" "$4" busybox sh "$2" ;;
        *) set -- "$3" "$4" "$1" "$2" ;;
    esac
    (cd "$work_dir" && python3 "$TESTS_DIR/pty-run.py" "$@" </dev/null >"$out_file" 2>&1)
}

# --- Internal entry points used for the time limit ---------------------------
# Re-running this script for one test lets run_with_limit end the whole test,
# including the shell it started.
case "${1:-}" in
    --run-plain)
        work_dir=$4
        out_file=$5
        run_plain_test "$2" "$3"
        exit $?
        ;;
    --run-steps)
        work_dir=$5
        out_file=$6
        run_steps_test "$2" "$3" "$4" "$7"
        exit $?
        ;;
esac

# --- Arguments ---------------------------------------------------------------
want_shells=""
with_install=0
built_file=""
timeout_override=""
selected=""

while [ $# -gt 0 ]; do
    case "$1" in
        --shell)
            [ $# -ge 2 ] || usage_error "--shell needs a value"
            case " $ALL_SHELLS " in
                *" $2 "*) ;;
                *) usage_error "unknown shell: $2 (expected one of: $ALL_SHELLS)" ;;
            esac
            want_shells="$want_shells $2"
            shift 2
            ;;
        --install) with_install=1; shift ;;
        --built)
            [ $# -ge 2 ] || usage_error "--built needs a file"
            built_file=$2
            shift 2
            ;;
        --timeout)
            [ $# -ge 2 ] || usage_error "--timeout needs a value"
            case "$2" in
                ''|*[!0-9]*|0) usage_error "--timeout must be a positive whole number of seconds" ;;
            esac
            timeout_override=$2
            shift 2
            ;;
        --) shift; break ;;
        -*) usage_error "unknown option: $1" ;;
        *) selected="$selected
$1"; shift ;;
    esac
done
while [ $# -gt 0 ]; do
    selected="$selected
$1"
    shift
done

if [ -n "$built_file" ]; then
    [ -f "$built_file" ] || usage_error "--built file not found: $built_file"
    SHTUFF_ROOT=$(unset CDPATH && cd -- "$(dirname -- "$built_file")" && pwd -P)/$(basename -- "$built_file")
else
    SHTUFF_ROOT=$REPO_DIR/shtuff
fi
# dash and ash cannot find the folder of a sourced file, so name it (spec 002). The
# built file ignores it; tests also use it to find tests/helpers/.
SHTUFF_HOME=$REPO_DIR
export SHTUFF_HOME
export SHTUFF_ROOT

# --- Shells ------------------------------------------------------------------
is_shell_installed() {
    case "$1" in
        busybox) command -v busybox >/dev/null 2>&1 && busybox sh -c ':' >/dev/null 2>&1 ;;
        *) command -v "$1" >/dev/null 2>&1 ;;
    esac
}

# The flavor the framework should pick under a shell (spec 001), for <SHELL> cleaning.
expected_flavor() {
    case "$1" in
        bash)
            major=$(bash -c 'echo "${BASH_VERSINFO[0]}"' 2>/dev/null)
            if [ "${major:-0}" -ge 4 ] 2>/dev/null; then echo bash; else echo ash; fi
            ;;
        zsh)
            major=$(zsh -c 'echo "${ZSH_VERSION%%.*}"' 2>/dev/null)
            if [ "${major:-0}" -ge 5 ] 2>/dev/null; then echo zsh; else echo ash; fi
            ;;
        *) echo ash ;;
    esac
}

[ -n "$want_shells" ] || want_shells=$ALL_SHELLS
ran_shells=""
skipped_shells=""
for sh_name in $ALL_SHELLS; do
    case " $want_shells " in
        *" $sh_name "*) ;;
        *) continue ;;
    esac
    if is_shell_installed "$sh_name"; then
        ran_shells="$ran_shells $sh_name"
    else
        skipped_shells="$skipped_shells $sh_name"
    fi
done

# --- Test discovery ----------------------------------------------------------
# A test is NAME.sh with NAME.expected, NAME.expected.SHELL, or NAME.steps beside it.
is_test() {
    t_base=${1%.sh}
    [ -f "$t_base.expected" ] || [ -f "$t_base.steps" ] && return 0
    for t_shell in $ALL_SHELLS; do
        [ -f "$t_base.expected.$t_shell" ] && return 0
    done
    return 1
}

list_tests_in() {
    for t_file in "$1"/*.sh; do
        [ -f "$t_file" ] || continue
        is_test "$t_file" && printf '%s\n' "$t_file"
    done
}

tests=""
if [ -n "$selected" ]; then
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        name=${name##*/}
        name=${name%.sh}
        found=""
        for dir in "$TESTS_DIR" "$TESTS_DIR/install"; do
            if [ -f "$dir/$name.sh" ] && is_test "$dir/$name.sh"; then
                found=$dir/$name.sh
                break
            fi
        done
        [ -n "$found" ] || usage_error "unknown test: $name"
        # A real-install test never runs by name alone: it needs --install (CI only).
        if [ "$found" = "$TESTS_DIR/install/$name.sh" ] && [ "$with_install" -eq 0 ]; then
            usage_error "$name is a real-install test; it runs only with --install, in CI"
        fi
        tests="$tests
$found"
    done <<EOF
$selected
EOF
else
    tests=$(list_tests_in "$TESTS_DIR")
    if [ "$with_install" -eq 1 ] && [ -d "$TESTS_DIR/install" ]; then
        tests="$tests
$(list_tests_in "$TESTS_DIR/install")"
    fi
fi

# --- Output cleaning (spec 009) ----------------------------------------------
# Escapes a literal string for use in a sed pattern.
escape_sed() {
    printf '%s\n' "$1" | sed 's/[]\/$*.^[]/\\&/g'
}

# Cleans a test's output: log path, temp dir, timestamps, marked process IDs, and
# the flavor name are replaced with placeholders, in that order.
clean_output() {
    c_tmp=$(escape_sed "$2")
    c_tmp_real=$(escape_sed "$3")
    c_flavor=$4
    c_word='[^A-Za-z0-9_]'
    sed \
        -e "s/$c_tmp\/tmp\/shtuff-[0-9][0-9]*\/[0-9]\{8\}-[0-9]\{6\}-[0-9][0-9]*\.log/<LOG>/g" \
        -e "s/$c_tmp_real\/tmp\/shtuff-[0-9][0-9]*\/[0-9]\{8\}-[0-9]\{6\}-[0-9][0-9]*\.log/<LOG>/g" \
        -e "s/$c_tmp_real/<TMP>/g" \
        -e "s/$c_tmp/<TMP>/g" \
        -e 's/[0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\} [0-9]\{2\}:[0-9]\{2\}:[0-9]\{2\} [+-][0-9]\{4\}/<TIME>/g' \
        -e 's/pid=[0-9][0-9]*/pid=<PID>/g' \
        -e "s/^$c_flavor\$/<SHELL>/" \
        -e "s/^$c_flavor\($c_word\)/<SHELL>\1/" \
        -e "s/\($c_word\)$c_flavor\$/\1<SHELL>/" \
        -e ":again" \
        -e "s/\($c_word\)$c_flavor\($c_word\)/\1<SHELL>\2/" \
        -e "t again" \
        "$1"
}

# --- Running one test --------------------------------------------------------
# Prints a process and all its descendants, one ID per line, using POSIX ps.
list_tree() {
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

# Sends a signal to a process and all its descendants, so a test that leaves
# background jobs behind cannot outlive its time limit.
kill_tree() {
    for kt_pid in $(list_tree "$2"); do
        kill -"$1" "$kt_pid" 2>/dev/null
    done
}

# Runs a command with a time limit. Sets run_status to its exit code, or to "timeout"
# if it was ended. The command runs in the foreground, because a background job starts
# with Ctrl-C ignored, and a shell cannot trap a signal ignored on entry (tests of traps
# would break). A background watchdog checks once a second and ends the whole process
# tree when the limit passes.
run_with_limit() {
    rl_limit=$1
    rl_marker=$2
    rl_pidfile=$2.pid
    shift 2
    rm -f "$rl_pidfile"
    (
        rl_elapsed=0
        while [ "$rl_elapsed" -lt "$rl_limit" ]; do
            sleep 1
            rl_elapsed=$((rl_elapsed + 1))
        done
        rl_pid=$(cat "$rl_pidfile" 2>/dev/null)
        [ -n "$rl_pid" ] || exit 0
        : > "$rl_marker"
        kill_tree TERM "$rl_pid"
        sleep "$GRACE_SECONDS"
        kill_tree KILL "$rl_pid"
    ) &
    rl_watchdog=$!
    # shellcheck disable=SC2016 # $$ and "$@" belong to the inner shell.
    sh -c 'echo "$$" >"$0"; exec "$@"' "$rl_pidfile" "$@"
    run_status=$?
    rm -f "$rl_pidfile"
    kill_tree TERM "$rl_watchdog"
    # The shell may report "Terminated" for the watchdog it ended; that is noise here.
    wait "$rl_watchdog" 2>/dev/null
    [ -f "$rl_marker" ] && run_status=timeout
    return 0
}

pass_count=0
fail_count=0
timeout_count=0
skip_count=0
per_shell_tests=""
report=""

record() {
    printf '%-8s %-28s %s\n' "$1" "$2" "$3"
}

run_test() {
    test_file=$1
    shell_name=$2
    base=${test_file%.sh}
    name=${base#"$TESTS_DIR"/}

    limit=30
    case "$test_file" in
        "$TESTS_DIR"/install/*) limit=600 ;;
    esac
    [ -n "$timeout_override" ] && limit=$timeout_override

    expected=""
    if [ -f "$base.expected.$shell_name" ]; then
        expected=$base.expected.$shell_name
        case "
$per_shell_tests
" in
            *"
$name
"*) ;;
            *) per_shell_tests="$per_shell_tests
$name" ;;
        esac
    elif [ -f "$base.expected" ]; then
        expected=$base.expected
    fi
    steps=""
    [ -f "$base.steps" ] && steps=$base.steps

    if [ -n "$steps" ] && ! command -v python3 >/dev/null 2>&1; then
        record SKIP "$name" "$shell_name (python3 not found)"
        skip_count=$((skip_count + 1))
        return
    fi

    run_dir=$(mktemp -d "$tmp_base/shtuff-test.XXXXXX") || {
        record FAIL "$name" "$shell_name (could not create a temporary directory)"
        fail_count=$((fail_count + 1))
        return
    }
    run_dir_real=$(cd "$run_dir" && pwd -P)
    work_dir=$run_dir/work
    out_file=$run_dir/output
    mkdir -p "$work_dir" "$run_dir/home" "$run_dir/tmp"

    if [ -n "$steps" ]; then
        run_with_limit "$limit" "$run_dir/timed-out" \
            env HOME="$run_dir/home" TMPDIR="$run_dir/tmp" \
            "$0" --run-steps "$shell_name" "$test_file" "$steps" "$work_dir" "$out_file" "$limit"
    else
        run_with_limit "$limit" "$run_dir/timed-out" \
            env HOME="$run_dir/home" TMPDIR="$run_dir/tmp" \
            "$0" --run-plain "$shell_name" "$test_file" "$work_dir" "$out_file"
    fi

    flavor=$(expected_flavor "$shell_name")
    clean_output "$out_file" "$run_dir" "$run_dir_real" "$flavor" >"$run_dir/cleaned"

    if [ "$run_status" = timeout ]; then
        record TIMEOUT "$name" "$shell_name (timed out after ${limit}s)"
        timeout_count=$((timeout_count + 1))
        report="${report}
--- $name under $shell_name: timed out after ${limit}s; output so far:
$(cat "$run_dir/cleaned")
"
    elif [ -n "$steps" ]; then
        if [ "$run_status" -eq 0 ]; then
            record PASS "$name" "$shell_name"
            pass_count=$((pass_count + 1))
        else
            record FAIL "$name" "$shell_name"
            fail_count=$((fail_count + 1))
            report="${report}
--- $name under $shell_name: terminal steps failed
$(cat "$run_dir/cleaned")
"
        fi
    else
        if diff -u "$expected" "$run_dir/cleaned" >"$run_dir/diff" 2>&1 && [ "$run_status" -eq 0 ]; then
            record PASS "$name" "$shell_name"
            pass_count=$((pass_count + 1))
        else
            record FAIL "$name" "$shell_name"
            fail_count=$((fail_count + 1))
            why=""
            [ "$run_status" -ne 0 ] && why=" (test exited with $run_status)"
            report="${report}
--- $name under $shell_name$why: expected (-) against actual (+), cleaned
$(cat "$run_dir/diff")
"
        fi
    fi
    rm -rf "$run_dir"
}

# --- Checks (spec 009) -------------------------------------------------------
# The folder for temporary files, without a trailing slash: macOS sets TMPDIR with one,
# and a doubled slash in the paths would keep the output cleaning from matching them.
tmp_base=${TMPDIR:-/tmp}
while [ "$tmp_base" != / ] && [ "${tmp_base%/}" != "$tmp_base" ]; do tmp_base=${tmp_base%/}; done

checks_failed=0
run_checks() {
    if [ -d "$REPO_DIR/lib" ]; then
        if ! sh "$TESTS_DIR/check-exports.sh" "$REPO_DIR/lib"; then
            checks_failed=1
        fi
    else
        printf 'check    %-28s %s\n' "exports" "skipped (no lib/ yet)"
    fi
    if [ -d "$REPO_DIR/flavors" ]; then
        if ! sh "$TESTS_DIR/check-overrides.sh" "$REPO_DIR/flavors" "$TESTS_DIR"; then
            checks_failed=1
        fi
    fi
    # Headers and settings for the generated reference (spec 012).
    if [ -d "$REPO_DIR/lib" ] && ! sh "$TESTS_DIR/check-docs.sh" "$REPO_DIR"; then
        checks_failed=1
    fi
}

# --- Main --------------------------------------------------------------------
printf 'shells run:%s\n' "${ran_shells:- none}"
printf 'shells skipped (not installed):%s\n' "${skipped_shells:- none}"
printf 'testing: %s\n\n' "$SHTUFF_ROOT"

run_checks

while IFS= read -r test_file; do
    [ -n "$test_file" ] || continue
    for shell_name in $ran_shells; do
        run_test "$test_file" "$shell_name"
    done
done <<EOF
$tests
EOF

# Documentation examples (spec 012), on a full run only: the hand-written pages run
# their examples, and the reference generated from the headers is parsed.
if [ -z "$selected" ] && [ -d "$REPO_DIR/docs" ] && [ -n "$ran_shells" ]; then
    # shellcheck disable=SC2086 # The shell list is split on purpose.
    if ! sh "$TESTS_DIR/check-examples.sh" "$REPO_DIR/docs" "$SHTUFF_ROOT" $ran_shells; then
        checks_failed=1
    fi
    reference_dir=$(mktemp -d "$tmp_base/shtuff-reference.XXXXXX") || exit 1
    # shellcheck disable=SC2086 # The shell list is split on purpose.
    if ! sh "$REPO_DIR/website/generate-reference.sh" "$reference_dir" >/dev/null ||
        ! sh "$TESTS_DIR/check-examples.sh" --syntax-only "$reference_dir" "$SHTUFF_ROOT" $ran_shells; then
        checks_failed=1
    fi
    rm -rf "$reference_dir"
fi

if [ -n "$report" ]; then
    printf '%s\n' "$report"
fi

printf '\nsummary: %d passed, %d failed, %d timed out, %d skipped\n' \
    "$pass_count" "$fail_count" "$timeout_count" "$skip_count"
if [ -n "$per_shell_tests" ]; then
    printf 'tests with per-shell expected files:%s\n' "$(printf '%s' "$per_shell_tests" | tr '\n' ' ')"
fi
[ "$checks_failed" -eq 0 ] || printf 'checks: failed (see above)\n'

if [ "$fail_count" -gt 0 ] || [ "$timeout_count" -gt 0 ] || [ "$checks_failed" -ne 0 ]; then
    exit 1
fi
exit 0
