# HG5585F NPU provider selection

See [engineering changelog and rollback checkpoints](CHANGELOG-hg5585f-npu.md)
and [repository development rules](../AGENTS.md) for the required change
record, verification and manual CI workflow.

Default provider: vendor 98K with the existing three Enceka firmware patches.
Experimental provider: Sirherobrine23/ClankerNPU at
`8872070fc3859fe45b41af8acc72be2553ecce71`, built for AN7581 + MT7916 with
`CLANKER=0` (upstream stock-host compatibility mode). No LibrANPU.

In menuconfig, select Firmware -> Airoha EN7581 MT7916 NPU firmware ->
EN7581 MT7916 NPU firmware provider. For the alternative, install the
bare-metal RV32 GCC/binutils and run:

```sh
bash scripts/build-sirherobrine23-npu.sh
```

Then select `CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23=y` and run
`make defconfig`. For rollback select
`CONFIG_AIROHA_MT7916_NPU_VENDOR_98K=y`. Rebuild the image after changing
providers; this is a build-time choice, not a live switch. Do not mix the two
firmware pairs. The vendor-only binary patches are disabled automatically
for the alternative.

## Provider identity and host-mode selection

Both firmware providers intentionally use the same case-sensitive firmware
filenames. The HG5585F image rules select a separate Kite DTB when the
experimental provider is selected. The firmware package therefore also
installs `/lib/firmware/airoha/en7581_MT7916_npu_provider`:

- `vendor-98k` for the default vendor firmware.
- `sirherobrine23` for the pinned ClankerNPU Kite firmware.

The Airoha NPU platform driver reads this marker after loading the firmware
images and before releasing the NPU cores from reset. It publishes separate
`mt7916_rx_only` and `mt7916_kite` identities to the MT76 host driver.
A missing marker preserves the legacy 98K behavior only on the vendor DT.
Kite requires a matching marker and the `airoha,npu-mt7916-kite` DT flag;
unknown or mismatched markers fail probe before the boot trigger.

The vendor DT retains its original `airoha,npu-mt7916-rx` property and
16 MiB packet buffer. Kite uses the generic host ring path and a separate
24 MiB packet reservation: upstream `npu_internal.h` specifies 5600 Kite
buffer IDs and `npu_wifi.h` addresses them with a 12-bit shift. The required
span is 0x15e0000 bytes (21.875 MiB); the old 16 MiB region would overlap BA
memory for IDs >= 4096. The new reservation is [0x93800000, 0x95000000),
with BA unchanged at [0x95000000, 0x95200000). The original vendor DTs are
unchanged. CT, CU and both USB-SFP variants select the matching DTB by config.
This is a source-level layout check, not proof of hardware behavior.

## Provider-specific RX ring and dual-PCIe routing

The Kite firmware hard-codes `KITE_RX_RING_LAST=1535` and initializes the
PCIe consumer index to 1535. Its hardware RX ring therefore remains 1536
entries. The vendor 98K firmware has a separate 768-entry maximum. The MT76
DMA path now selects 768 only for 98K and retains 1536 for Kite and other
generic NPU providers. This hardware RX ring is distinct from the 512-entry
host-adaptor descriptor ring allocated by `mt7915_npu_init()`.

The Kite firmware implements PCIe port types 2/3 for a dual-PCIe radio.
On MT7916D, the host now selects port 2/3 and programs band 1 using the HIF2
PCIe resource for Kite as well as 98K. Probe uses the local NPU pointer
before publishing the MT76 private state. The Kite scheduler recognizes
models 1 and 2 as DBDC; the MT7916D alternative therefore sends model 2,
not the generic Linux MT7916 enum value 3. This is necessary for the firmware's
separate-band PCIe window mapping; it does not yet constitute a hardware
validation of either route.

## Confirmed Kite mailbox ABI constraints

