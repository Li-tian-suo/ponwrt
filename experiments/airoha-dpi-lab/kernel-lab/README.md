# Cold-boot software-only DPI isolation (review candidate)

This patch is **not** in the firmware's target patch directories and is not automatically built into Full. It is only for a separate, explicitly selected lab image after a full cold boot without prior offloaded flows. Do not install the external test module into a running firmware or attempt a live transition.

## Source evidence

- Linux 6.18.60 `nf_flow_table_init()` allocates the rhashtable, starts GC then adds the flowtable to the global list under `flowtable_lock`. Conversely `nf_flow_table_free()` removes the list node **before** cancelling GC and draining hardware work; an empty list is not sufficient proof of teardown. The common initialization is used by nft flowtable type init, xt_FLOWOFFLOAD (module initialization creates two tables), and TC act_ct (not enabled in this Full config). The immutable test flag rejects all common initializations *before* allocation or registration.
- AN7581's `airoha_dev_tc_setup` accepts both TC_SETUP_BLOCK and TC_SETUP_FT. Direct flower callbacks and WED callbacks call `airoha_ppe_setup_tc_block_cb` and `airoha_ppe_flow_offload_replace`; therefore blocking only Netfilter flowtables is incomplete even for this driver.
- The existing Full also implements an independent Wi-Fi intra-forwarding accelerator: `airoha_intra_observe` learns an eligible flow, and `airoha_intra_check` installs an INTRA slot using `airoha_ppe_foe_write_entry`, without a Netfilter flowtable. `airoha_ppe_foe_insert_entry` is the separate receive-side bind path. All four PPE entry points are guarded before their relevant side effects.
- Both flags are default false, read-only 0444 after boot/module loading. Source patch intended parameter names: `nf_flow_table.dpi_sw_test=1` (module load or boot if built-in) and `airoha_eth.dpi_sw_test=1` (actual built-in KBUILD_MODNAME). Entirely independent from a shared conntrack mark. Module unload/reload or warm transition is NOT an acceptable substitute for controlled cold boot. A default Full has modular nf_flow_table and built-in airoha_eth.

## Local build evidence

Two source files from real Full kernel tree, unchanged outside the isolated replay:
- nf_flow_table_core.c original SHA256 bd067cb4e398279258e0d5a71cb8186080e357b46fbaf79ae93652664dc57191
- airoha_ppe.c original SHA256 33e9fffb142b0491897337aa51287bf2922b132915fc41d691a31608091100ad
- patch SHA256 7d19052d48e4f512fd711c1c92da6b3dc9d617d9cce11d9ad7bf12fe1e4539b4, strict replay 2 files no fuzz or offset.
- All five nf_flow_table objects linked in a separate ARM64 module against real kernel 6.18.60/GCC14.4; SHA256 52adfc69b3c32755df2431d1f12740768946c12ac4224e9ca334eb04e5c713d2, vermagic 6.18.60 SMP mod_unload aarch64. modinfo exposes dpi_sw_test bool.
- Actual PPE source object compiled against same kernel and copied real relative WED headers; SHA256 97810a31ab549b53818c6b8c28d54035edf7415014ce9a4be4be3b570d19448b. This is an object, not final built-in kernel link. The source-order verifier passed the defaults, parameter mode, and five entry checks.

## Not proven

A complete dedicated kernel/firmware has not been linked or booted. Do not infer all hardware forwarding is eliminated: NPU firmware/bridge/switch paths and reset state still need verification, hardware table inspection, negative offload-add tests and actual routed traffic capture. Pure L2 bridging is outside the current INET DPI classifier even with these gates, and VLAN/unsupported CT zones remain out of scope. Default Ethernet/WED/QDMA behavior is not intentionally changed, but actual function/performance with isolation enabled has not been tested. The next test profile must start both flags enabled before any flow installation, confirm the exact running build and immutable parameters, ensure fw4 does not request flowtables, and verify hardware state read-only; failures must not enable DPI enforcement. No user firmware changed.
