# 源码快照说明

本目录保存与固定候选对应的源码，仅供只读代码审查。源码快照不是开发源。所有修复必须进入正式补丁或 ClankerNPU 实际源码，再重新生成快照。

## RX08-A 当前快照

- 标签：`rx08-a`
- 固定路径：`research/source-snapshots/rx08-a/`
- 当前指针：`research/source-snapshots/current`
- `mt76/`：实际展开并应用全部 mt76 补丁的构建源码。
- `mt76-package/`：正式源码中的 mt76 软件包、Makefile 和完整补丁集。
- `airoha-kernel/`：Airoha target、内核补丁、DTS 和配置。
- `BUILD-INPUTS.txt`：快照来源和输入路径。
- `SNAPSHOT-SHA256SUMS`：快照内全部文件哈希。

`tools/hg5585f/snapshot.sh` 从正式源码和实际展开的 mt76 构建目录生成快照。若展开源码不唯一或缺少 `mt7915/npu.c`，工具失败退出，不生成不完整快照。

## 重建规则

- mt76 上游提交：`21c0868e12ee8a40705c83cae12d189aafad6a18`
- 补丁目录：`/root/ponwrt-hg5585f-clanker-dev/package/kernel/mt76/patches`
- 当前新增补丁：`139-mt76-mt7915-clanker-dual-pcie.patch`
- 快照必须反映实际构建的补丁应用结果，不能只复制补丁目录。