At pinned upstream commit
`8872070fc3859fe45b41af8acc72be2553ecce71`, `npu_globals.c` defines a
31-entry Kite SET_WAIT table (indices 0..30). Entry 30 is
`wifi_mail_set_arht_chip_info`, not HWNAT initialization. That handler reads
six SerDes chip-info words plus a PHY TX GPIO on AN7581. The Linux enum
assigns `WLAN_FUNC_SET_WAIT_HWNAT_INIT` the numeric value 30, so sending the
usual one-word HWNAT_INIT request to Kite would invoke the wrong handler with
the wrong payload. The new MT76 provider check suppresses that command for
Kite while retaining it for the other generic NPU providers.

The Kite GET_WAIT table has 10 entries (indices 0..9), so
`WLAN_FUNC_GET_WAIT_NPU_VERSION` (10) is out of bounds. The Airoha NPU
platform driver skips that query for Kite and 98K. Kite SET_WAIT command 32
(`TX_BUF_CHECK_ADDR`) is also out of bounds; the platform driver does not
send it in Kite mode. Commands used by the generic host path—PCIe address,
descriptor setup, init-done, BA window, driver model, BAR, packet buffer,
BA-node address and force-to-CPU—remain in the valid Kite table range.

## Kite RX descriptor and BA ownership

The pinned Sirherobrine23/ClankerNPU AN7581 MT7916 host adapter writes a
24-byte descriptor, with ready in bit 0, fragment length in bits 14:1 and
total frame length in bits 28:15. The MT76 Kite path uses those masks for
both cache synchronization and packet assembly. Reject fragments above the
3500-byte actual host-copy limit and inconsistent fragment counts or last
flags. Word 2 is a classifier indicator on the audited receive path; do
not interpret it as extended replay-validation or PPE metadata. Explicit
Kite PPE metadata integration remains a separate task.

The platform initializes the device-tree BA pool, so MT76 must not allocate
and publish a second BA pool for Kite. The secondary reorder pool requires
5000 * 36 bytes. Before releasing the NPU, validate both reserved regions
for capacity, alignment, the 0x80000000..0xbfffffff address window, and
overlap with each other or the binary region. Vendor 98K retains its
original path.

The upstream host adapter caches both descriptor ring bases on initialization.
Do not assume an init-done or stop reply drains DMA or permits releasing the
published buffers. Kite now preflights both RX queues before publishing either descriptor base,
checks the ring extent against the firmware's 30-bit address alias boundary,
and retains allocations even on partial publication errors. Stop requests
force-to-CPU as a best effort, not as a DMA-drain acknowledgment; restart
remains disabled once the ring is published and stopped. This deliberately
requires reboot and retains the DMA allocations until reboot. A verified
firmware-side drain/reset protocol is still required for live recovery.

## Remaining validation gates

Provider selection and the known command-number collisions are now separated
in code, but this does not prove runtime compatibility. Still unverified on
HG5585F CT:

- NPU boot signature and successful mailbox round trips for each provider
- Kite RX descriptor ownership, lengths, ring indices and DMA reachability
- PCIe HIF0/HIF1 routing and the MT7916D dual-band setup
- BA reorder, BAR forwarding and protected-frame handling
- PPE return behavior, flow learning and interaction with the Airoha PPE/QDMA
- Recovery behavior after Wi-Fi driver reload or NPU restart

Do not flash the experimental provider until both provider builds complete
and the relevant logs have been reviewed. CI verifies the installed rootfs provider marker and both firmware files,
records their SHA256 hashes, and byte-compares the alternative pair to the
pinned build outputs. CI does not flash devices, write
registers or EEPROM, or run traffic tests. The upstream ClankerNPU repository
has no verified repository-wide redistribution license; this integration
fetches the pinned source rather than vendoring it. Check redistribution
rights before publishing alternative firmware binaries.


## PPE return metadata capability

At the pinned Sirherobrine23/ClankerNPU revision, `kite_ppe_return_isr()`
passes bits 20:16 of PPE_WIFI_BUF_INFO to `pkt_forward_bme()`. That function
passes them into the A-MSDU argument and sets classifier_result to zero.
`pkt_forward()` reduces classifier_result to the predicate `== -2`, which
is eventually written to host descriptor word 2. The audited path does
not preserve a verified full FOE hash / CRSN pair. No safe mapping to the
existing Linux PPE learning API has been established. Do not guess one.

