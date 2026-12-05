# HG5585F CT 项目状态

更新时间：2026-12-06（Asia/Shanghai）

## 固定基线

- 仓库：`https://github.com/Li-tian-suo/ponwrt`
- 开发分支：`dev/hg5585f-clanker`
- 当前云端基线 commit：`9e38dc3f356047fba05e4082f1c13a8845a4b006`
- RX08-A 实现提交：本提交
- `master` 保持原样。
- RX05 实机回退点：`9d495f03f81bae12b1b8d5c349cbb8612c3ce457`

## 当前阶段

RX08-A 已完成代码修改和 mt76 增量编译，正在进入实际镜像与设备验证准备阶段。RX08-A 只处理 MT7916D 双 PCIe port 2/3 与 Band1 HIF2 BAR0 映射，不包含 FAST_FLAG、Host Adapter 生命周期、描述符 ABI 或 PPE/QDMA/WRED 修改。

当前 RX07 在 `wed_enable=Y npu_enable=1` 下可完成 probe 并建立两个 1536 项 Radio RX Ring，但 5 GHz 无法稳定认证和关联。关闭 NPU 时基础关联正常，因此本轮优先验证宿主 PCIe BAR 与 port 映射。

## 已确认的源码成果

- RX05：MT7916 TX-only WED 下建立 HIF2，设置 PDMA_BAND，映射 TX-free 中断，并保留 MT7915/Clanker 1536 项 Radio RX Ring 契约。
- RX06：Clanker Kite 不再发送 WiFi SET_WAIT 命令 30，MT7916 DRIVER_MODEL 使用 Clanker 的索引 2。
- RX07：公共 Airoha NPU 驱动识别 `airoha,npu-clanker-kite`，对 98K 和 Clanker 的 MT7916 limited ABI 统一门控 SET 30 及以上、GET 10 及以上命令，并保留必要内存命令。
- RX08-A：新增 `139-mt76-mt7915-clanker-dual-pcie.patch`。双 PCIe MT7916D 在 HIF2 存在时使用 port 2/3；Band0 使用主 PCIe BAR0，Band1 使用 HIF2 BAR0。Clanker 通过 `airoha_npu_is_clanker_kite()` 独立识别，不归类为 98K。
- Clanker 1536 项 Radio RX Ring 契约保持不变。
- WED 全复位前先停止 NPU、WED 和 WFDMA。

## 构建状态

- `CONFIG_NET_AIROHA_NPU=y`。RX07 公共 NPU 修改位于内核/FIT，RX08-A 修改位于 mt76 模块。
- 当前实际目标为 `fiberhome_hg5585f-ct`。
- RX08-A 增量构建使用现有缓存、12 个逻辑核心（CPU 0-11），退出码为 0。
- 构建日志：`/root/ponwrt-logs/build.latest.log`
- 新 `mt7915e.ko` 与 `kmod-mt7915e` APK 已生成并通过哈希、vermagic 和补丁应用核验。
- 完整镜像尚未生成，最终镜像 SHA256 和 sysupgrade metadata 不在本次模块候选范围内。

## 实机状态

- RX05 已完成 2.4 GHz、5 GHz 及双频同时关联的基础验证。
- RX07 已上机，双 PHY 和两个 1536 项 Radio RX Ring 已建立，但开启 NPU 后 5 GHz 仍无法稳定关联。
- RX08-A 尚未刷机，因此 M09 只能记录为 `BUILD_PASS`，不能标记 `RUNTIME_PASS`。
- Clanker RX 描述符消费与回收、WED TX 硬件路径、PPE 联合转发仍待实机计数验证。

## 未关闭事项

- RX08-A 首次实机验收需要确认 `port=3`、Band0 地址域 `0x241xxxxx`、Band1 地址域 `0x201xxxxx`、两个 1536 Ring 以及双频关联。
- M02、M04、M06、M03、M05、M07、K04、C01、C04、C06、C07 继续按审查表分层处理，不混入 RX08-A。
- 若 RX08-A 的 PCIe 映射通过但 5 GHz 仍失败，下一候选再单独处理 Host Adapter 生命周期或描述符 ABI。
- Clanker 上游缺少明确 LICENSE，公开分发前需确认授权。
- 详细证据和修复边界见 `research/REVIEW-TRACKER.md`。
