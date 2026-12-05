#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "$0")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init publish

message=''
push=0
dry_run=0
while (( $# )); do
    case "$1" in
        --message) message="$2"; shift 2 ;;
        --push) push=1; shift ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help)
            printf 'Usage: %s [--dry-run] [--message TEXT --push]\n' "$0"
            exit 0
            ;;
        *) die "unknown argument: $1" 110 ;;
    esac
done
require_command git
if ! git -C "$SOURCE_DIR" cat-file -e 'HEAD^{commit}' >/dev/null 2>&1; then
    die "Git metadata cannot resolve HEAD; source and artifacts were not modified" 111
fi
git -C "$SOURCE_DIR" status --short --branch | tee -a "$LOG_FILE"
if (( dry_run == 1 )); then
    exit 0
fi
[[ -n "$message" ]] || die "--message is required unless --dry-run is used" 112
git -C "$SOURCE_DIR" add -- target/linux/airoha package/kernel/mt76 research tools
git -C "$SOURCE_DIR" diff --cached --quiet && die "nothing staged for commit" 113
git -C "$SOURCE_DIR" commit -m "$message"
if (( push == 1 )); then
    git -C "$SOURCE_DIR" push origin "HEAD:$GIT_BRANCH"
fi
