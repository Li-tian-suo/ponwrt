#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init snapshot
require_command rsync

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

shopt -s nullglob
mt76_sources=("$KERNEL_BUILD_DIR"/mt76-*)
shopt -u nullglob
(( ${#mt76_sources[@]} == 1 )) || die "expected exactly one expanded mt76 source under $KERNEL_BUILD_DIR" 102
mt76_source="${mt76_sources[0]}"
[[ -f "$mt76_source/mt7915/npu.c" ]] || die "expanded mt76 source is incomplete: $mt76_source" 103

mkdir -p "$destination/airoha-kernel" "$destination/mt76" "$destination/mt76-package"
cp -a "$SOURCE_DIR/target/linux/airoha/." "$destination/airoha-kernel/"
cp -a "$SOURCE_DIR/package/kernel/mt76/." "$destination/mt76-package/"
rsync -a \
    --exclude="/*.mod.c" \
    --exclude="/mt7915/*.mod.c" \
    --include="/mt7915/" \
    --include="/mt7915/*.c" \
    --include="/mt7915/*.h" \
    --include="/mt7915/Makefile" \
    --include="/mt7915/Kconfig" \
    --include="/*.c" \
    --include="/*.h" \
    --include="/Makefile" \
    --include="/Kconfig" \
    --include="/LICENSE" \
    --exclude="*" \
    "$mt76_source/" "$destination/mt76/"
cat > "$destination/BUILD-INPUTS.txt" <<BUILD_INPUTS
label=$label
source_dir=$SOURCE_DIR
expanded_mt76_source=$mt76_source
build_dir=$BUILD_DIR
kernel_build_dir=$KERNEL_BUILD_DIR
mt76_upstream=21c0868e12ee8a40705c83cae12d189aafad6a18
BUILD_INPUTS
(
    cd "$destination"
    find . -type f -print0 | sort -z | xargs -0 sha256sum > SNAPSHOT-SHA256SUMS
)
ln -sfn "$label" "$snapshot_root/current"
log "snapshot created: $destination"
