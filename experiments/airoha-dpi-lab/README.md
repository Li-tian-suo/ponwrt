# AN7581 DPI lab (stage 1, not production QoS)
Based on crysister/luci-app-rtl9617c-qos-v2 commit 43220f6b62d6dff7e1d16cac33e64a2201d6a63b (GPL-2.0). Upstream author and catalog attribution retained.
Only kernel classifier and catalog are carried over. Realtek L3TE/FE callback removed. No PPE counter backend or QDMA rate limiter.
Defaults: no autoload, classification and audit disabled, no init/hotplug/fw4 edits or logging upon installation. Two APKs are built separately only on experimental workflow input, not inserted into firmware. Kernel ABI must match.
Direct compilation against AN7581 Linux 6.18.60/GCC 14.4/real Module.symvers passed; no hardware runtime validation. Original ucode compiler produced 378 apps, 879 domain rules and 25 signatures, zero warnings and zero block rules.
Before enabling: validate conntrack marks, IPv4/IPv6 hooks, fw4/PPE first-packet gating and cleanup, both NPU modes and on-device throughput. No POL2 hardware counters or rate limiting claims. Lab package has no enable actions or Realtek-specific LuCI functions.

Flow telemetry v2 appends conntrack ID as field 17. The lab uses default-zone conntrack only and holds exact connection identity; old tuple-only telemetry is deliberately rejected. The PPE/offload path remains unvalidated.

Private-state backend: the legacy bit encoding is internal only and must not be used to program nft ct marks. At most 16384 live admissions, no eviction of a live CT. Admission errors are counted and an active classified enforcement path drops rather than treating unknown state as permitted. Still software lab only; secure flowtable exclusion and actual kernel/traffic/policy transition tests pending.
