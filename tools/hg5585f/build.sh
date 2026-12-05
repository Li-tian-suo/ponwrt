#!/usr/bin/env bash
set -Eeuo pipefail
TOOLS_DIR_LOCAL="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$TOOLS_DIR_LOCAL/lib/common.sh"
trap 'on_error $LINENO' ERR
log_init build

usage() {
    cat <<'EOF'
Usage: build.sh <stage> [options]

Stages:
  full                 Resume the normal full build using existing caches
  resume               Alias for full
  kernel               Build the target Linux kernel incrementally
  mt76                 Build package/kernel/mt76
  package              Build a specific package directory (--package PATH)
  module               Build a kernel module package (--package PATH)
  image                Package missing FIT outputs
  sysupgrade           Package only the sysupgrade FIT if missing
  recovery             Package only the recovery FIT if missing

Options:
  --jobs N             Override BUILD_JOBS
  --package PATH       Package path relative to BUILD_DIR
  --force              Allow missing-stage packaging to replace outputs
  --verbose            Set make V=s
  --no-space-check     Skip the configured free-space guard
EOF
}

stage=''
package_path=''
force=0
space_check=1
while (( $# )); do
    case "$1" in
        full|resume|kernel|mt76|package|module|image|sysupgrade|recovery)
            [[ -z "$stage" ]] || die "only one stage may be selected" 30
            stage="$1"
            shift
            ;;
        --jobs) BUILD_JOBS="$2"; shift 2 ;;
        --package) package_path="$2"; shift 2 ;;
        --force) force=1; shift ;;
        --verbose) V=s; shift ;;
        --no-space-check) space_check=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown argument: $1" 30 ;;
    esac
done
[[ -n "$stage" ]] || { usage >&2; exit 30; }
[[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]] || die "invalid BUILD_JOBS: $BUILD_JOBS" 31
(( space_check == 0 )) || check_free_space "$BUILD_DIR"
require_command make
require_command taskset

case "$stage" in
    full|resume)
        run_make "$BUILD_DIR"
        ;;
    kernel)
        run_make "$BUILD_DIR" target/linux/compile
        ;;
    mt76)
        run_make "$BUILD_DIR" package/kernel/mt76/compile
        ;;
    package|module)
        [[ -n "$package_path" ]] || die "--package is required for $stage" 32
        run_make "$BUILD_DIR" "$package_path/compile"
        ;;
    image)
        exec "$TOOLS_DIR_LOCAL/package.sh" fit ${force:+--force}
        ;;
    sysupgrade|recovery)
        exec "$TOOLS_DIR_LOCAL/package.sh" "$stage" ${force:+--force}
        ;;
esac
