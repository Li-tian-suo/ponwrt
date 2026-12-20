# Enceka 跨分支技术研究 R01

日期：2026-12-08。研究基准：本库 309c3d832fc6f77ee0312e18fd4afcc66d48dad7。本轮只读源码及作者文档，不修改驱动、不构建、不刷机。文中实测均为作者记录，未独立复测；作者引用的外部工作目录和原始测试日志未全部取得。

## 1. 固定谱系与决策

| 分支 | 固定 HEAD | 相对 exp | 角色 |
|---|---|---|---|
| exp/npu-idle-cores | b65715754c1b58782f5d672073d17aadecd96d0b | 基准 | 最新 98K + CMA + AMP/RX16/DPI/audit |
| feature/qdma-cma-pool | e6e35d199ab0fe2570a67b22441750cd683a92e3 | 独有0/落后12 | exp 的祖先，不重复合并 |
| wifi/offload-fixes | 4ca939adf2175e9995372644bf4c3e1523b8f462 | 独有0/落后14 | 当前兼容性基线 |
| wifi/custom-instructions | ec0c170ff6402a6f082303eac7b6aec97bcff2d8 | 独有79/落后35 | SQM、计量、安全修复 |
| wifi/wed-ppe | 8e61c99b457c4685543429653273071ff322b62a | 独有22/落后35 | WED TX 替代路线，移除 98K RX |
| npu/rebuild | c7ffe0538f9acd4b720f15444b6fd07b339b88bd | 独有236/落后43 | CT 重建固件与原生转发 |
| pon/rebuild | c7ffe0538f9acd4b720f15444b6fd07b339b88bd | 同上 | 同一 HEAD，视为同一研究线 |

新参考不等于已验证稳定基线。保持 master 当前驱动冻结，先完成研究。已移植的共享 DTSI 保留；其余功能未合入。

## 2. exp：空闲核心与 DPI