MT76 exposes provider identity and raw word-2 zero/one/other descriptor
counters in read-only `npu_rx`. These are not packet or PPE hit counters.
For Kite, `npu_ppe` reports metadata_available=0 and
flow_learning=unsupported rather than fake zero reason counters. The
existing vendor 98K telemetry and intra-BSS eligibility are unchanged.
This limitation concerns host-side learning from Kite RX metadata, not
proof that all Ethernet PPE acceleration is disabled.

## Local firmware hardening revision r1

The pinned Sirherobrine23/ClankerNPU source is patched locally before the
experimental firmware build. The AN7581 Kite BA-to-TDMA path rejects
length underflow before narrowing to 16 bits. The AN7581 Kite TDMA
submission validates band, buffer ID, nonzero length and the entire
source extent (including Ethernet padding) within its 4096-byte buffer.
The original 98K firmware is unaffected. The r1 cache directory separates
these outputs from previous unpatched images, and the package verifies
the source patch digest as well as the binary hashes. This is not a
firmware compile or hardware validation. Cloud validation is manual only.

## Local firmware hardening revision r2

Patch 002 orders the AN7581 Kite fast-pipeline slot handoff: read ready ID,
acquire fence, read length; clear length, release fence, then publish empty
ID. Producer acquires after observing empty and releases before publishing
ready ID. This removes the sequentially consistent race in which the old
consumer clears a newly published length. RISC-V fences order accesses but
are not a substitute for cache coherency validation on hardware. The r2
cache checks the ordered two-patch SHA256 manifest. Existing r1 remains
available for comparison, not a verified firmware. TDMA lock selection
is still open: upstream queue mutexes already use IDs 10/11, and recursive
acquisition may stall the bus; do not blindly reuse the vendor lock.

## Local firmware hardening revision r3

Patch 003 serializes AN7581 Kite TDMA submission using hardware mutex 0,
following the upstream Kite HAS_HOT_TEXT path's mutex choice. Source audit
found queue mutexes 10/11, BA 5/6, reorder 8/9, allocator 12/13, mailbox
14 or 30, printf 15, SRAM 18 and buffer manager 28/29; no other active
AN7581 Kite user of mutex 0 was identified. Hardware ownership behavior is
not verified. Save and clear local MIE around the critical section to avoid
mailbox interrupt reentry. A failed acquisition returns an error without
unlocking; every acquired path releases before restoring MIE. Guard both
ring indices and order descriptor fields, ownership and doorbell. Keep
bounded existing full-ring retry; avoid printf locking inside the TDMA
section. This may drop frames on contention and increase IRQ latency; the
hardware lock semantics, ISR timing, BA call graph and performance remain
validation gates. The r3 cache tracks the ordered three-patch manifest.

## Local firmware hardening revision r4

004 bounds RX chain scanning to one ring, rejects zero/oversize fragments
and unsupported counts, checks BA indexing and fixes two buffer leaks plus
multi-RX DMA address selection. 005 snapshots metadata before ownership
transfer, adds queue/descriptor fences, checks both host ring pointers and
indices, validates source lengths and copies the current fragment rather
than the whole frame. Malformed non-final fragment slots are consumed.
006 serializes software-pool ownership under existing lock 28 and rejects
invalid/duplicate returns with a 700-byte bitmap. Failed lock acquisition
retains ownership and can reduce available capacity. Hardware lock, cache,
BSS and IRQ budget validation remain open. These patches target only the
pinned AN7581 MT7916 build; r4 has a distinct six-patch cache manifest.

## Local firmware hardening revision r5

007 acquires all 1536 RX IDs per band before writing radio descriptors,
returns only unpublished IDs on allocation failure, and rejects a second
publication even if a later stop clears the init flag. Queue and counter
allocation failures propagate through SET_DESC (0=failure, 1=success);
shared Pipeline is initialized once and forwarding waits for RX init.
The existing free API is void, so rollback is best effort if its mutex
acquisition fails. Allocated SRAM blocks are retained for retry, not freed.
008 validates SRAM table count and aligned allocation extent and checks
mutex acquisition; existing address-type reuse remains possible at capacity.
009 validates complete fragment chains and stops submitting later segments
after an exhausted retry. It also rejects short RX metadata and payload
length underflow. The host may already have received an incomplete prefix;
verified DMA cancellation and all-or-nothing host publication remain open.
R5 uses a nine-patch manifest and separate cache. No cloud build or flash.

