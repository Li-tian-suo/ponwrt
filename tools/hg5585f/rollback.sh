#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init rollback

usage() {
    cat <<'EOF'
Usage:
  rollback.sh --list
  rollback.sh --image FILE --yes [--dry-run]

--list shows preserved rollback images. --image delegates to deploy.sh and
therefore requires --yes explicitly.
EOF
}

action=''
image=''
extra=()
while (( $# )); do
    case "$1" in
        --list) action=list; shift ;;
        --image) action=deploy; image="$2"; shift 2 ;;
        --yes|--dry-run) extra+=("$1"); shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown argument: $1" 70 ;;
    esac
done
case "$action" in
    list)
        [[ -d "$ROLLBACK_DIR" ]] || die "rollback directory missing: $ROLLBACK_DIR" 71
        find "$ROLLBACK_DIR" -maxdepth 2 -type f -printf '%TY-%Tm-%Td %TH:%TM %10s %p\n' | sort
        ;;
    deploy)
        exec "$TOOLS_DIR_LOCAL/deploy.sh" --image "$image" "${extra[@]}"
        ;;
    *) usage >&2; exit 70 ;;
esac
