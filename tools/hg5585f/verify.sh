#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init verify

manifest="$TOOLS_DIR_LOCAL/config/verify-rx07.manifest"
artifact_dir="$RUN_ARTIFACT_DIR"
keep_temp=0
device_check=0
while (( $# )); do
    case "$1" in
        --manifest) manifest="$2"; shift 2 ;;
        --artifact-dir) artifact_dir="$2"; shift 2 ;;
        --keep-temp) keep_temp=1; shift ;;
        --device-check) device_check=1; shift ;;
        -h|--help)
            printf 'Usage: %s [--manifest FILE] [--artifact-dir DIR] [--keep-temp] [--device-check]\n' "$0"
            exit 0
            ;;
        *) die "unknown argument: $1" 50 ;;
    esac
done
require_file "$manifest"
# shellcheck source=/dev/null
source "$manifest"
for variable in     EXPECTED_SYSUPGRADE_SHA256 EXPECTED_RECOVERY_SHA256 EXPECTED_SYSUPGRADE_KERNEL_SHA256     EXPECTED_DTB_SHA256 EXPECTED_ROOTFS_SHA256 EXPECTED_RECOVERY_KERNEL_SHA256     EXPECTED_MT7915E_SHA256 EXPECTED_CLANKER_RV32_SHA256 EXPECTED_CLANKER_DATA_SHA256     EXPECTED_MODULE_AUTOLOAD EXPECTED_KMOD_MT7915E EXPECTED_NPU_PARAMS EXPECTED_WEDPPE     EXPECTED_SUPPORTED_DEVICES EXPECTED_METADATA_VERSION EXPECTED_METADATA_BOARD     EXPECTED_METADATA_TARGET EXPECTED_SIGNATURE_STATUS; do
    [[ -n "${!variable:-}" ]] || die "verification manifest is missing $variable" 51
done

sys_source="$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME"
rec_source="$TARGET_IMAGE_DIR/$RECOVERY_NAME"
sys_image="$artifact_dir/$SYSUPGRADE_NAME"
rec_image="$artifact_dir/$RECOVERY_NAME"
kernel_source="$KERNEL_BUILD_DIR/Image"
initramfs_source="$KERNEL_BUILD_DIR/Image-initramfs"
dtb_source="$KERNEL_BUILD_DIR/image-an7581-fiberhome-hg5585f-ct.dtb"
rootfs_source="$KERNEL_BUILD_DIR/root.squashfs+pkg=4e26d328"
for file in "$sys_source" "$rec_source" "$sys_image" "$rec_image" "$kernel_source" "$initramfs_source" "$dtb_source" "$rootfs_source"; do
    require_file "$file"
done

DUMPIMAGE="$BUILD_DIR/staging_dir/host/bin/dumpimage"
MKIMAGE="$BUILD_DIR/staging_dir/host/bin/mkimage"
UNSQUASHFS="$BUILD_DIR/staging_dir/host/bin/unsquashfs4"
FWTOOL="$BUILD_DIR/staging_dir/host/bin/fwtool"
[[ -x "$DUMPIMAGE" ]] || DUMPIMAGE="$(command -v dumpimage || true)"
[[ -x "$MKIMAGE" ]] || MKIMAGE="$(command -v mkimage || true)"
[[ -x "$UNSQUASHFS" ]] || UNSQUASHFS="$(command -v unsquashfs4 || command -v unsquashfs || true)"
[[ -x "$DUMPIMAGE" ]] || die "missing dumpimage" 52
[[ -x "$MKIMAGE" ]] || die "missing mkimage" 52
[[ -x "$UNSQUASHFS" ]] || die "missing unsquashfs" 52
[[ -x "$FWTOOL" ]] || die "missing fwtool" 52
require_command python3

temp_dir="$artifact_dir/.verify-$RUN_ID"
case "$temp_dir" in
    "$artifact_dir"/.verify-*) rm -rf "$temp_dir" ;;
    *) die "unsafe verification temporary path: $temp_dir" 53 ;;
esac
mkdir -p "$temp_dir/sysupgrade" "$temp_dir/recovery"
cleanup() { (( keep_temp )) || rm -rf "$temp_dir"; }
trap cleanup EXIT

component_fail() {
    printf 'FAIL %s\n' "$*" | tee -a "$LOG_FILE"
    return 1
}

component_ok() {
    printf 'PASS %s\n' "$*" | tee -a "$LOG_FILE"
}

