# HG5585F Permanent Toolkit

Every tool sources `/root/hg5585f/project.env` through `lib/common.sh`.
Do not hard-code build, source, artifact, device, or log paths in ad-hoc scripts.

| Tool | Purpose |
|---|---|
| `build.sh` | Select full, kernel, mt76, package, or missing-image build stages. |
| `package.sh` | Reuse build objects to install, package FIT, or install local APKs. |
| `verify.sh` | Verify RX07 FIT images, components, hashes, padding, modules, and APKs. |
| `deploy.sh` | Upload and flash a verified sysupgrade image over SSH with explicit `--yes`. |
| `rollback.sh` | List preserved rollback images or delegate a restore to `deploy.sh`. |
| `module-check.sh` | Check mt7915e and Clanker firmware hashes locally or on the router. |
| `collect-logs.sh` | Import COM4 serial captures and collect bounded remote runtime evidence. |
| `snapshot.sh` | Create immutable Airoha and mt76 source snapshots for independent review. |
| `publish.sh` | Commit and push the configured canonical source branch. |

## Examples

```bash
/root/hg5585f/tools/verify.sh --device-check
/root/hg5585f/tools/build.sh kernel
/root/hg5585f/tools/package.sh sysupgrade
/root/hg5585f/tools/module-check.sh
/root/hg5585f/tools/rollback.sh --list
```

Build and package commands reuse the canonical build tree. They do not clean it.
Deployment remains explicit because `deploy.sh` requires `--yes`. System tools
such as dumpimage, mkimage, unsquashfs, sha256sum, and xz are preferred over
custom parsers.
