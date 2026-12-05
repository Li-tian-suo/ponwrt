#!/usr/bin/env bash
set -Eeuo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

HG5585F_CONFIG="${HG5585F_CONFIG:-/root/hg5585f/project.env}"
if [[ ! -r "$HG5585F_CONFIG" ]]; then
    printf 'ERROR: configuration not readable: %s\n' "$HG5585F_CONFIG" >&2
    exit 20
fi
# shellcheck source=/dev/null
source "$HG5585F_CONFIG"

export PROJECT_ROOT SOURCE_DIR BUILD_DIR CLANKER_DIR ARTIFACT_DIR ROLLBACK_DIR
export LOG_DIR TOOLS_DIR DEVICE_PROFILE DEVICE_HOST DEVICE_USER DEVICE_SERIAL_PORT
export TARGET_IMAGE_DIR KERNEL_BUILD_DIR ARTIFACT_RUN_ID ARTIFACT_RUN_DIR BUILD_JOBS CPU_SET
REMOTE_TMP_DIR="${REMOTE_TMP_DIR:-/tmp/hg5585f}"
SNAPSHOT_DIR="${SNAPSHOT_DIR:-$SOURCE_DIR/research/source-snapshots}"
export REMOTE_TMP_DIR SNAPSHOT_DIR

RUN_ID="${HG5585F_RUN_ID:-$(date -u +%Y%m%dT%H%M%SZ)}"
RUN_ARTIFACT_DIR="${ARTIFACT_RUN_DIR:-$ARTIFACT_DIR/$ARTIFACT_RUN_ID}"
LOG_FILE=""

log_init() {
    local name="$1"
    mkdir -p "$LOG_DIR"
    LOG_FILE="$LOG_DIR/${RUN_ID}-${name}.log"
    : > "$LOG_FILE"
    ln -sfn "$LOG_FILE" "$LOG_DIR/${name}.latest.log"
}

log() {
    printf '%s %s\n' "$(date -Is)" "$*" | tee -a "$LOG_FILE"
}

die() {
    local message="$1" code="${2:-1}"
    printf '%s ERROR: %s\n' "$(date -Is)" "$message" | tee -a "$LOG_FILE" >&2
    exit "$code"
}

on_error() {
    local rc=$? line=$1
    printf '%s ERROR: command failed at line %s with status %s\n' "$(date -Is)" "$line" "$rc" | tee -a "$LOG_FILE" >&2
    exit "$rc"
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1" 21
}

require_file() {
    [[ -s "$1" ]] || die "missing or empty file: $1" 22
}

sha256_file() {
    sha256sum "$1" | awk '{print $1}'
}

atomic_copy_readonly() {
    local source="$1" destination="$2" tmp
    tmp="${destination}.tmp.$$"
    mkdir -p "$(dirname "$destination")"
    cp -f "$source" "$tmp"
    cmp -s "$source" "$tmp" || die "copy verification failed: $source" 23
    rm -f "$destination"
    mv -f "$tmp" "$destination"
    chmod 0444 "$destination"
}

check_free_space() {
    local mount="$1" available_gib
    available_gib=$(df -Pk "$mount" | awk 'NR==2 {print int($4 / 1048576)}')
    (( available_gib >= MIN_FREE_GIB )) || die "$mount has ${available_gib} GiB free; minimum is ${MIN_FREE_GIB} GiB" 24
    log "free space check passed for $mount: ${available_gib} GiB"
}

make_env_args() {
    MAKE_ARGS=(
        "REVISION=${REVISION:-$DEFAULT_REVISION}"
        "SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$SOURCE_DATE_EPOCH}"
        "V=${V:-s}"
    )
}

run_make() {
    local workdir="$1"
    shift
    make_env_args
    log "make start workdir=$workdir jobs=$BUILD_JOBS cpus=$CPU_SET args=$*"
    (
        cd "$workdir"
        taskset -c "$CPU_SET" make -j"$BUILD_JOBS" "${MAKE_ARGS[@]}" "$@"
    ) 2>&1 | tee -a "$LOG_FILE"
    local rc=${PIPESTATUS[0]}
    log "make exit=$rc"
    return "$rc"
}

write_sha256sums() {
    local directory="$1"
    shift
    (
        cd "$directory"
        for file in "$@"; do
            [[ -f "$file" ]] || die "cannot hash missing file: $file" 25
            sha256sum "$file"
        done
    ) > "$directory/SHA256SUMS.tmp"
    mv -f "$directory/SHA256SUMS.tmp" "$directory/SHA256SUMS"
}
