#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init snapshot

label=$(date -u +%Y%m%dT%H%M%SZ)
while (( $# )); do
    case "$1" in
        --label) label="$2"; shift 2 ;;
        -h|--help)
            printf 'Usage: %s [--label NAME]\n' "$0"
            exit 0
            ;;
        *) die "unknown argument: $1" 100 ;;
    esac
done
snapshot_root="$SNAPSHOT_DIR"
destination="$snapshot_root/$label"
[[ ! -e "$destination" ]] || die "snapshot already exists: $destination" 101
mkdir -p "$destination/airoha-kernel" "$destination/mt76"
cp -a "$SOURCE_DIR/target/linux/airoha/." "$destination/airoha-kernel/"
cp -a "$SOURCE_DIR/package/kernel/mt76/." "$destination/mt76/"
(
    cd "$destination"
    find . -type f -print0 | sort -z | xargs -0 sha256sum > SNAPSHOT-SHA256SUMS
)
ln -sfn "$destination" "$snapshot_root/current"
log "snapshot created: $destination"
