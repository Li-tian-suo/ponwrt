# 代码审查追踪

本表以固定 commit 和实际源码为依据。允许状态：`OPEN`、`CONFIRMED`、`FIXED`、`BUILD_PASS`、`RUNTIME_PASS`、`NOT_APPLICABLE`。`BUILD_PASS` 只表示编译成功，`RUNTIME_PASS` 只表示有对应实机证据。

## 当前审查基线

- 第一轮独立审查 commit：`1961402a7c6ac4602853012fab7467ce2d31b794`
- RX07 构建继续使用固定补丁集，本轮新发现不混入正在构建的镜像。
- mt76 展开快照已用固定上游归档和完整补丁集重建。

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
| K04 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |
| K05 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |
| K06 | 待定 | 待后续审查 | 尚未建立独立证据。 | OPEN |

## mt76

| 编号 | 优先级 | 状态 | 当前结论 |
| --- | --- | --- | --- |
| MT76-137-138 | P1 | OPEN | RX07 的 137/138 仍使用 `is_mt7916()` 识别 Clanker 特性，下一候选应改用 Airoha NPU 的独立 Clanker 能力判断，不混入 RX07 构建。 |
| M01-M08 | 待定 | OPEN | 原始编号的完整审查正文尚未恢复到仓库，继续保留待审状态，不虚构文件、行号或结论。 |

## 后续修复边界

1. 优先处理 C01 的 SRAM 全区间检查及所有必要调用者失败传播。
2. 随后处理 C04 的停止、排空、消费者确认与 DMA 生命周期。
3. 核对 C07 的 Host-adapter 发布顺序，再决定持久化资源设计。
4. 为 C06 建立 mailbox 长度契约。
5. 下一 mt76 候选统一使用独立 Clanker 固件能力判断。
6. 不重复修改已完成的 C02、C03、DMA 地址域、1536 Ring 检查及冷初始化失败回收。