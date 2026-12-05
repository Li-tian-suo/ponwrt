# 代码审查追踪

本表以固定 commit 和实际源码为依据。允许状态：`OPEN`、`CONFIRMED`、`FIXED`、`BUILD_PASS`、`RUNTIME_PASS`、`NOT_APPLICABLE`。`BUILD_PASS` 只表示编译成功，`RUNTIME_PASS` 只表示有对应实机证据。

## 当前审查基线

- 第一轮独立审查 commit：`1961402a7c6ac4602853012fab7467ce2d31b794`
- 第二轮独立审查 commit：`0a91b942c5efc080739a6907eb0aaaa2958c15c4`
- RX08-A 当前云端基线：`9e38dc3f356047fba05e4082f1c13a8845a4b006`
- RX08-A 仅处理 M09 的 MT7916D 双 PCIe port/BAR 映射。
- 源码快照固定为 `research/source-snapshots/rx08-a/`，包含实际展开的 mt76 构建源码。

## 源码同步

| 编号 | 优先级 | 状态 | 证据 | 处理 |
| --- | --- | --- | --- | --- |
| SYNC-01 | P0 | FIXED | 旧 mt7915 快照的 `npu.c`、`dma.c`、`pci.c`、`mmio.c`、`mt7915.h` 与上游原文件一致，未反映补丁结果。 | 使用固定归档和完整 mt76 补丁集重建；五个文件均确认与上游不同，并记录 `SHA256SUMS`。 |

## ClankerNPU

| 编号 | 优先级 | 源码位置 | 缺陷证据 | 修复方案 | 状态 |
| --- | --- | --- | --- | --- | --- |
| C01 | P0 | `npu_sram.c:56,85,95-100,236-247` | 满容量判断错误地用 `&&` 合并空间耗尽与表项耗尽；只检查对齐后的起始地址；写入新 offset 前未确认整个区间和表项索引仍在范围内。包装函数把 `SRAM_ERROR_ADDR` 转成 `0`，多个调用者仍直接使用或位掩码该返回值。 | 分别检查表项容量和字节区间，按 32 位加法边界计算末地址；失败返回可区分错误并逐个修复必要调用者。 | CONFIRMED |
| C02 | P0 | `npu_wifi_rx.c:777-782,861-868` | Pipeline 生产发布屏障及消费者释放顺序已修正。 | 保留现有实现，不重复修改。 | FIXED |
| C03 | P0 | `npu_wifi_rx.c:925-938` | 双频共享 Pipeline 已移到任一 Radio RX Ring 启动之前的全局初始化。 | 保留现有实现，不重复修改。 | FIXED |
| C04 | P0 | `npu_wifi_kite.c:259-263` | `wifi_mail_set_init_done()` 仍只返回 `1`，没有停止队列、排空消费者、确认 DMA 静止或记录恢复状态。 | 实现明确停止与完成确认协议，并核对宿主复位顺序。 | CONFIRMED |
| C05 | P1 | Host-adapter 地址缓存及生命周期 | 地址缓存、重复 probe、异常退出和 mt7915e 重载之间的持久化与释放契约尚未完成审计。 | 明确资源所有者、缓存失效条件、停止确认后的释放顺序和失败回滚。 | OPEN |
| C06 | P0 | `npu_mbox.c:47-74` | dispatcher 读取队列长度并原样传给 handler，未按命令校验最小或精确消息长度。 | 建立每类命令的长度契约，在调用 handler 前验证并记录失败元数据。 | CONFIRMED |
| C07 | P1 | `npu_hostadpt.c:67-89` | `bridge_dma_copy()` 后依次写入元数据和 ready 字，但没有显式发布屏障；`volatile` 不能单独证明 DMA 完成和跨核可见顺序。 | 核对 DMA 完成语义、RV32 内存顺序及 ARM 宿主读取屏障，必要时增加正确的 DMA/内存屏障。 | CONFIRMED |

## Airoha 内核与 RX07

| 编号 | 优先级 | 源码位置 | 证据与处理 | 状态 |
| --- | --- | --- | --- | --- |
| K01 | P0 | `997-net-airoha-npu-clanker-kite-mailbox-abi.patch` | 已增加 `airoha_npu_is_clanker_kite()` 和 Clanker DTS 属性，门控命令 31-33、GET 10 及不需要的 TX 内存初始化，保留必要 PKT、BA 和 CPU 转发命令。 | FIXED |
| K02 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |
| K03 | P1 | 997 补丁 | 已增加 mailbox slot、type、cmd、ifindex、len、CTRL3、status 和 errno 的精简失败日志。 | FIXED |
| K04 | P1 | BA 内存与 BA 生命周期 | DTS 的 BA 预留区、动态 BA 池和 STA 生命周期之间的所有权尚未闭合，不能在缺少停止确认时释放或复用。 | CONFIRMED |
| K05 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |
| K06 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |

## mt76

