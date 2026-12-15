# HG5585F-CT: ClankerNPU r13 + PonWRT mainline

Parents: archive aec75a489e817852a49448e1cd21f5f3ce962fd1 and master
956b1f0dfd3e806128dca38d56df0182a456e599. Their merge base is Enceka's
wifi/offload-fixes HEAD 4ca939adf2175e9995372644bf4c3e1523b8f462.
The upstream default was already in r13. Not the buyer zhaodie/full build,
and not the experimental 98K AMP/RX16/DPI branch.

- Integrated mainline mac80211 610/611, fullconenat 011/012, AN7581 UBI
  volume checks, shared Wi-Fi DTSI, PCS/phylink, bridge flow and PPE 998-14
  through 998-18 fixes. Tools and candidate patches are not in the build.
- Kept r13 mt76 (including Kite 136/142–145), 995 provider, static QDMA,
  firmware, and image rules. Excluded master's alternative mt76 recovery
  stack, its paired WED SER 998-19 and 98K mailbox 997. No r14+ RX changes.
- Kept archive workflows, board profiles and AN7583 layout rather than
  mixing unrelated UBI and device migrations. Retained archive PON feeds
  and LOID patch as a unit; the alternative ONU feed uses different packages.
  These exclusions are intentional merge resolutions, not pending Git merges.

## Build on Linux

In a fresh checkout, install usual OpenWrt prerequisites plus gcc-riscv64-unknown-elf,
binutils-riscv64-unknown-elf, device-tree-compiler and u-boot-tools. Run:

    bash scripts/hg5585f-ct-clanker-r13.sh build

This is the CT-only Clanker entry point. Do not use the old generic release
or the dual-provider workflow's vendor default. To recheck completed output:

    bash scripts/hg5585f-ct-clanker-r13.sh verify

The script checks the expanded config, installed marker and both firmware
files, the Kite DTB and the default FIT configuration's actual DTB.
No deployment. To return to r13 use the original archive in a fresh checkout.

## Local checks (2026-12-15)

- GNU patch -p1 -f -E on Linux 6.18.60 (795), backports 7.2 (259) and
  mt76 21c0868e (22): no rejects. 9 kernel and 2 mt76 hunks needed fuzz;
  not a zero-fuzz or strict git-apply pass.
- ClankerNPU 8872070fc3859fe45b41af8acc72be2553ecce71, package release 20:
  16 ordered patches; RV32 cross-build and stack bounds passed. SHA-256:
  RV32 7f133a428d02d090decc528f8f306e73ac0df49b020b781b0048051249d8acf8
  DATA 319e595a3befc87b9719c193d4a87b913799d2cf63e4e0ad471148bd34c8ef87
- Compiled CT Kite and vendor DTBs (existing DTC warnings, including PCIe
  reg format). CT Kite byte-identical to archive build, SHA-256
  6bc4e08f2a32d8d0b9bf2700029604993f463b8e3fdc3721a463ad23c26e4f5f.
  Config fixture, DTB checks and nonbootable external-data FIT fixture:
  accepted Kite, rejected vendor, mixed config and incorrect FIT selection.
- No full OpenWrt defconfig, kernel build, final firmware FIT or hardware
  validation. No claims about runtime Wi-Fi RX, NPU stability or bootability.