作者 [ABI v1/v3 文档](https://github.com/Enceka/ponwrt/blob/b65715754c1b58782f5d672073d17aadecd96d0b/target/linux/airoha/hg5585f-ct/npu-aux/audit/README.md)、[PCE probe](https://github.com/Enceka/ponwrt/blob/b65715754c1b58782f5d672073d17aadecd96d0b/target/linux/airoha/hg5585f-ct/npu-aux/PCE_DPI_PROBE.md)、[用户空间包](https://github.com/Enceka/ponwrt/blob/b65715754c1b58782f5d672073d17aadecd96d0b/package/network/utils/airoha-npu-audit/README.md)。

- 999-01 保持原 98K 活跃核心入口，将 Core 4/5/6 分配给 AMP stub。默认 aux_cores_mask=0x70；payload/shm debugfs 可写，需要明确的管理权限与生命周期边界。
- 999-02 将两路 QDMA RX16 划归 NPU，Linux 不挂 page_pool/NAPI，掩蔽对应中断；默认 npu_audit_rx16=true。
- 999-03 标记 PPE FOE，复制部分包到 RX16；ARM 与 NPU Core 5 共享 SRAM 访问锁；模式0关闭 DPI，模式1常见 L7 端口，模式2绑定 L4 流（排除桥接类型）。
- Core 4 扫描 32768 个 DRAM FOE、活跃流及 GDM MIB；Core 5 采样 L7 并清 DPI；Core 6 分类/规则/评分。ABI v3 增加 OAF。事件字节并非完整流量计数；域名与风险分值不是可靠身份或恶意行为证明。QUIC Initial 解析存在单包范围与未验证标签限制。
- 作者记录 2026-12-08 HG5585F-CT ABI v1：DPI off 942.82 Mbps、mode1 943.79、mode2 942.78/941.21，ARM busy 0.64–0.69%，3500+ 环回绕、5 次启停。PON 节点、Wi-Fi RX、辅助核心当时工作；并不证明所有协议、机型或 ABI v3 稳定。
- 文档列有离线自测/模拟程序及 CLI 测试，不能把已有 ABI v1 实测外推到 v3。服务默认禁用也不等于内核默认禁用 AMP/RX16。

### R01-A 合并阻塞：共享 SRAM 锁超时

[999-03](https://github.com/Enceka/ponwrt/blob/b65715754c1b58782f5d672073d17aadecd96d0b/target/linux/airoha/patches-6.18/999-03-net-airoha-ppe-audit-dpi-mark.patch) 的 airoha_ppe_sram_npu_lock() 写 arm_want/turn 后最多轮询 500 次；即使等待耗尽仍返回 lock。调用方可能将未取得互斥视为成功，导致 ARM 与 NPU 同时访问 SRAM。源码控制流明确，实际并发损坏尚未复现。必须区分不需要锁、成功、超时；超时不得继续受保护访问，并核对 RCU/共享锁释放以及 NPU 对端协议。与本库 PPE 998-14..18 的错误传播、slot quarantine、GC 直接相关。先设计错误返回及双端协议测试，不盲目延长等待。

## 3. CMA：动态内存与回退

[998-14 upstream](https://github.com/Enceka/ponwrt/blob/b65715754c1b58782f5d672073d17aadecd96d0b/target/linux/airoha/patches-6.18/998-14-net-airoha-dynamic-cma-qdma-hfwd-pool.patch)。

- 引入可复用 80 MiB CMA pool、2048/4096/8192/16384 描述符配置；HG5585F 和 ZN515 默认改为 4096。AN7583 上游也改变静态池，但本库明确保留原验证布局。
- 80 MiB 是 reserved CMA 的范围，不等于启动后固定损失 80 MiB 普通可用内存；是否可迁移、分配成功及碎片压力需验证。
- R01-B：qdma_hfwd_desc_store() 释放旧池后，新池/原配置/最低配置三次均失败仍进入 enable_dma。必须失败关闭，并检查 DMA 是否确实 quiesced 后才能释放内存。
- R01-C：LMGR init timeout 后 setup helper 释放 DMA 池；硬件是否停止引用不明。检查 probe/remove、两路回退原子性、静态池、WRED 阈值与动态池规模、原 DMA enable 位保存及网络设备重开。暂无独立的 CMA 压力测试证据。
- 上游 998-14 与本库同编号不同内容，不能覆盖。后续保持稳定补丁编号映射，先在准备源码上进行完整顺序应用。动态 resize 可延后于首个可启动镜像。

## 4. custom：SQM 与统计

[原生 meter 测试](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/package/custom/sqm-npu/NATIVE_METERS.md)；[SQM README](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/package/custom/sqm-npu/README.md)；[构建依赖](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/package/custom/sqm-npu/Makefile)。

- 作者 RAM 内核的动态下行限速 100/200/移除/100 Mbps 对应 94.21/188.23/923.33/94.09 Mbps。上行 94.15/188.39/227.25/94.05 Mbps。纯 Wi-Fi-to-Wi-Fi 测试暂停；新内核未写 NAND。
- 100M QDMA shaper 测试无停顿；应用级 100M ingress policer P2/P4 出现 16/19 秒停顿。排队整形、policer、WRR 和通用 AQM 不可混同。WRR 上行 p95 15.47→7.64–8.14 ms 为特定工作负载结果；WED 下行仍固定 q0。
- 998-08 4K SRAM 阈值修正对 RAM 控制测试有收益；当前旧基线已有 998-13 WRED/阈值调整，不能叠加两个未经协调的 profile。
- SQM 包需要 kmod-airoha-sqm-qdma、nftables、tc-tiny、sched-core/ets 及内核 UAPI nf_sqm_ctl.h (/dev/nf_sqm)。不能单独复制 LuCI/用户空间；需要 997-01..05、meter、QoS action 与对应生命周期实现。997/998 文件名、同一 PPE 路径和现有错误处理存在冲突；先拆分依赖组。
- [997-02 客户端统计](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/target/linux/airoha/patches-6.18/997-02-netfilter-flowtable-add-aggregate-client-statistics.patch) 提供 NF_FLOW_TABLE_CLIENT_STATS 与 /proc/net/nf_flowtable_clients，合并软件快路径 IP bytes 与驱动提供的硬件统计，按需采样最短间隔3秒；依赖 [997-01 lifecycle](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/target/linux/airoha/patches-6.18/997-01-netfilter-flowtable-track-hardware-lifecycle-and-fallback.patch) 的 FLOW_CLS_STATS_AGGREGATE、stats_scope 等接口。硬件侧真实字节来源仍需核对。不能等同 NET_AIROHA_FLOW_STATS，也不能把 audit 样本或 GDM 全端口 MIB 当每客户端完整流量。
- [952 TRNG](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/target/linux/airoha/patches-6.18/952-hwrng-airoha-reject-failed-continuous-health-tests.patch) 拒绝持续健康测试失败样本；[953 EIP93 AEAD](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/target/linux/airoha/patches-6.18/953-crypto-eip93-verify-the-aead-icv-on-decrypt.patch) 修正解密 ICV 验证，作者报告 AF_ALG 正常向量与篡改标签/密文/AAD 的负向测试。这两项独立于 Wi-Fi 数据路径，建议优先核对本库是否已有等效修复、源版本及实际 API，再单独引入。
- [RX stall 文档](https://github.com/Enceka/ponwrt/blob/ec0c170ff6402a6f082303eac7b6aec97bcff2d8/target/linux/airoha/hg5585f-ct/tests/npu_rx_stall.md) 记载单客户端 939.94 Mbps/5.35% CPU、FIN guarded RAM 测试 0.211–0.376 秒恢复，也保留一次600秒测试中某连接停止的失败。不可把单客户端结果解释为双客户端稳定性。

## 5. rebuild：独立 ABI 与 GPON

[PON_FULL](https://github.com/Enceka/ponwrt/blob/c7ffe0538f9acd4b720f15444b6fd07b339b88bd/package/firmware/hg5585f-ct-npu-firmware/PON_FULL.md)、[FULL_TEST](https://github.com/Enceka/ponwrt/blob/c7ffe0538f9acd4b720f15444b6fd07b339b88bd/target/linux/airoha/hg5585f-ct/FULL_TEST.md)。

- 独立重建固件和 CT WED 路径；固件有不同安装名、ABI、DT profile 和独占 Bank0 事务。绝非 stock 98K 的小补丁。
- 2026-11-28 作者 RAM 测试是 GDM2 loopback、double NAT、LAN1、单选 GPON IPv4 UDP candidate；40次样本保持 BND、删除后 CPU 回退、20秒 idle 后 relearn。不能认定为真实光线路全业务通过。
- PON/WLAN 共享 Bank0、自动选择、多业务共存尚未完成。当前只覆盖 GPON IPv4 下行选定 session，EPON/XG-PON/上行/IPv6 不在该测试范围；ct_pon_qualified 仍 false。
- 代码值得研究其 flowtable teardown、generation/ownership 与失败清理；不替换 stock 98K、Naoki66 PON 用户空间或 AN7583 专用固件。

## 6. 兼容矩阵（候选，不代表实测通过）

| 功能 | HG5585F CT | HG5585F CU/ZN515 | HG5380A/HG5580A |
|---|---|---|---|
| 现有 98K/WED | 当前主线 | 当前主线 | 不采用 |
| 共享 DTSI | 已引入 | 已引入 | 不适用 |
| CMA | 需回退验证 | 需内存/FIT验证 | 保留静态池 |
| AMP/RX16/DPI | ABI v1作者实测；v3待验证 | 上游纳入包，不等于实测 | 不引入 |
| QDMA/SQM | RAM证据 | 需端口/队列映射验证 | 独立评估，不默认启用 |
| client stats | 需核实统计源 | 同左 | 不承诺硬件统计 |
| rebuild PON | 仅研究 | 不直接移植 | 不直接移植 |

## 7. R02 研究任务（禁止提前合并）

1. 核查 952/953 在本库与 Linux 6.18.60 的实际状态，独立列出可采信安全修复。
2. 核查 custom 的聚合统计到底如何取得 AN7581 CPU-init PPE 字节数；分清 GDM、flowtable、per-flow DMA、DPI sample。绘制 997-01..05 依赖边界，验证是否可仅引入 accounting 子集。
3. 对 exp 的 CMA 和 DPI 失败路径设计最小改动与验收条件，追踪作者后续修正，不先提交实验补丁。
4. 对现有 17 个增量补丁逐项制作保留/重做/上游替代矩阵；比较相同源码上下文与行为，而非只看编号。
5. 形成最终合并顺序与可选功能开关，研究完成后征求是否恢复代码合并。现阶段不编译、不刷机，不写 EEPROM/factory、校准数据或试错寄存器。

结论：建议单一 98K 主线 + 可选 CMA/AMP/audit 与独立 SQM 功能组，保留另一条已验证 AN7583 专用路径。PON rebuild 与 WED-only 路线只用于对照研究。此结论不表示完整补丁链通过或已具备发布条件。

## 8. R02 第一批源码审查（2026-12-08）

研究冻结期。读取固定上游 999-01/02 与 custom 952/953 原始补丁；未修改驱动。

- R02-A：999-01 默认 aux_cores_mask=0x70，仅凭 mt7916_rx_only、物理地址及长度判断；不足以识别实际 firmware ABI。999-02 默认 npu_audit_rx16=true，缺 Core 5 服务就绪判断，两路 QDMA 独立回退可能导致所有权不一致。要求显式 opt-in、固件身份、Core 5 服务就绪及双路一致回退；保留 Linux RX 为默认。
- R02-B：952 在 RAW_DATA_VALID 与连续健康失败同时出现时优先返回 -EIO，方向合理；需核查实际源码、非阻塞 read 语义及等效补丁。
- R02-C：953 增加恒定时间 ICV 比较和双向 DMA 映射，但直接修改每 transform 共享 SA 方向位，需核对异步加解密并发覆盖，以及原地解密、截断 tag、CTR state、DMA 同步、各算法路径。
- master 两个同名 952/953 路径均返回 404，仅证明该路径不存在；未证明没有等效修复。未取得准备后的 Linux 6.18.60 全源码，不能确认补丁适用性。

下一步：核对实际 EIP93/TRNG 源码及其他补丁，再分析 custom 997 accounting 依赖。无驱动合并、编译或实机操作。

## 9. R02 第二批：997 accounting 拆分（2026-12-08）

固定 custom HEAD ec0c170ff6402a6f082303eac7b6aec97bcff2d8，读取 997-01..05 全部补丁内容，按新增接口及文件检查依赖。997-01 引入 flow_stats_scope、FLOW_CLS_STATS_AGGREGATE、硬件生命周期/回退及 GC 采样；997-02 新增 NF_FLOW_TABLE_CLIENT_STATS（依赖 NF_FLOW_TABLE/PROC_FS，选择 NF_FLOW_TABLE_PROCFS）与 nf_flow_table_clients.c；997-03 conntrack admission quota；997-04 SQM 学习与 QoS；997-05 /dev/nf_sqm，仅在 SQM 配置下编译。候选最小组为 01+02，不含 03..05，但尚未重放完整补丁链。02 本身已有硬件 slot 配额逻辑，不能宣称纯只读统计，需要核对默认值和行为。

统计链：软件快路径调用 nf_flow_clients_account；硬件聚合由驱动通过 scope.account 回调上报，最终 atomic64_add 至源上传/目的下载；聚合请求遍历 flow_block callbacks 检查 aggregate_stats_supported，另有逐流强制 STATS/GC 路径。997-01/02 是统计消费者与生命周期层，不提供 AN7581 硬件计数器实现；不能证明 98K CPU-init 能返回真实字节。记录 MAC 与 IP 是父子统计视图，不可叠加作为总流量；输出包含 total_upload/download_bytes、速率、连接数、部分硬件连接等，不等于全路由流量或仅凭 hw_connections 证明字节准确。

移植验收：固定内核版本、重放 01+02 与现有补丁，核对驱动 FLOW_CLS_STATS/AGGREGATE 生产端、字节单位/计数器宽度/回绕/清零、最终销毁采样与 SW/HW 切换防重计、netns 生命周期。若无真实硬件计数源则明确标为不支持，禁止用 DPI 样本、端口 MIB 或零值冒充。软件与硬件分别验证双向已知流量、短流、回退及多客户端；不把该组默认加入稳定镜像。下一步核对现有 PPE stats 回调及 CPU-init 计数限制，再决定是否独立移植。仅文档，无驱动、编译、实机操作。

## 10. R02 第三批：PPE 统计生产端限制（2026-12-08）

直接核对 master 的 991-net-airoha-ppe-direct-cpu-programming-for-AN7581.patch：airoha_ppe_use_cpu_init 对 AN7581 返回 true；airoha_ppe_get_num_stats_entries 在 Kconfig 关闭、AN7583 或 CPU-init 时返回 -EOPNOTSUPP。CPU-init 的 airoha_ppe_offload_setup 直接 hw_init、发布 hw_initialized 并返回，绕过后续 NPU setup 与 airoha_ppe_foe_flow_stats_reset。commit_entry 仅在非 RX WLAN 且 npu 存在时调用 stats_update；不能推断 WLAN 路径自动纳入计数。本库 AN7581/AN7583 config 均关闭 NET_AIROHA_FLOW_STATS；custom 固定 ec0c170f 的 AN7581 config 同样关闭该选项但开启 NF_FLOW_TABLE_CLIENT_STATS。故 997-01/02 无法直接修复原生统计初始化限制。

不能仅删除 EOPNOTSUPP 或把 CPU-init 路径强制接回 NPU setup：需先确认 98K/Clanker 固件 ABI、真实计数生产端、DMA 所有权/大小及 reset 顺序；区分 CPU-init PPE 和 WLAN RX NPU，不能假设相同计数路径。未取得准备后内核 airoha_ppe.c 的完整 FLOW_CLS_STATS 回调，GitHub 默认分支代码搜索无结果且 files-6.18 对应目录 404；尚未证实不存在其他统计机制。后续应从固定 Linux 源码及完整补丁链复原回调，检查硬件统计增量与 teardown；没有真实数据时保持 unsupported，禁止寄存器试错或强开配置。V09 仍未关闭。仅研究文档，无驱动修改、编译或刷机。

## 11. R02 第四批：原生统计 ABI 与转发副作用（2026-12-08）

读取 gregkh/linux v6.18.60 的 drivers/net/ethernet/airoha/airoha_ppe.c（blob 8defd194568f259e4bf9eca8119e87ebeedd311b）及 airoha_npu.c。原生 FLOW_CLS_STATS -> airoha_ppe_flow_offload_stats -> airoha_ppe_foe_entry_get_stats：以 cookie 查表、更新 lastused；hash 有效时将 coherent foe_stats 高32位与 NPU MMIO stats 低32位拼合，再减去缓存累计值。getter 是 void，unsupported 时直接返回，调用方零初始化后仍可返回成功，故成功不代表字节有效；如有效计数变为零，还需防止无符号差值下溢。此为基础源码控制流，未完整重放所有补丁。

原生统计不是纯观察：airoha_ppe_foe_flow_stats_update 会重置计数并保存原始目的队列/端口等元数据，再把 FOE PSE_PORT 改为 6、NBQ 改为 5/6，由 NPU 参与转发；CDM4 被排除。991 CPU-init 路径绕过 NPU PPE setup 和 stats reset，且非 WLAN RX 才调用 stats_update。结合本库既有 PSE 端口约束，直接开启统计可能改变转发路径，不能视作无副作用开关。

NPU stats setup 通过 NPU_FUNC_PPE / PPE_FUNC_SET_WAIT_FLOW_STATS_SETUP mailbox 传入 host coherent DMA 地址，固件返回 npu_stats_addr 后 ioremap；计数表分配依赖 get_total_num_stats_entries。没有 98K/Clanker 对该命令及转发 ABI 的支持证据，禁止试发命令或猜地址。994 与 998-03/04 的已读差异未提供该统计 ABI 的替代实现，但尚未穷尽补丁链。建议稳定路径保持现状，独立研究无重定向的计数源；若无来源，统计能力明确标为 unavailable，避免影响 lastused 刷新。验收必须覆盖计数清零、回绕、流项复用、拆除、双向流及软件回退。V09 未关闭。仅文档，无驱动修改、编译或刷机。

## 12. R02 第五批：空闲核心统计边界（2026-12-08）

固定 exp b657157，读取 npu-aux/audit README、npu_audit.c、npu_audit_abi.h。Core 4 分批扫描 256 个 FOE、总计 32768 个，统计绑定状态/协议及私网 IPv4 源地址连接活动；没有逐流完整字节计数。Core 5 RX16 DPI 样本达到默认8包或识别成功即尝试清除 DPI 标记，事件还受 emitted 标志、环溢出及分片限制。Core 6 oaf_count 仅累加 event->pkt_len；类别/应用计数为样本，IPv4 Sankey edge 按源 IP 归类且 bytes_lo 饱和于 UINT32_MAX。不得作为真实客户端总流量。

Core 4 sample_gdm_mib 每200ms读取四个 GDM 的32位寄存器值写入共享 ABI。master 已含 192-v7.2-net-airoha-fix-MIB-stats-collection-to-be-lossless.patch：Linux 对 OK packet/byte 使用高低32位组合，对32位错误等计数使用差值，取消每次读后清零；GDM3/4 多设备还涉及 MIB 选择和 port->stats_lock。NPU 直接读取固定地址不参与该锁，需核对具体寄存器语义、共享端口选择、高低位、回绕与 FE reset；不能把 NPU 单次32位读当64位端口总量。优先复用 Linux 已有 ndo_get_stats64 路径做端口监控，避免双端独立采样/改变 MIB 选择。仍需验证实际端口覆盖与 PON/WLAN 路径，不能累加经过多个端口的同一流量。

结论：AMP/audit 可作独立诊断功能，不是 997 硬件 accounting 生产端；不为统计强制开启 RX16 全量复制或原生 NPU 重定向。后续检查 192/310-12 兼容、Linux 统计出口及有依据的原厂逐流计数机制。V09 未关闭。无驱动变更、构建或实机操作。

## 13. R03：NPU 多核利用率与 Profiler 设计（2026-12-08）

固定 exp b657157，核对 npu_aux_stub.S、npu_aux.h、999-01、audit/npu_audit.c。Core0..3/7 保留 stock 入口，除 Linux mailbox 默认 core0 外，各自职责和实际忙闲未确认。Core4..6 固定任务分配；stub IDLE 以 mcycle 忙等 880000 cycles 再查命令，不是真正休眠；slot mcycle/heartbeat 在 stub 中更新，不能当 payload 实时利用率。Core4 无固定全表扫描间隔；Core5 每路最多32个描述符并同步解析；Core6 OAF 每轮16事件，但规则/告警遍历另有循环。优先量化后优化。

P0 Profiler: stock 仅使用已有 REG_PC_DBG/BOOT_BASE 的只读观测，不启用 AMP、不改启动入口。PC 直方图、相邻样本变化、采样实际间隔和失败率只表述为观测指标，不称 busy%。辅助核心另设计版本化遥测：work/poll/wait/other 周期增量、处理任务数、队列高水位/溢出、锁等待和错误、心跳及 reset generation；单写者、序列一致性、32位回绕处理，未知计数标 unavailable。分阶段离线分析、空闲及最小触发流验证；不承诺未测性能。

P1 优化 Core4 自适应扫描间隔；Core5 保留单一 RX16 所有者，必要时复制有界样本至独立队列交 Core4/6 解析，不跨核持有已回收 DMA buffer；Core6 分类/规则合并及任务预算，优先确保 drain/stop 与失败隔离。按队列延迟、丢样、单位工作周期、ARM CPU 和转发稳定性评估，不以满载为目标。不启用全量复制、不接管其他 stock core、不写寄存器试错。现阶段仍研究冻结，未实现驱动/固件或运行测试。
