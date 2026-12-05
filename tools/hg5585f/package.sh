#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init package

usage() {
    cat <<'EOF'
Usage: package.sh <action> [options]

Actions:
  fit          Install packages and package both FIT images from existing objects
  sysupgrade   Package only the sysupgrade FIT
  recovery     Package only the recovery FIT
  install      Refresh the installed rootfs and image manifest
  rootfs       Run target/install using existing build caches
  apk          Install one or more local APKs into a target root with host apk

Options:
  --force             Replace an existing image
  --apk FILE          APK to install for the apk action; repeatable
  --apk-root DIR      Existing rootfs root used by the apk action
EOF
}

action=''
force=0
apk_files=()
apk_root=''
while (( $# )); do
    case "$1" in
        fit|sysupgrade|recovery|install|rootfs|apk) action="$1"; shift ;;
        --force) force=1; shift ;;
        --apk) apk_files+=("$2"); shift 2 ;;
        --apk-root) apk_root="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown argument: $1" 40 ;;
    esac
done
[[ -n "$action" ]] || { usage >&2; exit 40; }
mkdir -p "$RUN_ARTIFACT_DIR" "$TARGET_IMAGE_DIR"

host_tool() {
    local name="$1" candidate="$BUILD_DIR/staging_dir/host/bin/$1"
    if [[ -x "$candidate" ]]; then
        printf '%s\n' "$candidate"
    else
        command -v "$name" 2>/dev/null || die "missing host tool: $name" 41
    fi
}

install_manifest() {
    run_make "$BUILD_DIR" -C target/linux/airoha/image "TOPDIR=$BUILD_DIR" "IB=1" install
}

package_target() {
    local target="$1" output="$2"
    if [[ -s "$output" && "$force" -eq 0 ]]; then
        log "reuse existing output: $output"
        return 0
    fi
    if [[ -s "$output" ]]; then
        atomic_copy_readonly "$output" "$RUN_ARTIFACT_DIR/${output##*/}.previous"
    fi
    run_make "$BUILD_DIR" -C target/linux/airoha/image         "TOPDIR=$BUILD_DIR" "IB=" "TARGET_BUILD=1"         -o kernel_prepare -o image_prepare -o compile -o compile-dtb "$target"
    require_file "$output"
}

publish_outputs() {
    local sys="$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME"
    local rec="$TARGET_IMAGE_DIR/$RECOVERY_NAME"
    [[ -s "$sys" ]] && atomic_copy_readonly "$sys" "$RUN_ARTIFACT_DIR/$SYSUPGRADE_NAME"
    [[ -s "$rec" ]] && atomic_copy_readonly "$rec" "$RUN_ARTIFACT_DIR/$RECOVERY_NAME"
    local manifest="$TARGET_IMAGE_DIR/$MANIFEST_NAME"
    [[ -s "$manifest" ]] && atomic_copy_readonly "$manifest" "$RUN_ARTIFACT_DIR/$MANIFEST_NAME"
    local files=()
    [[ -s "$sys" ]] && files+=("$SYSUPGRADE_NAME")
    [[ -s "$rec" ]] && files+=("$RECOVERY_NAME")
    [[ -s "$manifest" ]] && files+=("$MANIFEST_NAME")
    (( ${#files[@]} > 0 )) && write_sha256sums "$RUN_ARTIFACT_DIR" "${files[@]}"
}

require_command taskset
require_command make
case "$action" in
    fit)
        package_target "$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME" "$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME"
        package_target "$TARGET_IMAGE_DIR/$RECOVERY_NAME" "$TARGET_IMAGE_DIR/$RECOVERY_NAME"
        install_manifest
        publish_outputs
        ;;
    sysupgrade)
        package_target "$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME" "$TARGET_IMAGE_DIR/$SYSUPGRADE_NAME"
        publish_outputs
        ;;
    recovery)
        package_target "$TARGET_IMAGE_DIR/$RECOVERY_NAME" "$TARGET_IMAGE_DIR/$RECOVERY_NAME"
        publish_outputs
        ;;
    install)
        install_manifest
        publish_outputs
        ;;
    rootfs)
        check_free_space "$BUILD_DIR"
        run_make "$BUILD_DIR" target/install
        ;;
    apk)
        (( ${#apk_files[@]} > 0 )) || die "--apk is required for apk action" 42
        [[ -d "$apk_root" ]] || die "--apk-root must name an existing rootfs directory" 43
        local apk
        apk="$(host_tool apk)"
        for file in "${apk_files[@]}"; do
            require_file "$file"
            fakeroot "$apk" --root "$apk_root" --keys-dir "$BUILD_DIR"                 --no-logfile --preserve-env --no-network --allow-untrusted add "$file"
        done
        ;;
esac
