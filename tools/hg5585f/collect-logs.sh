#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init collect-logs

label=$(date -u +%Y%m%dT%H%M%SZ)
serial_file=''
remote=0
while (( $# )); do
    case "$1" in
        --label) label="$2"; shift 2 ;;
        --serial-file) serial_file="$2"; shift 2 ;;
        --remote) remote=1; shift ;;
        -h|--help)
            printf 'Usage: %s [--label NAME] [--serial-file FILE] [--remote]\n' "$0"
            exit 0
            ;;
        *) die "unknown argument: $1" 90 ;;
    esac
done
[[ -n "$serial_file" || "$remote" -eq 1 ]] || die "select --serial-file and/or --remote" 91
collection="$LOG_DIR/collections/$label"
mkdir -p "$collection"
if [[ -n "$serial_file" ]]; then
    require_file "$serial_file"
    cp -f "$serial_file" "$collection/serial.log"
    sha256sum "$collection/serial.log" > "$collection/serial.sha256"
fi
if (( remote == 1 )); then
    require_command ssh
    ssh "$DEVICE_USER@$DEVICE_HOST" '
        date -Is
        uname -a
        cat /proc/cmdline
        lsmod
        dmesg
        cat /sys/module/mt7915e/parameters/npu_enable 2>&1
        cat /sys/module/mt7915e/parameters/wed_enable 2>&1
        iw dev 2>&1
        ip -brief address 2>&1
        logread 2>&1 | tail -n 500
    ' > "$collection/remote.txt"
    sha256sum "$collection/remote.txt" > "$collection/remote.sha256"
fi
find "$collection" -maxdepth 1 -type f -printf '%f %s bytes\n' | sort | tee -a "$LOG_FILE"
