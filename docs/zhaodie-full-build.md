# 兆迭 (Enceka) AN7581 full build

Base: Enceka/ponwrt exp/npu-idle-cores b65715754c1b58782f5d672073d17aadecd96d0b.
No local master driver patches. HG5585F-CT only. Third-party UI: iStore (luci-app-store), PassWall 1 and OpenClash; no iStore home/dashboard or PW2. Dependencies of these packages are allowed. All target-compatible kmods selected via CONFIG_ALL_KMODS; ordinary USB/network/serial/storage/printer drivers built into images, remaining kmods are separate packages to avoid NAND overflow and incompatible built-in drivers. Standard LuCI and native PON support retained. OpenClash UI is included; core download is managed by OpenClash itself after installation. No bundled proxy subscription or credentials.

Use the matching target package archive and signing public key from the same build; kernel ABI differs from other builds. Check manifests for the CT image before flashing. All-kmod build coverage is target/config dependent, not every Linux driver. Workflow does not publish or flash firmware.
 
Build gate: clean upstream driver baseline, feed and resolved config check, source download, real kernel/mac80211/mt76 prepare, kernel and mt7915e compile, then full image. Failure prevents later stages; logs/config uploaded even on failure. Selected kmod output checked after build. Superseded runs in same concurrency group cancelled.
