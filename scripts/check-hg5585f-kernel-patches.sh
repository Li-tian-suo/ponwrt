#!/usr/bin/env bash
# Replay the OpenWrt Kernel/Patch/Default preparation without tools/toolchain.
set -euo pipefail
export LC_ALL=C
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
generic="$root/target/linux/generic"
platform="$root/target/linux/airoha"
version_file="$generic/kernel-6.18"
patchver="$(sed -n 's/^KERNEL_PATCHVER:=[[:space:]]*//p' "$platform/Makefile")"
[[ "$patchver" == 6.18 ]] || { echo "Update preflight for kernel $patchver" >&2; exit 1; }
minor="$(sed -n 's/^LINUX_VERSION-6\.18[[:space:]]*=[[:space:]]*//p' "$version_file")"
[[ "$minor" =~ ^\.[0-9]+$ ]] || { echo "Unexpected kernel version suffix: $minor" >&2; exit 1; }
version="6.18$minor"
hash="$(awk -v key="LINUX_KERNEL_HASH-$version" '$1 == key && $2 == "=" {print $3}' "$version_file")"
[[ "$hash" =~ ^[0-9a-f]{64}$ ]] || { echo "Missing kernel SHA256" >&2; exit 1; }
archive="linux-$version.tar.xz"
out="${1:-$root/validation/kernel-preflight}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git rev-parse HEAD > "$out/source.commit"
printf '%s\n' "$version" > "$out/kernel.version"
printf '%s  %s\n' "$hash" "$archive" > "$out/kernel.sha256"
printf '%s\n' "Fetching $archive (hash from $version_file)"
if [ -f "$root/dl/$archive" ]; then
  cp "$root/dl/$archive" "$work/$archive"
else
  curl --fail --location --retry 2 --connect-timeout 15 --max-time 600 \
    "https://cdn.kernel.org/pub/linux/kernel/v6.x/$archive" -o "$work/$archive"
fi
(cd "$work" && sha256sum -c "$out/kernel.sha256")
tar -xJf "$work/$archive" -C "$work"
tree="$work/linux-$version"
test -f "$tree/Makefile"
# Same overlay order and copy flags as include/quilt.mk and rules.mk.
for dir in "$generic/files" "$generic/files-$patchver" "$platform/files" "$platform/files-$patchver"; do
  if [ -d "$dir" ]; then cp -fpR "$dir/." "$tree/"; fi
done
find "$tree" \( -name "*.rej" -o -name "*.orig" \) -type f -delete
if [ -d "$generic/patches-$patchver" ] || [ -d "$generic/patches" ]; then
  echo "Unexpected generic patches directory; use pending instead" >&2; exit 1
fi
choose_dir() {
  if [ -d "$1-$patchver" ]; then printf '%s\n' "$1-$patchver"; else printf '%s\n' "$1"; fi
}
export PATCH=patch
patch --version | head -n 1 > "$out/patch-version.txt"
apply_dir() {
  local dir="$1" name
  [ -d "$dir" ] || return 0
  if [ -s "$dir/series" ]; then
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      # Match OpenWrt filter_series/xargs: a normal entry names a patch.
      [[ "$name" != *[[:space:]]* ]] || { echo "Unsupported series entry: $name" >&2; return 1; }
      "$root/scripts/patch-kernel.sh" "$tree" "$dir" "$name" || return
    done < <(sed -e 's/#.*//' "$dir/series" | grep -E "[a-zA-Z0-9]")
  else
    [ -n "$(ls -A "$dir")" ] || return 0
    "$root/scripts/patch-kernel.sh" "$tree" "$dir"
  fi
}
# Preserve reject files even when the original patch helper stops at a failure.
collect_rejects() {
  find "$tree" -type f -name "*.rej" -print0 | while IFS= read -r -d "" reject; do
    rel="${reject#"$tree/"}"
    mkdir -p "$out/rejects/$(dirname "$rel")"
    cp "$reject" "$out/rejects/$rel"
    printf '%s\n' "$rel" >> "$out/rejects.txt"
  done
}
for base in "$generic/backport" "$generic/pending" "$generic/hack" "$platform/patches"; do
  dir="$(choose_dir "$base")"
  printf '\n=== Patch group: %s ===\n' "${dir#"$root/"}"
  if ! apply_dir "$dir"; then
    printf '%s\n' "${dir#"$root/"}" > "$out/failed-group.txt"
    collect_rejects
    echo "Kernel patch replay failed; inspect the last Applying/Patch failed lines and rejects." >&2
    exit 1
  fi
done
printf '%s\n' "kernel-patches-passed" > "$out/result"
echo "Kernel patch replay passed; no kernel or firmware compiled."
