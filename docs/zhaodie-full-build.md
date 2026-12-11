# 兆迭 HG5585F-CT full build

Base: Enceka/ponwrt exp/npu-idle-cores b65715754c1b58782f5d672073d17aadecd96d0b. CT only. No changes to upstream driver/board sources. Third-party UI: iStore store, PassWall 1, OpenClash; no iStore home, PW2 or Argon. Ordinary USB networking, tethering, serial, printer, filesystem and storage drivers installed in firmware. All other compatible kmods built as separate packages, not all inserted into limited flash. OpenClash core can be downloaded in OpenClash itself. Build records actual feed revisions.

Preflight gates: source ancestry and driver diff, feeds, resolved CT profile and required packages, source downloads, toolchain, real patch preparation and wireless module compilation. Full build only after gates succeed; then require matching CT image, package manifest and selected kmod output. Upload diagnostics even on failure. New push cancels earlier runs in the same group. No automatic flash or public release. Use offline packages from this exact build, matching kernel ABI.

Initial three-device run 48888838256 stopped during defconfig: qt5base recursive Kconfig dependency and missing iStore, USB printer/HID, and PassWall nft option. Remove only qt5base's unused feed link; explicitly request hardware gates and iStore runtime dependencies; retain strict checks (not a verified fix yet). No change to Enceka source files.
