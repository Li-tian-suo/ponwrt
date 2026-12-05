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

fallback_git_dir="${GIT_FALLBACK_DIR:-$PROJECT_ROOT/git-review.git}"
fallback_index="${GIT_FALLBACK_INDEX:-$PROJECT_ROOT/git-review.index}"
if git -C "$SOURCE_DIR" cat-file -e 'HEAD^{commit}' >/dev/null 2>&1; then
    git_cmd=(git -C "$SOURCE_DIR")
    git_source="worktree"
elif [[ -d "$fallback_git_dir" && -f "$fallback_index" ]] &&
     env GIT_DIR="$fallback_git_dir" GIT_WORK_TREE="$SOURCE_DIR" GIT_INDEX_FILE="$fallback_index" \
         git cat-file -e 'HEAD^{commit}' >/dev/null 2>&1; then
    git_cmd=(env GIT_DIR="$fallback_git_dir" GIT_WORK_TREE="$SOURCE_DIR" GIT_INDEX_FILE="$fallback_index" git)
    git_source="review-object-store"
else
    die "Git metadata cannot resolve HEAD; source and artifacts were not modified" 111
fi
log "git source=$git_source"
"${git_cmd[@]}" status --short --branch | tee -a "$LOG_FILE"
if (( dry_run == 1 )); then
    exit 0
fi
[[ -n "$message" ]] || die "--message is required unless --dry-run is used" 112
"${git_cmd[@]}" add -- target/linux/airoha package/kernel/mt76 research tools
"${git_cmd[@]}" diff --cached --quiet && die "nothing staged for commit" 113
"${git_cmd[@]}" commit -m "$message"
if (( push == 1 )); then
    "${git_cmd[@]}" push origin "HEAD:$GIT_BRANCH"
fi
