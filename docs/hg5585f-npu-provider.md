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


## Host-side compatibility audit (pinned upstream)

Sirherobrine23/ClankerNPU builds AN7581 + MT7916 as the Kite datapath.
Its firmware exposes SET_WAIT slots 0..23 and 29..30; slot 4 programs
BA window state, slot 5 selects the driver model, slot 10 programs BAR
information, and slot 1 initializes the per-band RX ring. The host-side
mt76 patch already contains the generic Kite mailbox, BA/BAR and NPU RX
handling, while the separate 98K branches are gated by the DT property
`airoha,npu-mt7916-rx`. The experimental image must be built with
`CLANKER=0`; `CLANKER=1` changes behavior for Clanker-specific host drivers
and is not selected here.

The source Makefile names the AN7581 outputs `an7581_mt7916_npu_rv32.bin`
and `an7581_mt7916_npu_data.bin`. The OpenWrt preparation script renames
them to the device firmware names only after both outputs exist, then
records the pinned source commit and SHA256 sums. This name mapping is
intentional; it does not alter either binary.

Still unverified: runtime mailbox success, NPU boot signature, descriptor
ownership/length semantics, DMA reachability, BA reorder, BAR handling,
PPE return behavior and PPE flow learning on HG5585F CT. Do not enable
this image for a flash test until the selected-provider image builds and
these checks have a reviewable log. No register writes, EEPROM writes,
flash operations or traffic tests are part of CI.
