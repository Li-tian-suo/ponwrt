#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init deploy

usage() {
    cat <<'EOF'
Usage: deploy.sh --image FILE --yes [--no-keep-config] [--dry-run]

Deploy a verified sysupgrade image over SSH. The image SHA256 is checked before
and after upload. --yes is required because this operation reboots the router.
EOF
}

image=''
keep_config=1
confirmed=0
dry_run=0
while (( $# )); do
    case "$1" in
        --image) image="$2"; shift 2 ;;
        --no-keep-config) keep_config=0; shift ;;
        --yes) confirmed=1; shift ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown argument: $1" 60 ;;
    esac
done
require_file "$image"
(( confirmed == 1 )) || die "deployment requires explicit --yes" 61
require_command ssh
require_command scp
require_command sha256sum

local_sha=$(sha256_file "$image")
remote_path="$REMOTE_TMP_DIR/$(basename "$image")"
printf 'image=%s
sha256=%s
remote=%s@%s:%s
' "$image" "$local_sha" "$DEVICE_USER" "$DEVICE_HOST" "$remote_path" | tee -a "$LOG_FILE"
if (( dry_run == 1 )); then
    log "dry-run: no upload or reboot performed"
    exit 0
fi

ssh "$DEVICE_USER@$DEVICE_HOST" "mkdir -p '$REMOTE_TMP_DIR'"
scp -O "$image" "$DEVICE_USER@$DEVICE_HOST:$remote_path"
remote_sha=$(ssh "$DEVICE_USER@$DEVICE_HOST" "sha256sum '$remote_path' | awk '{print \$1}'")
[[ "$remote_sha" == "$local_sha" ]] || die "remote image SHA256 mismatch" 62
if (( keep_config == 1 )); then
    ssh "$DEVICE_USER@$DEVICE_HOST" "sysupgrade '$remote_path'"
else
    ssh "$DEVICE_USER@$DEVICE_HOST" "sysupgrade -n '$remote_path'"
fi
log "sysupgrade accepted; router reboot expected"
