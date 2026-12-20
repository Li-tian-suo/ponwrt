#!/usr/bin/env bash
# Build a pinned experimental firmware pair; no changes to vendor files.
set -euo pipefail
check_only=0
case "${1:-}" in
  "") ;;
  --check-only) check_only=1; shift ;;
  *) echo "Usage: $0 [--check-only]" >&2; exit 2 ;;
esac
[ "$#" -eq 0 ] || { echo "Usage: $0 [--check-only]" >&2; exit 2; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rev=8872070fc3859fe45b41af8acc72be2553ecce71
dl="${DL_DIR:-$root/dl}"
mkdir -p "$dl"
dl="$(cd "$dl" && pwd)"
dest="$dl/sirherobrine23-clankernpu-$rev-an7581-mt7916-r13-ct2-compact1"
patchdir="$root/package/firmware/airoha-en7581-mt7916-npu-firmware/patches-sirherobrine23"
patches=(
  001-an7581-kite-tdma-length-bounds.patch
  002-an7581-kite-pipeline-ownership.patch
  003-an7581-kite-tdma-serialize.patch
  004-an7581-kite-rx-ba-bounds.patch
  005-an7581-kite-host-queue-ownership.patch
  006-an7581-kite-bufid-ownership.patch
  007-an7581-kite-rxd-init-transaction.patch
  008-an7581-sram-allocation-bounds.patch
  009-an7581-kite-rx-chain-integrity.patch
  010-an7581-kite-reorder-pool-ownership.patch
  011-an7581-kite-ba-node-lifetime.patch
  012-an7581-kite-ba-transaction.patch
  013-an7581-kite-host-dma-timeout.patch
  014-an7581-kite-tdma-queue-guards.patch
  015-an7581-kite-host-dma-clear-diagnostics.patch
  016-an7581-kite-rx-ownership-order.patch
  017-kite-r13-rx-progress.patch
  018-kite-an7581-port1-window.patch
  019-kite-ba-order-and-timeout.patch
  020-kite-ba-preserve-partial.patch
  021-kite-single-return-owner.patch
  022-kite-host-ring-backpressure.patch
  023-kite-drain-ready-5g-bursts.patch
  024-kite-batch-host-producer-index.patch
  025-kite-overlap-host-descriptor-publication.patch
  026-kite-prepare-next-frame-during-host-dma.patch
  027-kite-retire-previous-frame-under-next-dma.patch
  028-kite-bulk-host-handoff.patch
  029-kite-compact-pinode.patch
)
# The package and this script must consume identical ordered patches.
pkg="$root/package/firmware/airoha-en7581-mt7916-npu-firmware/Makefile"
declared="$(sed -n 's/^NPU_ALT_PATCHES:=//p' "$pkg")"
[ "$declared" = "${patches[*]}" ] || { echo "NPU patch manifest mismatch" >&2; exit 1; }
grep -qx "NPU_ALT_REV:=$rev" "$pkg"
for patch in "${patches[@]}"; do
  test -s "$patchdir/$patch"
done
cross="${CROSS:-riscv64-unknown-elf-}"
if [ "$check_only" -eq 0 ]; then
  for tool in gcc nm; do
    command -v "${cross}$tool" >/dev/null || { echo "Install gcc-riscv64-unknown-elf and binutils-riscv64-unknown-elf" >&2; exit 1; }
  done
fi
tmp="$(mktemp -d "$dl/.sirherobrine23-build.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp/src"
git -C "$tmp/src" fetch --depth=1 https://github.com/Sirherobrine23/ClankerNPU.git "$rev"
git -C "$tmp/src" checkout -q --detach FETCH_HEAD
test "$(git -C "$tmp/src" rev-parse HEAD)" = "$rev"
for patch in "${patches[@]}"; do
  printf 'Checking patch: %s\n' "$patch"
  git -C "$tmp/src" apply --check "$patchdir/$patch"
  git -C "$tmp/src" apply "$patchdir/$patch"
done
if [ "$check_only" -eq 1 ]; then
  echo "Pinned source and ${#patches[@]} ordered patches checked; no firmware built."
  exit 0
fi
make -C "$tmp/src" SOC=AN7581 WIFI=MT7916 CLANKER=0 NPUDBG=0 MAILTRACE=0 PROF=0 CROSS="$cross" GITREV="${rev:0:7}" OUTPUT="$tmp/output" all
# The upstream linker declares 8 stacks outside the file-backed sections.
# Check the actual linked stack extent before accepting either binary.
elf="$tmp/src/build/AN7581_MT7916/firmware.elf"
symbols="$tmp/symbols.txt"
"${cross}nm" -n "$elf" > "$symbols"
stack_top="$(awk '$3 == "__stack7" { print $1 }' "$symbols")"
stack_base="$(awk '$3 == "__stack_base" { print $1 }' "$symbols")"
[[ "$stack_top" =~ ^[0-9a-fA-F]+$ && "$stack_base" =~ ^[0-9a-fA-F]+$ ]] || { echo "Missing stack symbols" >&2; exit 1; }
(( 16#$stack_base >= 0x84000000 && 16#$stack_top <= 0x84200000 &&
   16#$stack_top - 16#$stack_base == 8 * 0x4000 )) || { echo "NPU linked stack extent exceeds DRAM layout" >&2; exit 1; }
cd "$tmp/output"
test -s an7581_mt7916_npu_rv32.bin
test -s an7581_mt7916_npu_data.bin
mv an7581_mt7916_npu_rv32.bin en7581_mt7916_npu_rv32.bin
mv an7581_mt7916_npu_data.bin en7581_mt7916_npu_data.bin
printf '%s\n' "$rev" > source.commit
(cd "$patchdir" && sha256sum "${patches[@]}") > source.patches.sha256
sha256sum en7581_mt7916_npu_rv32.bin en7581_mt7916_npu_data.bin > SHA256SUMS
if [ -e "$dest" ]; then
  (cd "$dest" && sha256sum -c SHA256SUMS && grep -qx "$rev" source.commit)
  cmp source.patches.sha256 "$dest/source.patches.sha256"
  cmp SHA256SUMS "$dest/SHA256SUMS"
else
  mv -T "$tmp/output" "$dest"
fi
echo "Firmware pair prepared: $dest"