extract_component() {
    local image="$1" index="$2" output="$3"
    "$DUMPIMAGE" -T flat_dt -p "$index" -o "$output" "$image" >>"$LOG_FILE"
    [[ -s "$output" ]]
}

decompress_image() {
    local input="$1" output="$2" magic
    magic=$(od -An -tx1 -N4 "$input" | tr -d ' \n')
    case "$magic" in
        1f8b*) gzip -dc "$input" > "$output" ;;
        fd377a58*) xz -dc "$input" > "$output" ;;
        5d*|6d*) xz --format=lzma -dc "$input" > "$output" ;;
        28b52ffd) zstd -dcq "$input" > "$output" ;;
        *) cp -f "$input" "$output" ;;
    esac
}

verify_fwtool_metadata() {
    local image="$1" metadata_file="$temp_dir/sysupgrade/fwtool-metadata.json"
    local signature_file="$temp_dir/sysupgrade/fwtool-signature.ucert"
    local metadata_summary signature_status
    "$FWTOOL" -i "$metadata_file" "$image" >>"$LOG_FILE" 2>&1 || {
        component_fail "sysupgrade fwtool metadata is missing"
        return 1
    }
    [[ -s "$metadata_file" ]] || { component_fail "sysupgrade fwtool metadata is empty"; return 1; }
    metadata_summary=$(python3 - "$metadata_file" "$EXPECTED_SUPPORTED_DEVICES" \
        "$EXPECTED_METADATA_VERSION" "$EXPECTED_METADATA_BOARD" "$EXPECTED_METADATA_TARGET" <<'PY'
import json
import sys

path, expected_devices, expected_version, expected_board, expected_target = sys.argv[1:]
with open(path, encoding='utf-8') as stream:
    data = json.load(stream)
expected_device_list = expected_devices.split()
if data.get('supported_devices') != expected_device_list:
    raise SystemExit(
        f"supported_devices expected={expected_device_list} actual={data.get('supported_devices')}"
    )
if data.get('metadata_version') != expected_version:
    raise SystemExit(
        f"metadata_version expected={expected_version} actual={data.get('metadata_version')}"
    )
version = data.get('version') or {}
if version.get('board') != expected_board:
    raise SystemExit(f"board expected={expected_board} actual={version.get('board')}")
if version.get('target') != expected_target:
    raise SystemExit(f"target expected={expected_target} actual={version.get('target')}")
print(','.join(data['supported_devices']))
print(data['metadata_version'])
print(version['target'])
print(version['board'])
PY
) || { component_fail "sysupgrade fwtool metadata contract mismatch"; return 1; }

    if "$FWTOOL" -s "$signature_file" "$image" >/dev/null 2>&1 && [[ -s "$signature_file" ]]; then
        signature_status=present
    else
        signature_status=absent
    fi
    [[ "$signature_status" == "$EXPECTED_SIGNATURE_STATUS" ]] || {
        component_fail "sysupgrade signature expected=$EXPECTED_SIGNATURE_STATUS actual=$signature_status"
        return 1
    }
    printf '%s\n%s\n' "$metadata_summary" "$signature_status" > "$temp_dir/sysupgrade/metadata-result.txt"
}

