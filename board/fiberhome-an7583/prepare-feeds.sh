#!/usr/bin/env bash
# Only invoke for the shared HG5380A/HG5580A UBI profile.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
for patch in airoha-paged-bosa-an7583.patch airoha-paged-bosa-bdbob-calibration.patch; do
    file="$root/board/fiberhome-an7583/$patch"
    if git -C feeds/pon_drivers apply --reverse --check "$file" 2>/dev/null; then
        echo "Already applied: $patch"
    else
        git -C feeds/pon_drivers apply --check "$file"
        git -C feeds/pon_drivers apply "$file"
    fi
done
./scripts/feeds update -i pon_drivers
