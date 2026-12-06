#!/usr/bin/env bash
# Build a pinned experimental firmware pair; no changes to vendor files.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
rev=8872070fc3859fe45b41af8acc72be2553ecce71
dl="${DL_DIR:-$root/dl}"
mkdir -p "$dl"
dl="$(cd "$dl" && pwd)"
dest="$dl/sirherobrine23-clankernpu-$rev-an7581-mt7916"
cross="${CROSS:-riscv64-unknown-elf-}"
command -v "${cross}gcc" >/dev/null || { echo "Install gcc-riscv64-unknown-elf and binutils-riscv64-unknown-elf" >&2; exit 1; }
tmp="$(mktemp -d "$dl/.sirherobrine23-build.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp/src"
git -C "$tmp/src" fetch --depth=1 https://github.com/Sirherobrine23/ClankerNPU.git "$rev"
git -C "$tmp/src" checkout -q --detach FETCH_HEAD
test "$(git -C "$tmp/src" rev-parse HEAD)" = "$rev"
make -C "$tmp/src" SOC=AN7581 WIFI=MT7916 CLANKER=0 NPUDBG=0 MAILTRACE=0 PROF=0 CROSS="$cross" GITREV="${rev:0:7}" OUTPUT="$tmp/output" all
cd "$tmp/output"
test -s an7581_mt7916_npu_rv32.bin
test -s an7581_mt7916_npu_data.bin
mv an7581_mt7916_npu_rv32.bin en7581_mt7916_npu_rv32.bin
mv an7581_mt7916_npu_data.bin en7581_mt7916_npu_data.bin
printf '%s\n' "$rev" > source.commit
sha256sum en7581_mt7916_npu_rv32.bin en7581_mt7916_npu_data.bin > SHA256SUMS
if [ -e "$dest" ]; then
  (cd "$dest" && sha256sum -c SHA256SUMS && grep -qx "$rev" source.commit)
  cmp SHA256SUMS "$dest/SHA256SUMS"
else
  mv -T "$tmp/output" "$dest"
fi
echo "Firmware pair prepared: $dest"
