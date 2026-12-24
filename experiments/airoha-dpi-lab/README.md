# AN7581 DPI lab (stage 1, not production QoS)
Based on crysister/luci-app-rtl9617c-qos-v2 commit 43220f6b62d6dff7e1d16cac33e64a2201d6a63b (GPL-2.0). Upstream author and catalog attribution retained.
Only kernel classifier and catalog are carried over. Realtek L3TE/FE callback removed. No PPE counter backend or QDMA rate limiter.
Defaults: no autoload, classification and audit disabled, no init/hotplug/fw4 edits or logging upon installation. Two APKs are built separately only on experimental workflow input, not inserted into firmware. Kernel ABI must match.
Direct compilation against AN7581 Linux 6.18.60/GCC 14.4/real Module.symvers passed; no hardware runtime validation. Original ucode compiler produced 378 apps, 879 domain rules and 25 signatures, zero warnings and zero block rules.
Before enabling: validate conntrack marks, IPv4/IPv6 hooks, fw4/PPE first-packet gating and cleanup, both NPU modes and on-device throughput. No POL2 hardware counters or rate limiting claims. Lab package has no enable actions or Realtek-specific LuCI functions.

Flow telemetry v2 appends conntrack ID as field 17. The lab uses default-zone conntrack only and holds exact connection identity; old tuple-only telemetry is deliberately rejected. The PPE/offload path remains unvalidated.

Private-state backend: the legacy bit encoding is internal only and must not be used to program nft ct marks. At most 16384 live admissions, no eviction of a live CT. Admission errors are counted and an active classified enforcement path drops rather than treating unknown state as permitted. Still software lab only; secure flowtable exclusion and actual kernel/traffic/policy transition tests pending.

## Software-only policy transition (experimental)
Rules and MAC-list writers publish a temporary transition guard, drain existing forward-hook RCU readers with `synchronize_net()`, update the policy and private state, then release the guard. In the actual Linux 6.18.60 source, `nf_hook()` encloses `nf_hook_slow()` in an RCU read section, and `synchronize_net()` waits for RCU. The guard applies to supported forwarded TCP/UDP connections when the engine is active; it does not quiesce hardware bypass or all other hook/config paths.

A partial rule or MAC removal never clears an evicted connection's block merely because its epoch changed. Rebind may explicitly unblock a cached connection with classification evidence. Unresolved blocked connections remain blocked while any block rules or MAC list entries remain; reconnect with a fresh CT, or remove all blocking policies, to release unresolved state. Epoch wrap is covered. The manual override path treats any private blocked state as blocked. Blocking ruleset commits clear the previous DONE flag even when the previous ruleset already contained blocks.

**Limitations:** existing previously permitted connections whose L7 evidence has already been lost can still be misclassified after adding a new rule: clearing DONE does not recreate old handshakes. The concurrent control/config and fast path need actual runtime stress testing; a software hook guard does not exclude or flush already-offloaded flows. Do not enable enforcement on an actual router based on this change. The previously archived APKs are from the prior 4986bf0 source and do not contain this update.

### Private CT identity / shadow observer

The private-state classifier now retains fresh named L7 matches as exact IDs, generation and source. Identity invalidates on policy sweep, including generation wrap; labels are unavailable when stale, ambiguous, manual/exempt or blocked. The optional independent `rate-lab/prepare_shadow_build.py` build connects real software policer accounting in **dry-run only**, preserving every existing verdict. This shadow build is not part of the Full workflow or default package. No bridge/hardware coverage or enforcement is claimed. See rate-lab/README.md.
