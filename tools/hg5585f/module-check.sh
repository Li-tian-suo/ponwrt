#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init module-check

manifest="$TOOLS_DIR_LOCAL/config/verify-rx07.manifest"
rootfs="$KERNEL_BUILD_DIR/root.squashfs+pkg=4e26d328"
remote=0
while (( $# )); do
    case "$1" in
        --manifest) manifest="$2"; shift 2 ;;
        --rootfs) rootfs="$2"; shift 2 ;;
        --remote) remote=1; shift ;;
        -h|--help)
            printf 'Usage: %s [--manifest FILE] [--rootfs FILE] [--remote]\n' "$0"
            exit 0
            ;;
        *) die "unknown argument: $1" 80 ;;
    esac
done
require_file "$manifest"
require_file "$rootfs"
source "$manifest"
UNSQUASHFS="$BUILD_DIR/staging_dir/host/bin/unsquashfs4"
[[ -x "$UNSQUASHFS" ]] || UNSQUASHFS="$(command -v unsquashfs4 || command -v unsquashfs || true)"
[[ -x "$UNSQUASHFS" ]] || die "unsquashfs is unavailable" 81

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$UNSQUASHFS" -cat "$rootfs" lib/modules/6.18.60/mt7915e.ko > "$tmp/mt7915e.ko"
"$UNSQUASHFS" -cat "$rootfs" lib/firmware/airoha/an7581_mt7916_clanker_rv32.bin > "$tmp/clanker.rv32"
"$UNSQUASHFS" -cat "$rootfs" lib/firmware/airoha/an7581_mt7916_clanker_data.bin > "$tmp/clanker.data"
[[ "$(sha256_file "$tmp/mt7915e.ko")" == "$EXPECTED_MT7915E_SHA256" ]] || die "mt7915e.ko hash mismatch" 82
[[ "$(sha256_file "$tmp/clanker.rv32")" == "$EXPECTED_CLANKER_RV32_SHA256" ]] || die "Clanker RV32 hash mismatch" 83
[[ "$(sha256_file "$tmp/clanker.data")" == "$EXPECTED_CLANKER_DATA_SHA256" ]] || die "Clanker DATA hash mismatch" 84
log "local module and firmware hashes PASS"

if (( remote == 1 )); then
    require_command ssh
    {
        ssh "$DEVICE_USER@$DEVICE_HOST" uname -a
        ssh "$DEVICE_USER@$DEVICE_HOST" cat /sys/module/mt7915e/parameters/npu_enable
        ssh "$DEVICE_USER@$DEVICE_HOST" cat /sys/module/mt7915e/parameters/wed_enable
        ssh "$DEVICE_USER@$DEVICE_HOST" sha256sum /lib/modules/6.18.60/mt7915e.ko
        ssh "$DEVICE_USER@$DEVICE_HOST" sha256sum /lib/firmware/airoha/an7581_mt7916_clanker_rv32.bin
        ssh "$DEVICE_USER@$DEVICE_HOST" sha256sum /lib/firmware/airoha/an7581_mt7916_clanker_data.bin
    } | tee -a "$LOG_FILE"
fi
