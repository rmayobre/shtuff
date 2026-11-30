#!/usr/bin/env bash
# Tests scan against a real listening socket. Needs python3 to open the listener;
# skipped without it.
#
#   bash tests/scan_test.sh

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v python3 >/dev/null 2>&1 || { echo "SKIP  scan tests (python3 not installed)"; exit 0; }

source "$ROOT/shtuff-core.sh" 2>/dev/null
LOG_TIMESTAMP=false

PORT=$(( 20000 + RANDOM % 20000 ))
python3 -I -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1 &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null' EXIT
for _ in 1 2 3 4 5 6 7 8 9 10; do
    (echo >/dev/tcp/127.0.0.1/"$PORT") 2>/dev/null && break
    sleep 0.3
done

failures=0
check() {  # name expected_rc actual_rc
    if [[ "$2" == "$3" ]]; then echo "PASS  $1"; else echo "FAIL  $1 (want rc=$2, got rc=$3)"; failures=$((failures + 1)); fi
}

scan --port "$PORT" >/dev/null 2>&1;             check "listening port is in use" 1 $?
scan --port $(( PORT + 1 )) >/dev/null 2>&1;     check "unused port is free" 0 $?

# An outbound connection to the listener must not make an unrelated port look busy.
exec 3<>/dev/tcp/127.0.0.1/"$PORT"
scan --port $(( PORT + 2 )) >/dev/null 2>&1;     check "open connection does not affect other ports" 0 $?
exec 3>&-

scan --port 0 >/dev/null 2>&1;                   check "port 0 is invalid" 2 $?
scan --port 70000 >/dev/null 2>&1;               check "port 70000 is invalid" 2 $?
scan --port abc >/dev/null 2>&1;                 check "non-numeric port is invalid" 2 $?

(( failures > 0 )) && { echo "scan tests FAILED ($failures)"; exit 1; }
echo "scan tests passed"