| 编号 | 优先级 | 源码位置 | 缺陷证据 | 修复方案 | 状态 |
| --- | --- | --- | --- | --- | --- |
| MT76-137-138 | P1 | 137/138 补丁 | RX07 的 137/138 仍使用 `is_mt7916()` 识别 Clanker 特性。 | 下一 mt76 候选改用 Airoha NPU 的独立 Clanker 固件能力判断，不混入 RX07 构建。 | CONFIRMED |
| M01 | P0 | RX07 mailbox ABI | 已修复 Clanker 命令 30 语义冲突及 MT7916 DRIVER_MODEL 索引。 | 保留 RX06/RX07 实现。 | FIXED |
| M02 | P0 | `mt7915/npu.c:685-757` | `mt7915_npu_start()` 逐条检查并发布，`priv->published = true` 在下一轮循环才设置，部分发布后失败可能留下活动 Ring。 | 拆为完整校验、全部初始化、精确记录每条 Ring 发布状态，并在消费者启动确认后再开放数据路径。 | CONFIRMED |
| M03 | P1 | NPU RX 安全元数据来源 | 尚未证明宿主解析的安全相关元数据全部来自可信固件状态，且不受旧描述符或部分更新影响。 | 逐字段追踪生产者和消费者，建立来源、初始化和失效规则。 | CONFIRMED |
| M04 | P0 | `npu_wifi_init.c` 的 `SET_DESC` 路径 | `SET_DESC` 已设置 `rxd_*_init_done`，Clanker 消费者可能早于宿主 start 运行；`NPU_INIT_DONE` 仍为空操作。 | 将描述符初始化与消费者启动拆成明确阶段，并实现可确认的 INIT_DONE 协议。 | CONFIRMED |
| M05 | P1 | WCID 与 BA 契约 | 不能仅把 WCID 上限 150 改为 300，必须核对全局/局部 WCID、频段和 8 位 mailbox 编码。 | 建立 WCID 编码、范围、频段和 BA 会话契约后再修改上限。 | CONFIRMED |
| M06 | P0 | `mt7915/npu.c:145-195`、`npu_hostadpt.c:63-93` | 固件 Word1 高位写入六位 `fwd_type`，宿主却按 `MT7915_NPU_RX_PART/PARTS` 解释分段号与总分段数。 | 建立完整 24 字节 Host-adapter 描述符 ABI 表，核对普通帧、分段帧、LAST、长度和转发元数据。 | CONFIRMED |
| M07 | P1 | BA/STA 生命周期 | STA 删除、重连和 BA 会话重建时，共享 BA 状态及内存生命周期尚未完成审计。 | 与 K04 合并核对资源所有权和停止确认。 | CONFIRMED |
| M08 | P0 | Clanker mailbox ABI 修复 | RX07 公共 NPU 驱动已按固件能力门控越界命令，并保留必要命令。 | 保留 RX07 实现。 | FIXED |
| M09 | P0 | `mt7915/npu.c:403-449,630-682`、`npu_wifi_init.c:322-389`；`139-mt76-mt7915-clanker-dual-pcie.patch` | 宿主只支持 PCIe port 0/1，且两频段都使用主设备 BAR0；Clanker 固件支持 port 0/1/2/3 双窗口映射。 | 已使用独立 Clanker 能力判断实现 port 2/3，并让 Band1 使用 HIF2 BAR0；保留 32 位溢出检查和 1536 项 Ring。模块与 APK 已编译，实机 port/BAR 日志与双频关联仍待验证。 | BUILD_PASS |

## 阶段划分

1. RX07：完成 mailbox ABI 和双频初始化。当前 5 GHz 关联故障已收敛到 MT7916D 双 PCIe 映射。
2. RX08-A：完成 M09 的 port 2/3 与 Band1 HIF2 BAR0 修复，当前为 `BUILD_PASS`。
3. RX08-B：只有 RX08-A 实机证明 PCIe 映射已生效但 5 GHz 仍失败时，再处理 Host Adapter 生命周期或描述符 ABI。
4. RX09：处理 C01 SRAM 全区间检查及失败传播。
5. RX10：处理 M02、M06、M04/C04 的 DMA 生命周期、描述符 ABI、消费者启动与停止协议。
6. RX11：处理 M05、M03、M07、K04 的 WCID、安全元数据、BA/STA 生命周期。
7. RX12：处理 PPE、QDMA、WRED 及联合转发优化。

## 后续修复边界

1. 先执行 RX08-A 实机验收，确认 port 3、Band1 HIF2 BAR0 和双频关联。
2. 若 PCIe 映射成立但连接仍失败，再处理 Host Adapter 生命周期及 M06 描述符 ABI。
3. 随后处理 C01 的 SRAM 全区间检查及所有必要调用者失败传播。
4. 再处理 C04 的停止、排空、消费者确认与 DMA 生命周期。
3. 核对 C07 的 Host-adapter 发布顺序，再决定持久化资源设计。
4. 为 C06 建立 mailbox 长度契约。
5. 下一 mt76 候选统一使用独立 Clanker 固件能力判断。
6. 不重复修改已完成的 C02、C03、DMA 地址域、1536 Ring 检查及冷初始化失败回收。
7. 所有编译通过只记为 `BUILD_PASS`，必须有对应实机证据后才能记为 `RUNTIME_PASS`。