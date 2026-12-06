# HG5585F NPU provider selection

Default: vendor 98K with the existing three Enceka patches. Experimental:
Sirherobrine23/ClankerNPU at 8872070fc3859fe45b41af8acc72be2553ecce71, AN7581 + MT7916,
CLANKER=0 (upstream stock-host compatibility mode). No LibrANPU.

In menuconfig, select Firmware -> Airoha EN7581 MT7916 NPU firmware
-> EN7581 MT7916 NPU firmware provider. For the alternative, first install
the bare-metal RV32 GCC/binutils and run:

    bash scripts/build-sirherobrine23-npu.sh

Then select CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23=y and run make defconfig.
For rollback select CONFIG_AIROHA_MT7916_NPU_VENDOR_98K=y.
Rebuild firmware and reboot after approved deployment. This is a build-time
choice, not a live switch. Do not mix the two firmware files. Existing
vendor-only binary patches are disabled automatically for the alternative.

The current device tree uses the same case-sensitive firmware filenames
for either pair. Matching filenames and mailbox slot ranges alone do not
establish ABI compatibility: check boot, ring format, reserved memory,
DMA lifetime, BA and flow-statistics behavior before hardware validation.
The upstream repository has no verified repository-wide redistribution
license; this integration fetches the pinned source rather than vendoring it.
Do not publish alternative binaries as a public release without checking rights.

The validation workflow supports a manual provider input; push builds default
to vendor 98K. No flash, register experiments or traffic tests are automated.
