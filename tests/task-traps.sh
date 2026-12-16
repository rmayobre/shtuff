# shellcheck disable=SC2154 # Handles are set by async through --handle.
# Spec 004: trap handling. chain keeps the script's own traps, stragglers are ended at
# exit with a warning, and off leaves traps alone. Each case runs in a subshell, which
# runs its own EXIT trap when it ends.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
export SHTUFF_LOG_TERMINAL

echo "--- chain: the script's EXIT trap still runs, after the framework's cleanup"
(
    trap 'echo "script exit trap"' EXIT
    async --handle job sh -c 'exit 0'
    _get_trap EXIT
    case "$_shtuff_trap" in *_handle_task_signal*) echo "while pending: framework handler" ;; *) echo "while pending: $_shtuff_trap" ;; esac
    await --display none "$job" >/dev/null 2>&1
    echo "after await"
)

echo "--- a task never awaited is ended at exit"
(
    async --handle job sleep 30
    echo "$job" > straggler.pid
    exit 0
)
echo "subshell ended"
if kill -0 "$(cat straggler.pid)" 2>/dev/null; then echo "straggler: still running"; else echo "straggler: ended"; fi

echo "--- own: the framework's handler cleans up"
(
    async --trap own --handle job sleep 30
    exit 0
)

echo "--- off sets no traps; close_async_processes cleans up by hand"
(
    async --trap off --handle job sleep 30
    echo "$job" > off.pid
    _get_trap EXIT
    echo "trap with off: [$_shtuff_trap]"
    close_async_processes
    if kill -0 "$(cat off.pid)" 2>/dev/null; then echo "after close: still running"; else echo "after close: ended"; fi
)
async --trap sometimes true 2>/dev/null; echo "bad trap value: $?"
