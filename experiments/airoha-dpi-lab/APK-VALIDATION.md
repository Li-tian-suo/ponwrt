# Local APK packaging test (2026-12-24)
Source module: 4986bf0535d, AN7581 Linux 6.18.60, GCC 14.4.0.
The independently linked module was packaged using the existing OpenWrt host apk-tools 3.0.5 and the exact kernel virtual-package dependency from the previously built Full firmware. This is a local unsigned lab package, not an official signed feed or a completed Full build.

| APK | SHA256 |
| --- | --- |
| kmod-airoha-dpi-lab-6.18.60.2.0.0-r1.apk | aba1ac66683ff7cdb507970e6b66c811b77fdd0cc32a80838533d0f034e98bc1 |
| airoha-dpi-lab-data-2.0.0-r1.apk | 79c11b6bfc77f7c43c99cde5ce9ca479e86455dacb257ceef96af25f14e90e98 |

The kernel dependency is exactly `kernel=6.18.60~b5c3e7b676e1943a2384d41d50199f2c-r1`; architecture aarch64_cortex-a53, catalog noarch. Both packages extracted and verified byte-for-byte. The actual apk resolver installed 13 packages into a new unprivileged offline test root, with scripts and networking disabled, then confirmed both lab packages were installed. No lab init scripts, module autoload entries or firmware writes. Neither lab package has an install script. The unstripped module and catalog are the exact tested artifacts, not a claim of upstream OpenWrt package build reproducibility.

## Blocking policy limitation
The original classifier's epoch sweep clears evicted blocked states whenever a rule is removed while other rules remain. The old connection may have lost its TLS/HTTP/DNS evidence and cannot necessarily be classified again. The done fast path and RCU rules publication/rebind also need generation consistency. This must not be interpreted as production-safe enforcement. A safe solution needs explicit policy-generation handling and either sufficient retained classification evidence for selective reevaluation or conservative drop of unresolved old connections until reconnect. Software-only enforcement must also prevent or exclude pre-existing and new offloaded flows. No real-router module load or throughput or per-app rate-limit validation has been performed.