verify_sysupgrade() {
    local actual
    actual=$(sha256_file "$sys_image")
    [[ "$actual" == "$EXPECTED_SYSUPGRADE_SHA256" ]] || { component_fail "sysupgrade SHA256 expected=$EXPECTED_SYSUPGRADE_SHA256 actual=$actual"; return 1; }
    "$MKIMAGE" -l "$sys_image" >>"$LOG_FILE" 2>&1 || { component_fail "sysupgrade FIT structure"; return 1; }
    verify_fwtool_metadata "$sys_image" || return 1
    extract_component "$sys_image" 0 "$temp_dir/sysupgrade/kernel.payload" || { component_fail "sysupgrade kernel extraction"; return 1; }
    extract_component "$sys_image" 1 "$temp_dir/sysupgrade/fdt.payload" || { component_fail "sysupgrade DTB extraction"; return 1; }
    extract_component "$sys_image" 2 "$temp_dir/sysupgrade/rootfs.payload" || { component_fail "sysupgrade rootfs extraction"; return 1; }
    decompress_image "$temp_dir/sysupgrade/kernel.payload" "$temp_dir/sysupgrade/kernel.decompressed"
    cmp -s "$temp_dir/sysupgrade/kernel.decompressed" "$kernel_source" || { component_fail "sysupgrade kernel differs from current Image"; return 1; }
    local kernel_sha
    kernel_sha=$(sha256_file "$temp_dir/sysupgrade/kernel.decompressed")
    [[ "$kernel_sha" == "$EXPECTED_SYSUPGRADE_KERNEL_SHA256" ]] || { component_fail "sysupgrade kernel SHA256 mismatch"; return 1; }
    cmp -s "$temp_dir/sysupgrade/fdt.payload" "$dtb_source" || { component_fail "sysupgrade DTB differs from current build DTB"; return 1; }
    local dtb_sha
    dtb_sha=$(sha256_file "$temp_dir/sysupgrade/fdt.payload")
    [[ "$dtb_sha" == "$EXPECTED_DTB_SHA256" ]] || { component_fail "sysupgrade DTB SHA256 mismatch"; return 1; }

    local rootfs_size payload_size aligned_size extra
    rootfs_size=$(stat -c %s "$rootfs_source")
    payload_size=$(stat -c %s "$temp_dir/sysupgrade/rootfs.payload")
    aligned_size=$(( (rootfs_size + 4095) / 4096 * 4096 ))
    [[ "$payload_size" -eq "$aligned_size" ]] || { component_fail "rootfs alignment expected=$aligned_size actual=$payload_size"; return 1; }
    head -c "$rootfs_size" "$temp_dir/sysupgrade/rootfs.payload" > "$temp_dir/sysupgrade/rootfs.effective"
    cmp -s "$temp_dir/sysupgrade/rootfs.effective" "$rootfs_source" || { component_fail "rootfs effective bytes differ"; return 1; }
    extra=$((payload_size - rootfs_size))
    if (( extra > 0 )); then
        tail -c "$extra" "$temp_dir/sysupgrade/rootfs.payload" | cmp -s - <(head -c "$extra" /dev/zero) || { component_fail "rootfs padding is not all zero"; return 1; }
    fi
    local rootfs_sha
    rootfs_sha=$(sha256_file "$temp_dir/sysupgrade/rootfs.effective")
    [[ "$rootfs_sha" == "$EXPECTED_ROOTFS_SHA256" ]] || { component_fail "rootfs effective SHA256 mismatch"; return 1; }

    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" lib/modules/6.18.60/mt7915e.ko > "$temp_dir/sysupgrade/mt7915e.ko" || { component_fail "mt7915e.ko missing"; return 1; }
    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" lib/firmware/airoha/an7581_mt7916_clanker_rv32.bin > "$temp_dir/sysupgrade/clanker-rv32.bin" || { component_fail "Clanker RV32 missing"; return 1; }
    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" lib/firmware/airoha/an7581_mt7916_clanker_data.bin > "$temp_dir/sysupgrade/clanker-data.bin" || { component_fail "Clanker DATA missing"; return 1; }
    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" etc/modules.d/mt7915e > "$temp_dir/sysupgrade/mt7915e.modules" || { component_fail "module autoload configuration missing"; return 1; }
    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" lib/apk/db/installed > "$temp_dir/sysupgrade/apk-installed" || { component_fail "APK database missing"; return 1; }
    "$UNSQUASHFS" -cat "$temp_dir/sysupgrade/rootfs.payload" www/luci-static/resources/view/wedppe/overview.js >/dev/null || { component_fail "WED/PPE LuCI overview missing"; return 1; }

    local module_sha rv32_sha data_sha autoload
    module_sha=$(sha256_file "$temp_dir/sysupgrade/mt7915e.ko")
    rv32_sha=$(sha256_file "$temp_dir/sysupgrade/clanker-rv32.bin")
    data_sha=$(sha256_file "$temp_dir/sysupgrade/clanker-data.bin")
    autoload=$(tr -d '\r\n' < "$temp_dir/sysupgrade/mt7915e.modules")
    [[ "$module_sha" == "$EXPECTED_MT7915E_SHA256" ]] || { component_fail "mt7915e.ko SHA256 mismatch"; return 1; }
    [[ "$rv32_sha" == "$EXPECTED_CLANKER_RV32_SHA256" ]] || { component_fail "Clanker RV32 SHA256 mismatch"; return 1; }
    [[ "$data_sha" == "$EXPECTED_CLANKER_DATA_SHA256" ]] || { component_fail "Clanker DATA SHA256 mismatch"; return 1; }
    [[ "$autoload" == "$EXPECTED_MODULE_AUTOLOAD" ]] || { component_fail "module autoload mismatch actual=$autoload"; return 1; }

    apk_version() {
        local package_name="$1"
        awk -v wanted="$package_name" '
            BEGIN { RS=""; FS="\n" }
            {
                p=""; v="";
                for (i=1; i<=NF; i++) {
                    if ($i ~ /^P:/) p=substr($i,3);
                    if ($i ~ /^V:/) v=substr($i,3);
                }
                if (p == wanted) { print v; exit }
            }
        ' "$temp_dir/sysupgrade/apk-installed"
    }
    [[ "$(apk_version kmod-mt7915e)" == "$EXPECTED_KMOD_MT7915E" ]] || { component_fail "kmod-mt7915e version mismatch"; return 1; }
    [[ "$(apk_version hg5585f-mt7916-npu-params)" == "$EXPECTED_NPU_PARAMS" ]] || { component_fail "NPU params package version mismatch"; return 1; }
    [[ "$(apk_version luci-app-wedppe)" == "$EXPECTED_WEDPPE" ]] || { component_fail "luci-app-wedppe version mismatch"; return 1; }

    local metadata_devices metadata_version metadata_target metadata_board signature_status
    {
        IFS= read -r metadata_devices
        IFS= read -r metadata_version
        IFS= read -r metadata_target
        IFS= read -r metadata_board
        IFS= read -r signature_status
    } < "$temp_dir/sysupgrade/metadata-result.txt"
    printf 'SYSUPGRADE_SHA256=%s\nSYSUPGRADE_KERNEL_SHA256=%s\nDTB_SHA256=%s\nROOTFS_EFFECTIVE_SHA256=%s\nROOTFS_EFFECTIVE_SIZE=%s\nROOTFS_PAYLOAD_SIZE=%s\nROOTFS_ZERO_PADDING=%s\nMETADATA_SUPPORTED_DEVICES=%s\nMETADATA_VERSION=%s\nMETADATA_TARGET=%s\nMETADATA_BOARD=%s\nSIGNATURE_STATUS=%s\n'         "$actual" "$kernel_sha" "$dtb_sha" "$rootfs_sha" "$rootfs_size" "$payload_size" "$extra"         "$metadata_devices" "$metadata_version" "$metadata_target" "$metadata_board" "$signature_status" > "$temp_dir/sysupgrade/result.txt"
    component_ok "sysupgrade"
}

