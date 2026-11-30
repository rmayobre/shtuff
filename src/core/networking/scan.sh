#!/usr/bin/env bash

# Function: scan
# Description: Validates a port number and checks whether it is currently bound
#              on the local host. Returns 0 if the port is valid and free,
#              1 if the port is in use, 2 if the port number is invalid, or 3 if the
#              port status cannot be determined on this system.
#
# Arguments:
#   --port PORT (integer, required): Port number to check (1–65535).
#   --dry-run (flag, optional): Print the system calls that would be executed without
#       running them. Defaults to IS_DRY_RUN if not specified.
#
# Globals:
#   IS_DRY_RUN (read): When "true", enables dry-run mode by default.
#
# Returns:
#   0 - Port number is valid and is not currently in use.
#   1 - Port is valid but is already bound (in use) on the host.
#   2 - Invalid arguments or port number out of range (not 1–65535).
#   3 - Cannot tell: none of ss, /proc/net/tcp, lsof or netstat is available.
#
# Examples:
#   scan --port 8080
#   scan --port 443
#   if scan --port "$PORT"; then
#       info "Port $PORT is available"
#   else
#       error "Port $PORT is already in use"
#   fi
function scan {
    local port=""
    local dry_run="${IS_DRY_RUN:-false}"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -p|--port)
                port="$2"
                shift 2
                ;;
            --dry-run)
                dry_run="true"
                shift
                ;;
            *)
                error "scan: unknown option: $1"
                return 2
                ;;
        esac
    done

    if [[ -z "$port" ]]; then
        error "scan: --port is required"
        return 2
    fi

    if ! [[ "$port" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
        error "scan: invalid port number: '$port' (must be an integer between 1 and 65535)"
        return 2
    fi

    if [[ "$dry_run" == "true" ]]; then
        echo "[DRY RUN] check if port $port is bound on localhost (via ss, /proc/net/tcp, lsof or netstat)"
        return 0
    fi

    debug "scan: checking port $port"

    # Each check prints nothing and returns 0 when the port is in use, 1 when it is free.
    # The first tool that exists is used; a missing tool never counts as "free".
    local in_use=""
    if command -v ss &>/dev/null; then
        if ss -tln 2>/dev/null | awk 'NR>1{print $4}' | grep -qE "(^|[:.])${port}$"; then
            in_use="ss"
        fi
    elif [[ -r /proc/net/tcp || -r /proc/net/tcp6 ]]; then
        # Only LISTEN sockets (state 0A) whose LOCAL port matches. A plain grep for the
        # port also matched remote-address columns and established connections.
        local hex_port proc_file
        local -a proc_files=()
        hex_port=$(printf "%04X" "$port")
        # tcp6 is absent when IPv6 is disabled, and some awks abort on a missing file.
        for proc_file in /proc/net/tcp /proc/net/tcp6; do
            [[ -r "$proc_file" ]] && proc_files+=("$proc_file")
        done
        if awk -v hp="$hex_port" 'FNR>1 && $4=="0A" { n=split($2,a,":"); if (toupper(a[n])==hp) f=1 } END { exit !f }' \
            "${proc_files[@]}" 2>/dev/null; then
            in_use="/proc/net/tcp"
        fi
    elif command -v lsof &>/dev/null; then
        # macOS and others without ss or /proc.
        if lsof -nP -iTCP:"$port" -sTCP:LISTEN -t 2>/dev/null | grep -q .; then
            in_use="lsof"
        fi
    elif command -v netstat &>/dev/null; then
        # BusyBox and BSD netstat: local address is column 4, state is the last column.
        if netstat -an 2>/dev/null | awk -v p="$port" '$NF=="LISTEN" && $4 ~ ("[.:]" p "$") { f=1 } END { exit !f }'; then
            in_use="netstat"
        fi
    else
        warn "scan: none of ss, /proc/net/tcp, lsof or netstat is available; cannot verify port status"
        return 3
    fi

    if [[ -n "$in_use" ]]; then
        debug "scan: port $port is in use (via $in_use)"
        return 1
    fi

    debug "scan: port $port is available"
    return 0
}