## Local firmware hardening revision r6 (S14a)

010 serializes primary and secondary reorder index rings using existing allocation mutex 8, masks local interrupts during acquisition and ownership updates, checks lock failure and bounds, tracks outstanding nodes with independent bitmaps and rejects duplicate returns. This assumes one-time pool initialization; failed returns retain ownership. BA entry transactions remain open. No full build or hardware validation.

## Local firmware hardening revision r7 (S14b-1)

011 clears an A-MSDU continuation reference before its MPDU node is returned, initializes the MSDU count on node reuse, prevents counter underflow, and falls back to the host for a zero reorder window. These are local lifetime fixes, not a complete BA transaction or concurrency fix. No full build or hardware validation.

## Local firmware hardening revision r8 (S14b-2)

012 uses fixed hardware mutex 5 for BA entry transactions, with saved interrupt state and explicitly locked helpers. RX contention falls back to the host; BAR, reset and window mailbox commands report failures. DBDC changes after RX publication are rejected. The two-core fast classifier uses the common path. Lock hold times, DMA interactions, initialization ordering, host ACK semantics and actual RV32 compilation remain validation gates. This does not establish hardware correctness.

## Local firmware hardening revision r9 (S15a)

013 bounds AN7581/MT7916 synchronous host channel-3 polling and permanently poisons the channel on an unconfirmed completion. The current source ID is retained, no destination ready bit or host index is published, and the uncertain transfer is never retried. A full hardware reset is required before reuse. Later unstarted packets are dropped normally. Generic and asynchronous DMA paths are unchanged. Completion semantics, poll budget, single-consumer assumption, DMA reset and firmware compilation remain unverified.

## Local firmware hardening revision r10 (S15b)

014 rejects an unallocated TDMA ring, orders initialization before enable, checks the packet-buffer base and optional counter blocks, and protects whole-frame queue mutex 10 against same-hart PPE ISR re-entry. Producer/consumer queue indices and readiness accesses are guarded. No unverified DMA reset or PPE metadata mapping is added. Initial host handshake and hardware return generation semantics remain validation gates.

## Static review checkpoint (S16, r10)

All 14 ordered firmware patches (50 hunks over 10 pinned source files) were replayed by exact text/context matching, not by running Git or a C compiler. The build script now supports `--check-only` to perform the actual sequential Git patch checks without compiling or changing the firmware cache. It also checks the package manifest and pinned revision, and rejects linked stack extents outside the upstream 2 MiB DRAM layout before accepting binaries. This script has not yet been executed. The existing Kite PPE metadata capability remains explicitly unsupported; do not invent a FOE/CRSN mapping. The next gate is RV32 compilation, then both provider image builds, not an indefinite extension of static fixes.

## Standalone RV32 validation (S17)

Run the manual **HG5585F NPU RV32 preflight** workflow before any OpenWrt image build. Leave `check_only` unchecked to compile and link the experimental AN7581/MT7916 firmware; check it to run only the pinned patch series. The job uploads evidence (source revision, toolchain, patch/firmware hashes, sizes and logs), not firmware binaries. The `rv32-build-passed` marker only establishes successful standalone compilation, not OpenWrt or hardware compatibility. This workflow has not been run at the time of its introduction.

## Patch format correction (S17a, r11)

The first standalone RV32 run (47754015143) failed at `npu_tdma.c:685` before compiler installation. The five patches with context-free whole-block hunks now represent unchanged leading and trailing lines as unified-diff context. All 13 old/new hunk line sequences are unchanged. No firmware C behavior is changed; the cache and package release are bumped because patch hashes changed. The script prints the current patch name. A fresh real Git apply and RV32 build are still required.

## RV32 build checkpoint and dual-provider image validation (S17b/S18)