verify_recovery() {
    local actual
    actual=$(sha256_file "$rec_image")
    [[ "$actual" == "$EXPECTED_RECOVERY_SHA256" ]] || { component_fail "recovery SHA256 expected=$EXPECTED_RECOVERY_SHA256 actual=$actual"; return 1; }
    "$MKIMAGE" -l "$rec_image" >>"$LOG_FILE" 2>&1 || { component_fail "recovery FIT structure"; return 1; }
    extract_component "$rec_image" 0 "$temp_dir/recovery/kernel.payload" || { component_fail "recovery kernel extraction"; return 1; }
    extract_component "$rec_image" 1 "$temp_dir/recovery/fdt.payload" || { component_fail "recovery DTB extraction"; return 1; }
    decompress_image "$temp_dir/recovery/kernel.payload" "$temp_dir/recovery/kernel.decompressed"
    cmp -s "$temp_dir/recovery/fdt.payload" "$dtb_source" || { component_fail "recovery DTB differs from current build DTB"; return 1; }
    local kernel_sha current_sha matches
    kernel_sha=$(sha256_file "$temp_dir/recovery/kernel.decompressed")
    current_sha=$(sha256_file "$initramfs_source")
    [[ "$kernel_sha" == "$EXPECTED_RECOVERY_KERNEL_SHA256" ]] || { component_fail "recovery kernel SHA256 mismatch"; return 1; }
    [[ "$current_sha" == "$EXPECTED_CURRENT_INITRAMFS_SHA256" ]] || { component_fail "current Image-initramfs SHA256 differs from pinned expectation"; return 1; }
    matches=0
    [[ "$kernel_sha" == "$current_sha" ]] && matches=1
    if (( matches == 0 )) && [[ "${ALLOW_RECOVERY_CURRENT_MISMATCH:-0}" != 1 ]]; then
        component_fail "recovery kernel differs from current Image-initramfs and mismatch is not explicitly pinned"
        return 1
    fi
    if [[ -n "${EXPECTED_RECOVERY_VERSION:-}" ]]; then
        strings -a "$temp_dir/recovery/kernel.decompressed" > "$temp_dir/recovery/strings"
        grep -Fq "Linux version $EXPECTED_RECOVERY_VERSION" "$temp_dir/recovery/strings" || { component_fail "recovery Linux version does not match $EXPECTED_RECOVERY_VERSION"; return 1; }
    fi
    if [[ -n "${EXPECTED_RECOVERY_BUILD_ID:-}" ]]; then
        grep -Fq "$EXPECTED_RECOVERY_BUILD_ID" "$temp_dir/recovery/strings" || { component_fail "recovery Build ID does not match pinned value"; return 1; }
    fi
    printf 'RECOVERY_SHA256=%s\nRECOVERY_KERNEL_SHA256=%s\nCURRENT_INITRAMFS_SHA256=%s\nRECOVERY_MATCHES_CURRENT=%s\n'         "$actual" "$kernel_sha" "$current_sha" "$matches" > "$temp_dir/recovery/result.txt"
    component_ok "recovery"
}

