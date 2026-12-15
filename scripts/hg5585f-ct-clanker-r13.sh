#!/usr/bin/env bash
# CT-only build and acceptance, independent of the legacy dual-provider CI.
set -euo pipefail
cd "$(dirname "$0")/.."
profile=configs/hg5585f-ct-clanker-r13.config
check_config() {
    local f=$1 line
    while IFS= read -r line; do
        [[ $line == CONFIG_*=y ]] || continue
        grep -Fxq "$line" "$f" || { echo "Missing: $line" >&2; return 1; }
    done < "$profile"
    if grep -Eq '^CONFIG_AIROHA_MT7916_(NPU_VENDOR_98K|TDMA_LENGTH_GUARD|PIPELINE_ORDER|TDMA_ENQUEUE_LOCK)=y' "$f"; then
        echo 'Vendor 98K setting in Clanker build' >&2
        return 1
    fi
    [[ $(grep -Ec '^CONFIG_TARGET_(DEVICE_)?airoha_.*_DEVICE_.*=y$' "$f") == 1 ]]
}
check_dtb() {
    local dtb=$1 n=/soc/npu@1e900000
    [[ $(fdtget -t s "$dtb" / compatible) == fiberhome,hg5585f-ct\ * ]]
    [[ $(fdtget -t x "$dtb" /reserved-memory/npu-pkt@93800000 reg) == '0 93800000 0 1800000' ]]
    [[ $(fdtget -t x "$dtb" /reserved-memory/npu-ba@95000000 reg) == '0 95000000 0 200000' ]]
    fdtget "$dtb" "$n" airoha,npu-mt7916-kite >/dev/null
    if fdtget "$dtb" "$n" airoha,npu-mt7916-rx >/dev/null 2>&1; then
        echo 'Unexpected vendor RX mode' >&2
        return 1
    fi
}
check_fit() {
    local fit=$1 dtb=$2 cfg ref name index=0 found=0
    check_dtb "$dtb"
    cfg=$(fdtget -t s "$fit" /configurations default)
    ref=$(fdtget -t s "$fit" "/configurations/$cfg" fdt)
    while IFS= read -r name; do
        if [[ $name == "$ref" ]]; then
            found=1
            break
        fi
        index=$((index + 1))
    done < <(fdtget -l "$fit" /images)
    [[ $found == 1 ]]
    tmp=$(mktemp -d)
    trap 'rm -f "$tmp/embedded.dtb"; rmdir "$tmp"' EXIT
    dumpimage -T flat_dt -p "$index" -o "$tmp/embedded.dtb" "$fit"
    cmp "$tmp/embedded.dtb" "$dtb"
}
case ${1:-} in
    check-config) check_config "${2:-.config}"; exit 0 ;;
    check-dtb) check_dtb "$2"; exit 0 ;;
    check-fit) check_fit "$2" "$3"; exit 0 ;;
    build)
        [[ ! -e .config ]] || { echo 'Use a fresh checkout; refusing to overwrite .config' >&2; exit 1; }
        for tool in fdtget dumpimage riscv64-unknown-elf-gcc; do command -v "$tool"; done
        ./scripts/feeds update -a
        ./scripts/feeds install -a
        bash scripts/patch-pon-feeds.sh
        bash scripts/build-sirherobrine23-npu.sh
        cp "$profile" .config
        make defconfig
        check_config .config
        make -j"${JOBS:-4}" download
        make -j"${JOBS:-4}" V=s
        ;;
    verify) ;;
    *) echo "Usage: $0 build | verify | check-config [FILE] | check-dtb DTB | check-fit ITB DTB" >&2; exit 2 ;;
esac
check_config .config
mapfile -t markers < <(find build_dir -type f -path '*/root-airoha/lib/firmware/airoha/en7581_MT7916_npu_provider')
mapfile -t dtbs < <(find build_dir -type f -name image-an7581-fiberhome-hg5585f-ct-kite.dtb)
[[ ${#markers[@]} == 1 && ${#dtbs[@]} == 1 ]]
[[ $(cat "${markers[0]}") == sirherobrine23 ]]
src="${DL_DIR:-dl}/sirherobrine23-clankernpu-8872070fc3859fe45b41af8acc72be2553ecce71-an7581-mt7916-r13"
for part in rv32 data; do
    cmp "${markers[0]%/*}/en7581_MT7916_npu_$part.bin" "$src/en7581_mt7916_npu_$part.bin"
done
shopt -s nullglob
images=(bin/targets/airoha/an7581/*-fiberhome_hg5585f-ct-squashfs-sysupgrade.itb)
[[ ${#images[@]} == 1 ]]
check_fit "${images[0]}" "${dtbs[0]}"
sha256sum "${images[0]}"
