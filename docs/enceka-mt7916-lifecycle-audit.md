# MT7916 lifecycle audit — 2026-12-08

Base: Enceka 4ca939ad, mt76 21c0868e12ee8a40705c83cae12d189aafad6a18; ponwrt rollback 4f13d7eb2a2fd6d736b97b71390c0dc8b5dcb0ac.

Patch 142: failed stop marks published transport retired (including 98K); existing retained cleanup keeps queue reservations and buffers until reboot. AP intra-BSS remains stopped until both MCU calls succeed. Duplicate WED reset returns EBUSY before flushing. These changes do not alter successful 98K descriptor or firmware paths.

Validation: reconstructed main.c, npu.c and mmio.c by applying the relevant existing patches with unique exact hunk contexts; checked each new replacement against that reconstruction. No compilation, fault injection, flash or runtime validation performed.

Open: DMA reset return handling and balanced NAPI retry/cleanup, WED initial request failure/timeout recovery, mailbox late replies, PPE failed unbind and station transitions. Do not blindly re-enable offload following an ambiguous hardware timeout. Retired transport may require reboot; intentionally sacrifices recovery availability rather than reusing a potentially active queue. No firmware changes.

## Round 2 — mailbox fail-closed

Patch 997 latches an uncertain mailbox completion for the MT7916 RX-only firmware profile under cores[0].lock, prior to unlocking. A later request returns -ESHUTDOWN without touching the coherent buffer or ringing the doorbell. Completed firmware-status errors retain the upstream handling. No automatic clearing on Wi-Fi reset. This may disable additional NPU control operations until reboot; not a full firmware recovery mechanism. AN7583 and other non-98K profiles are unchanged. Existing hardware flow entries are not automatically flushed by this patch. DMA reset and PPE unbind recovery remain open. No build/runtime verification.

## Round 3 — PPE slot ownership

Patch 998-14 prevents NF takeover while an intra-BSS slot remains owned after failed eviction, and stops reporting failed learning writes as successful. The closing flow remains available to GC; L2 subflow allocations are discarded on failed commit. The existing hardware invalidation itself is unchanged. This does not guarantee immediate revocation of hardware forwarding when a write fails, nor solve failed NF removal. Checked the three contexts against 998-10 and reviewed later 998-11/12 changes. Full patch application and compilation remain untested. DMA reset error handling remains open: avoid unbalanced NAPI disable on retry and teardown.

## Round 4 — RX BA and downward STA transitions

Patch 143 checks mt76_rx_aggr_start allocation before MCU/NPU programming; attempts MCU BA stop even after failed NPU stop; logs NPU station-clear failure during downward state transitions and still calls mt76_sta_state. mac80211 v6.18.60 sta_info.c explicitly disallows failure of downward transitions. Existing initial WCID clear check is preserved. No claim of hardware cleanup on NPU timeout. Contexts reconstructed from pinned mt76 and four preceding patches. No build or runtime validation. DMA reset remains open.

## Round 5 — DMA recovery containment and TX BA state

Patch 144 checks full/partial DMA reset and final DMA start for 98K. A fatal error latches a recovery fault, attempts NPU/WED stop, masks IRQs and balances NAPI for teardown without scheduling normal data processing, restarting TX worker or waking mac80211 queues. It does not claim DMA has drained or implement automatic recovery. Other NPU profiles preserve their existing recovery behavior. TX BA operational is marked only after MCU success. Context replay against pinned mt76; no build or runtime validation. MCU reset handshake timeouts and full recovery failure unrelated to DMA remain open.

## Round 6 — reset handshakes and failed PPE expiry

Patch 145 checks all three partial-reset MCU waits for 98K and uses the existing terminal DMA containment on timeout. Reset work without a recognized reset request no longer flushes intra-BSS state. Patch 998-15 marks unsuccessful intra-BSS expiry CLOSING and prevents residual hardware activity from refreshing closing-flow leases while retaining GC retries. No claim of successful hardware invalidation or automatic restart. Non-98K DMA recovery behavior and all firmware binaries remain unchanged. Exact mt76 context replay and PPE prior-patch context checks only; no full kernel patch application, build or runtime verification. WED request timeout recovery and multi-BSS hardware tuple ambiguity remain open.

## Round 7 — WED completion uncertainty and idempotent PPE close

Patch 146 checks terminal DMA failure and latches 98K WED request failure/timeout to prevent later retry using an untagged completion. Reinitialize both completion counts before a serialized 98K reset request. Does not repair FE reset or prove hardware quiescence; a reboot may be required. Patch 998-16 retains the original close timestamp on repeated flush and counts observation-path UDP expiry only on successful free. No changes to firmware or board data. Checked relevant mt76 patch contexts and PPE contexts, not full kernel application or runtime. E04 automatic recovery, NF invalidation, multi-BSS ambiguity and lock performance remain open.

## Round 8 — NF slot quarantine

Patch 998-17 introduces UNCERTAIN ownership on failed NF hardware writes or unreadable NF removal entries, disallows software NF and intra-BSS reuse, and fixes UDP candidate expiry accounting in GC. This does not stop hardware forwarding or prove the hardware has forgotten a failed entry; no automatic recovery is implemented and slots can remain unavailable until reinitialization. Applies to the common PPE path, including non-98K devices on failures only; normal success path unchanged. Context checked against 998-10/12/14, no full kernel application/build/runtime validation. Multi-BSS hardware ambiguity remains open.

## Round 9 — VLAN admission and GC locking

