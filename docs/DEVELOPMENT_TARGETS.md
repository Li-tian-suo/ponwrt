# PonWRT development targets

These targets track work that can be verified in the repository. They do not claim a kernel build or hardware result.

| ID | Target | Evidence required | Status |
| --- | --- | --- | --- |
| T01 | Replay mt76/mac80211 patches 150–159 | `tools/ser-review/replay-candidates.ps1` dry-run against pinned source trees | Ready |
| T02 | Check patch dependencies and target files | Script exit status plus source commit IDs | Ready |
| T03 | Validate MT7916 recovery lifecycle changes | Static review, compile, then device evidence | Open |
| T04 | Validate NPU Core4/5/6 profiler changes | Profiler output and repeatable workload | Open |
| T05 | Validate board-specific UBI/FIT layouts | Profile build and manifest inspection | Open |

The script intentionally uses dry-run mode. A successful check means that patch context applies cleanly to the supplied source tree. It does not mean that the code compiles or works on hardware.