The standalone [RV32 run 47754268483](https://github.com/Li-tian-suo/ponwrt/actions/runs/47754268483) succeeded for r11 at `7c3eec3496633aad67c2812110537df084279a8e`: all fourteen patches applied with real Git, both firmware binaries passed checksum checks, and the ELF stack check passed. Linker usage: DRAM 50228 B / 2 MiB, SRAM 16900 B / 64 KiB (not the separate runtime SRAM allocator). Evidence is artifact 16031567852. The manual HG5585F CT image workflow now accepts `both` to run isolated vendor-98k and sirherobrine23 jobs; either provider can still be selected separately, and the default remains vendor-98k. Compare their recorded feeds.lock files before interpreting differences. The dual-image workflow has not yet run; no hardware validation is claimed.

## Shared kernel failure diagnosis (S18a)

Run 47757020591 failed at target/linux for both providers after successful toolchain builds. The quiet log does not expose the first kernel error. The manual HG5585F kernel patch preflight workflow checks the repository-pinned kernel tarball hash, overlays files and calls the existing patch-kernel.sh in the generic backport/pending/hack and Airoha platform order. It uploads logs and reject files and does not compile the toolchain, kernel or images. The next image build also uses V=s. No root cause is claimed until the actual reject or verbose compiler error is available.

## First confirmed shared kernel patch blocker (S18b)

Kernel patch preflight run 47765875573 rejected three hunks of 995-01 (airoha_npu.c #4 and airoha_offload.h #2/#3). The patch has been regenerated with full contextual hunks and updated offsets using the reconstructed post-994 sources. Its intended source output is unchanged, verified by exact text replay; the next mailbox patch still matches. A fresh full GNU patch preflight is required before image compilation. No firmware behavior or r11 cache revision changed.

## Full kernel patch preflight passed (S18c)

[Run 47767721389](https://github.com/Li-tian-suo/ponwrt/actions/runs/47767721389) succeeded at `97c58eb7da3845ed3b4f410ffdd10c0c8fd2a17b`. The Linux 6.18.60 archive checksum matched and the full GNU patch replay applied 790 patches (233 backport, 285 pending, 75 hack, 197 Airoha platform); 17 successful fuzz notices, zero failed hunks. The corrected 995-01 and subsequent patches passed. Evidence artifact 16037107697. This establishes patch preparation only, not kernel compilation or hardware operation. The next manual image validation should select both providers on current master, not re-run the old failed commit.

## 98K runtime comparison and Kite r12 candidate (S19a)

The dual-provider build passed at aa9c773e. The 98K 5 GHz open AP associated a client; both NPU receive channels advanced (+506/+662 descriptors). Kite r11 stopped with 0/52 descriptors and no associated station. This isolates the provider-dependent path, not a specific root cause. Raw vendor RV32 blob 0033f6c819998df58516a4634c964cca83129706 contains a DMA completion poll followed by the channel-mask write at file offset 0x3a6e..0x3aaa. The 013 one-read stale completion check is a local difference. Patch 015 allows a bounded clear wait while retaining fail-closed behavior. The polling budget remains uncalibrated, and a true timeout still quarantines the channel and retains its source ID. No new reset is assumed safe.

Kite-only NDBG counters 40..45 use the existing fixed debug block (layout 1, size 0x1000). Counter offset is 0x280 + 4 * index: submit 0x320, complete 0x324, stale 0x328, clear_fail 0x32c, timeout 0x330, poison_drop 0x334. These are event counts, not an exported live poison flag. Only use a validated read-only host mapping; do not expose the upstream write/command interface. Linux debugfs exposure remains a separate task. No runtime diagnosis or RV32 compilation of r12 is claimed. The 98K selection and binaries are unchanged.

## Kite read-only NDBG host snapshot (S19b)

Patch 145 extends the existing `phy*/mt76/npu_rx` output for the Kite provider only. The AN7581 NPU resource starts at 0x1e900000 and contains the fixed upstream NDBG host window at 0x1e906800. The reader uses existing regmap reads, validates magic 0x4e444247, layout 1, size 0x1000 and harts 1..8, then samples the six r12 DMA event counters and each hart's loop tag, heartbeat, last mailbox result and trap count. Invalid or failed reads are labeled instead of substituting zero. No new MMIO mapping, command mailbox access, memory write or 98K path change is introduced. Both PHY views share NPU state; use only one. Samples are non-atomic and the counters assume the matching r12 firmware; zero alone is not proof of health. A subsequent runtime test should compare `fw_dma:` and `fw_hartN:` before/after the same association attempt. Driver patch application, compile and hardware readability remain unverified.

The existing 135 patch sets `fast_pipeline` through the 98K-only FAST_FLAG mailbox request. The value is not a provider-independent measurement of firmware pipeline activity. Do not force that mailbox command for Kite without ABI evidence.

## Kite RX ownership ordering and counters (S19c, r13)

Patch 016 avoids Core 2 using a cached pre-initialization driver model after the 2.4 GHz ring becomes ready. The stable DBDC model (1/2) belongs to Core 1. This assumes the host sets the model before ring publication and does not change it with live rings; no dynamic transition protocol is claimed. RX DONE is acquired before payload reads; descriptor replenishment is ordered before the existing CIDX doorbells, with the same batching and ring size. No claim that the 98K firmware uses the same doorbell cadence is made. Fences do not establish hardware cache coherency on their own.

NDBG counter slots 46..49 are completed RX chains (2G/5G) and CIDX doorbell writes (2G/5G). They include malformed completed chains and do not imply successful delivery. The existing 145 reader prints them separately as `fw_rx:`; matching r13 firmware is required. Compare these with `fw_dma:` and hart heartbeat in the same before/after snapshots. No compile or hardware validation yet. The vendor 98K path is unchanged.

## Kite MAC RX diagnostics (development branch)

Patch 146 reports `host_mac_native:` and `host_mac_npu:` in the existing npu_rx view. Each counts normal packet entry, MAC parser failure, submission to mt76_rx, and parsed 802.11 management, authentication, association request and reassociation request frames. Ethernet-translated packets are excluded from frame subtype inspection. These are cumulative device-wide observations, not per-band or hostapd acceptance counts. Compare snapshots during one client association attempt. No changes to RX routing or security policy, and no change to the r13 firmware. Kernel build and runtime behavior remain unverified.

## Kite r14 queue and pool observations (development branch)

Patch 017 adds per-hart counters for software pool allocation lock failure, return lock failure, pool empty, piNode producer lock failure and piNode guard rejection. Slots 50..89 are five banks of eight hart-local u32 counters; slots 90..91 count Core 3 piNode Host Ring submit results. 145 prints aggregate `fw_queue_pool:` after NDBG header validation. Rejections include invalid queue base/index and occupied entries, not only full rings. Counters do not cover every drop and are non-atomic snapshots; a free-lock failure retains ownership under existing 006 behavior. No new recovery mechanism or register writes. Use matching r14 host and firmware only. Build and runtime unverified.

## Kite non-data host bypass candidate (r15)

Patch 018 uses the Group 4 frame-control field at byte 24 to reject non-data types from the normal BA classifier. Existing host fallback retains ownership until submission; all data predicate results and the no-BA test mode are unchanged. NDBG slots 92/93 are displayed as `fw_nondata: host_2g=... host_5g=...` and count this particular bypass, not all management frames or actual host delivery. The association root cause and 98K binary classifier parity have not been established. No compile or hardware validation yet.

## Kite RX format eligibility (r16)

Patch 019 uses the fixed Linux MT7916 descriptor definitions to prevent unsupported ten-bit WCIDs aliasing the existing eight-bit BA/stats state, and to restrict normal classifier TDMA candidates to translated Ethernet frames with the existing two-byte pad, no fragment indication, consistent Group 3/5 and a complete Ethernet header. WCID zero is sent to the existing host path instead of the normal classifier's free-only branch. Linux retains packet validation; there is no authorization or replay bypass. This can reduce hardware offload coverage. The diagnostic no-BA mode is unchanged. `fw_format: host_2g=... host_5g=...` counts these candidate fallbacks, not host delivery. Counter slots 94/95 are the last two slots in existing NC_MAX=96. Matching r16 firmware/host needed. 98K unchanged, no actual compile or hardware test.