Patch 998-18 rejects hardware VLAN-tagged skb in direct intra-BSS parsing, since the current tuple/template does not carry the VLAN metadata. It changes only background intra GC lock granularity to one bucket, reschedules outside the lock, and tests stopping before each bucket and requeue. No flow pointer is used after dropping the lock. Synchronous policy flush remains unchanged. This reduces lock scope but is not a measured latency result or a hard bound on per-bucket cost. Existing same-tuple BSS collision fallback is deliberately retained: there is insufficient evidence that hardware can distinguish these keys. No firmware changes. Prior-patch context and format checks only; full application/build/runtime verification pending.

## Round 10 — 98K ring setup error propagation

Patch 147 checks existing 98K host-adapter register reads and writes before declaring startup successful, reads base before descriptor modification, and resets the software consumer index when an empty ring is initialized. A setup failure retires the transport and preserves reservation through patch 142; no new register accesses, legacy startup unchanged. Replayed 77 applicable hunks in npu.c/dma.c in sequence, including patch 133; no context failures. New contexts checked against reconstructed npu.c. No full build, kernel patch replay or runtime verification. Fault containment is not proof of DMA quiescence; reboot may be required.

## Round 11 — probe failure and HIF lifetime

Patch 148 avoids disabling an untouched queue's IRQ on early NPU probe failure (q->dev is assigned before IRQ setup), serializes HIF list deletion with existing hif_lock, and defers the primary driver's HIF2 reference release until after unregister/teardown. A device reference alone does not prevent independent secondary PCI driver unbind; that issue remains open. RX fragment metadata ABI is not established; no changes to its interpretation. Reconstructed applicable mt76 hunks and verified new contexts, no compilation or runtime validation.

## Round 12 — FiberHome AN7583 feed and BDBOB validation

The dedicated workflow now replaces exactly one pon_drivers feed declaration rather than silently depending on an unpinned URL matching sed. prepare-feeds verifies the exact pinned HEAD before applying board patches. The BDBOB parser requires the documented 0x780 payload (both pinned GN28L95 and UX3363 apply functions require that size), uses the complete model string and bounds the comparison. Retains the original 0x100 scan window and opt-in property, no changes to calibration register programming. Exact BDBOB patch replay against pinned driver completed. No build/flash or calibration write. Existing 0x8a000000 load address is unvalidated; old repository used 0x88000000 but current AN7583 DTS reserves 0x87000000–0x8a000000 for QDMA. Do not silently restore the overlapping value; verify U-Boot FIT load and full image size before flashing. Existing bosacal/identity writable flags are unchanged; no actual data writes authorized. AN7581 feed unchanged.

## Round 13 — UBI upgrade preflight and Full image manifest

Both Airoha subtargets now check the actual volume name returned by nand_find_volume instead of its exit status: the helper falls through a for loop and can return zero with no matching volume. Reject missing/invalid/zero FIP data_bytes. This is a read-only layout check, not FIP authenticity verification; no new flash operations. Three-device Full workflow validates every collected manifest against required packages plus the common board-specific Wi-Fi, FIT and 98K firmware packages. Removes any old sha256sums before generating the artifact checksum list. Naoki66 package recipes and dependencies reviewed at the pinned revision; no changes to LOID or authentication. No full Kconfig resolution, build, hardware test, or workflow dispatch. Existing AN7583 dedicated firmware unchanged.

## Round 14 — Full configuration and flow-statistics constraint

The three-device workflow now explicitly selects the shared MT7916 driver, radio firmware, wpad and 98K firmware before defconfig rather than relying exclusively on device package lists, checks the three existing Enceka firmware guard Kconfig flags and FIT package selection, removes stale per-device package overrides, and uses deterministic device ordering. Guards retain upstream default-y policy; no firmware source binary changes. Reviewed exfat/OpenClash/AdGuardHome/DiskMan package names against the available feed recipes. Both Airoha kernel configurations currently disable NET_AIROHA_FLOW_STATS; enabling the symbol alone would not activate counters: Linux 6.18.60 excludes AN7583, and Enceka patch 991 excludes the AN7581 CPU-init path and bypasses NPU stats initialization. Preserve these restrictions pending a supported stats implementation rather than issue unverified mailbox calls. No actual defconfig/build/flash performed; other Full workflows unchanged.

## czghzh integration — Fullcone NAT

Source: czghzh/ponwrt@63e46786d4955c2bcdb039b0165aa6b5c673bd51 (SER/fullcone/PPE tuning commit). Imported the two fullcone patches unchanged with release 5; identical pinned nft-fullcone source and prior 010 compatibility patch. Replayed 1, 23, 12 hunks of 010/011/012 using exact contexts and nearest expected line for duplicate contexts. No compile or runtime validation. Do not replace Enceka's driver, PON feeds, board layout or image workflow. WED/SER changes require separate compatibility review.

## czghzh integration — WED/SER recovery

Source: czghzh/ponwrt@63e46786d4955c2bcdb039b0165aa6b5c673bd51. Imported the Airoha WED reset patch unchanged as 998-19 to avoid collision with the existing mailbox patch 997. Seven WED hunks replayed on the reconstructed 990-02/992/996 WED source. Adapted mt76 SER patch as 149: defer 98K restart until MCU firmware reload, stop WED before WFSYS reset and restore source routing values, retain earlier failure containment on NPU restart error. Restrict radio changes to 98K; keep original late RXWB_KEEP write rather than remove it globally. 24 prior applicable mac.c/dma.c hunks replayed and four new contexts matched. Not a full merge; no changes to feeds, DTS, WRED, third-party package repositories or SMP defaults. No compile, flash or runtime validation; hardware reset sequencing imported from czghzh, not independently tested.