verify_device_sysupgrade() {
    local remote_image="$REMOTE_TMP_DIR/${sys_image##*/}" remote_sha output
    local ssh_options=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new)
    ssh "${ssh_options[@]}" "$DEVICE_USER@$DEVICE_HOST" "mkdir -p '$REMOTE_TMP_DIR'" >>"$LOG_FILE" 2>&1 || {
        component_fail "device sysupgrade check: unable to prepare remote directory"
        return 1
    }
    scp -O -q "${ssh_options[@]}" "$sys_image" "$DEVICE_USER@$DEVICE_HOST:$remote_image" >>"$LOG_FILE" 2>&1 || {
        component_fail "device sysupgrade check: upload failed"
        return 1
    }
    remote_sha=$(ssh "${ssh_options[@]}" "$DEVICE_USER@$DEVICE_HOST" "sha256sum '$remote_image'" 2>>"$LOG_FILE" | awk '{print $1}')
    [[ "$remote_sha" == "$(sha256_file "$sys_image")" ]] || {
        component_fail "device sysupgrade check: remote SHA256 mismatch"
        return 1
    }
    set +e
    output=$(ssh "${ssh_options[@]}" "$DEVICE_USER@$DEVICE_HOST" "sysupgrade -T '$remote_image'" 2>&1)
    local rc=$?
    set -e
    printf '%s\n' "$output" | tee -a "$LOG_FILE"
    printf '%s\n' "$output" > "$temp_dir/sysupgrade/device-sysupgrade-check.txt"
    if (( rc != 0 )) || grep -Eq 'Image metadata not present|Image check failed' <<< "$output"; then
        component_fail "device sysupgrade -T failed rc=$rc"
        return 1
    fi
    printf 'DEVICE_SYSUPGRADE_TEST=PASS\nDEVICE_SYSUPGRADE_OUTPUT=%s\n' "$(tr '\n' ' ' <<< "$output")" >> "$temp_dir/sysupgrade/result.txt"
}

sys_status=FAIL
rec_status=FAIL
set +e
verify_sysupgrade
sys_rc=$?
if (( sys_rc == 0 && device_check == 1 )); then
    verify_device_sysupgrade
    sys_rc=$?
fi
(( sys_rc == 0 )) && sys_status=PASS
verify_recovery
rec_rc=$?
(( rec_rc == 0 )) && rec_status=PASS
set -e

result_file="$artifact_dir/VERIFY-RESULT.txt"
result_tmp="$artifact_dir/.VERIFY-RESULT.txt.tmp.$$"
{
    printf 'REVISION=%s\nSYS_STATUS=%s\nRECOVERY_STATUS=%s\nDEVICE_CHECK=%s\n' "${REVISION:-unknown}" "$sys_status" "$rec_status" "$device_check"
    [[ -f "$temp_dir/sysupgrade/result.txt" ]] && cat "$temp_dir/sysupgrade/result.txt"
    [[ -f "$temp_dir/recovery/result.txt" ]] && cat "$temp_dir/recovery/result.txt"
    printf 'SYS_EXIT=%s\nRECOVERY_EXIT=%s\n' "$sys_rc" "$rec_rc"
} > "$result_tmp"
chmod 0444 "$result_tmp"
rm -f "$result_file"
mv -f "$result_tmp" "$result_file"
chmod 0444 "$result_file"
cat "$result_file"

if (( sys_rc == 0 && rec_rc == 0 )); then exit 0; fi
if (( sys_rc != 0 && rec_rc == 0 )); then exit 11; fi
if (( sys_rc == 0 && rec_rc != 0 )); then exit 12; fi
exit 13
