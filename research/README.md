# HG5585F ClankerNPU 研究与审查资料

本目录记录 `dev/hg5585f-clanker` 分支上 HG5585F CT 的 ClankerNPU、Airoha NPU 公共驱动与 mt76 宿主驱动开发资料。它服务于固定 commit 的独立代码审查和实机验收，不是第二套开发源。

## 目录

- `PROJECT-STATUS.md`：当前开发阶段、已验证项目和阻塞项。
- `REVIEW-TRACKER.md`：外部审查编号及处理状态。
- `BUILD-INFO.md`：固定版本、构建参数、产物路径和 SHA256。
- `ABI-CONTRACT.md`：三层命令、返回值、Ring、DMA 地址域和描述符契约。
- `CHANGELOG.md`：RX05、RX06、RX07 的源码变更。
- `clanker-npu/`：ClankerNPU 上游快照、当前参与编译的源码及差异补丁。
- `source-snapshots/`：应用补丁后的 Airoha 内核和 mt76 关键源码快照。
- `runtime-logs/`：脱敏后的串口、dmesg 和验收日志。

## 快照规则

`source-snapshots/` 和 `clanker-npu/upstream/` 只用于只读审查。任何修复必须进入正式补丁、内核源码或 `clanker-npu/current/`，完成构建后重新生成快照。不得在快照目录直接开发。

## ClankerNPU 来源

- 上游：`https://github.com/Sirherobrine23/ClankerNPU`
- 固定提交：`8872070fc3859fe45b41af8acc72be2553ecce71`
- 作者：Matheus Sampaio Queiroga
- 上游归档 SHA256：`D36983224A744BDA9A37AE6EED0684989F8025F338BF9096A8277B81107AA455`
- 当前参与编译源码：`research/clanker-npu/current/`
- 上游对照源码：`research/clanker-npu/upstream/`
- 差异补丁：`research/clanker-npu/patches/rx05-stage2-combined.patch`

上游固定提交没有发布 `LICENSE` 或 `COPYING` 文件，GitHub license API 查询返回 `404`。本仓库保留原始作者和来源信息，不虚构许可证。上游目录中的 `ClankerNPU/Makefile` 属于 OpenWrt 打包文件，已保留在 `upstream/ClankerNPU/Makefile` 供来源核对；`current/` 按固件源码树组织，不包含该打包文件，因此完整 diff 会显示该文件被删除。它不参与当前固件源码构建。

## 审查边界

`research/source-snapshots/airoha-kernel/drivers/` 和 `research/source-snapshots/mt76/mt7915/` 来自当前构建树中应用补丁后的源码。对应原始补丁仍在 `target/linux/` 和 `package/kernel/mt76/patches/`。源码快照用于定位 ABI 和行为，不替代正式补丁。
