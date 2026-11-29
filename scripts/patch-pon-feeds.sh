#!/bin/sh
# Apply the PonWrt LOID fixes on top of the upstream PON userspace feed.
#
# The PON daemons come from feeds.conf.default (pon_userspace), so a fix cannot
# live in the feed itself. Both the release workflow and local builds run this
# script after `scripts/feeds install -a`.
set -e
dir="${1:-feeds/pon_userspace}"
here="$(dirname "$0")/.."
for patch in "$here"/patches/pon/*.patch; do
	[ -e "$patch" ] || continue
	if patch -p1 -d "$dir" --dry-run --silent < "$patch"; then
		patch -p1 -d "$dir" < "$patch"
		echo "applied $(basename "$patch")"
	elif patch -p1 -R -d "$dir" --dry-run --silent < "$patch" 2>/dev/null; then
		echo "already applied $(basename "$patch")"
	else
		echo "cannot apply $(basename "$patch")" >&2
		exit 1
	fi
done
