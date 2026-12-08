# MT7916 lifecycle audit — 2026-12-08

Base: Enceka 4ca939ad, mt76 21c0868e12ee8a40705c83cae12d189aafad6a18; ponwrt rollback 4f13d7eb2a2fd6d736b97b71390c0dc8b5dcb0ac.

Patch 142: failed stop marks published transport retired (including 98K); existing retained cleanup keeps queue reservations and buffers until reboot. AP intra-BSS remains stopped until both MCU calls succeed. Duplicate WED reset returns EBUSY before flushing. These changes do not alter successful 98K descriptor or firmware paths.

Validation: reconstructed main.c, npu.c and mmio.c by applying the relevant existing patches with unique exact hunk contexts; checked each new replacement against that reconstruction. No compilation, fault injection, flash or runtime validation performed.

Open: DMA reset return handling and balanced NAPI retry/cleanup, WED initial request failure/timeout recovery, mailbox late replies, PPE failed unbind and station transitions. Do not blindly re-enable offload following an ambiguous hardware timeout. Retired transport may require reboot; intentionally sacrifices recovery availability rather than reusing a potentially active queue. No firmware changes.
