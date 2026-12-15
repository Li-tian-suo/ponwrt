# BUGFIX LOG / 修复与接续工作日志

## 2026-12-12 — replay target and verification entry point

Confirmed fresh `master` checkout at `eb5ee32981`. The repository contains candidate patches 150–159 under `tools/ser-review`, but no expanded, pinned mt76/mac80211 source trees are present for an honest full replay. Added `tools/ser-review/replay-candidates.ps1`, which performs ordered `patch --dry-run` checks against a caller-supplied source root, and `docs/DEVELOPMENT_TARGETS.md` to track replay, dependency, recovery, profiler, and board targets. No compile, flash, or hardware result is claimed. The replay target remains open until exact source commit IDs are supplied and the script passes.

更新：2026-12-08。此文件是接续工作的唯一入口；具体代码审计细节见 [docs/enceka-mt7916-lifecycle-audit.md](docs/enceka-mt7916-lifecycle-audit.md)，AN7583 固件来源见 [docs/fiberhome-an7583-npu.md](docs/fiberhome-an7583-npu.md)。

## 0. 2026-12-08 上游参考路线调整（优先于旧接续计划）

用户指定 Enceka/ponwrt 的 `exp/npu-idle-cores` 为新的首选参考。固定参考 HEAD `b65715754c1b58782f5d672073d17aadecd96d0b`（2026-12-08 05:56:40 UTC）；旧基线 4ca939ad 是其祖先（落后 14 个提交，非错误/无关架构）。当前本库已选择性同步共享 MT7916 DTSI；CMA 与 AMP/RX16/DPI/auditor 尚未合并，不可将参考变更写成完整同步。

| 分支 | HEAD | 相对 exp | 策略 |
|---|---|---|---|
| exp/npu-idle-cores | b657157 | 基准 | 优先参考，新增功能需独立验证 |
| feature/qdma-cma-pool | e6e35d1 | 落后 12，独有 0 | 已包含于 exp，不重复合并 |
| wifi/offload-fixes | 4ca939a | 落后 14，独有 0 | 当前代码基线/回退参考 |
| wifi/custom-instructions | ec0c170 | 独有 79，落后 35 | SQM/计量/安全修复逐项评估 |
| wifi/wed-ppe | 8e61c99 | 独有 22，落后 35 | WED TX 替代路线；明确移除 MT7916 NPU RX，不整合 |
| npu/rebuild | c7ffe05 | 独有 236，落后 43 | 重建固件、GPON 生命周期独立研究，不整体合并 |
| pon/rebuild | c7ffe05 | 同 npu/rebuild | 同一 HEAD，无需重复评估 |

优先新增任务 U01：比较并选择性引入 exp 的共享 DTSI、CMA QDMA 池（2fb1474/e6e35d1），特别检查 AN7583 静态保留内存兼容、现有 998-14 编号碰撞。U02：将 999-01 AMP、999-02 独占 RX16、999-03 DPI 和用户空间 auditor/ABI v3 作为一组评估；aux_cores_mask 默认 0x70、npu_audit_rx16 默认 true，即使用户空间服务默认 disabled，内核行为也已改变。先验证关闭路径与正常加速，不在稳定版默认打开实验特性。U03：核对 17 个本地/外来增量补丁与新基线交互，特别是 PPE SRAM 访问、CMA、reset、Mailbox；不因 exp 更新而丢弃既有修复。U04：custom-instructions 的 SQM/流量计量及独立安全修复可作为后续参考；流量审计采样不等价于全流量硬件 Flow Stats。重建分支依赖不同 ABI/固件及 CT WED 专用路径，不能覆盖 98K 或 AN7583 验证方案。

当前仅完成分支谱系、提交清单、README 与关键补丁头部审查，尚未完整应用、编译或实测新分支。先完成 U01–U03 的兼容性评估再进入旧计划 V01–V04。保留用户约束及 PON/UBI/Full 工作流。此次不合并代码、不重置 master、不触发编译。

## 1. 当前交接状态

- 分支：master；本日志之前的代码快照：`ede2a7a9cf06fabf7322d9265d880d5e0585fd35`。后续接续必须先读取实际 HEAD，不把此快照当作永远最新。
- 14 轮自主修复 + 1 轮 czghzh 选择性集成（两个提交）；17 个新增增量补丁：mt76 142–149 共 8 个、Airoha 997 和 998-14 至 998-19 共 7 个、Fullcone 011/012 共 2 个。不包含 AN7583 板级补丁及原始 Enceka 补丁。
- 当前状态：**已提交 / 局部静态验证；完整补丁链、实际 Kconfig、完整编译、实机均未验证**。此前上下文重放与格式检查不等同于 git apply --check 全树通过，也不代表 bug 已经彻底修复。
- 当前阶段：冻结非必要改动；先完成 P0 编译前检查，再按用户授权统一编译。不要每修一项就启动一次云编译。
- 原始基线：Enceka `4ca939adf2175e9995372644bf4c3e1523b8f462`；mt76 `21c0868e12ee8a40705c83cae12d189aafad6a18`。
- PON：Naoki66/OpenWrt_ONU_CONFIG `3cb13560459f1d51136dac662baa1f399028b2b4`，合并提交 `ecc19c9d`。保留空 LOID 处理，不改为 czghzh PON feed。
- AN7583 HG5380A/HG5580A 共用 UBI，原验证专用 NPU 固件来源 Li-tian-suo/ponwrt-hg5380a `a30d87806331d8a923ec291d0666c91770ded066`；移植 `0ee4b713`，独立构建 `4f13d7eb`，PON drivers pin `47ad31349807099cf84c8ca9fb1a3f10120ef9ee`。
- czghzh 来源 `63e46786d4955c2bcdb039b0165aa6b5c673bd51`。只移植 SER/WED/Fullcone；未整体 merge，未合入 WRED 参数、SMP 调度、内存布局或第三方 APK 源。

## 2. 历史记录（所有项均为已提交，未编译/实测）

| 轮次 | 提交 | 补丁/范围 | 内容 | 静态证据与限制 |
|---|---|---|---|---|
| 01 | [92bd750](https://github.com/Li-tian-suo/ponwrt/commit/92bd7507917bb23114900af2cca0aa9ffa533c4e) | 142 | NPU stop 失败隔离、AP 启动状态、重复 WED reset | c5f62e1 修正重叠 hunk；保留队列策略仍需复核 |
| 02 | [d8c62ae](https://github.com/Li-tian-suo/ponwrt/commit/d8c62ae38cd16a93ab78408873ae7b2eb0ccc8ff) | 997（Mailbox） | 98K Mailbox 超时后拒绝复用共享请求区 | 不保证硬件流表停止；重启恢复 |
| 03 | [1978e3c](https://github.com/Li-tian-suo/ponwrt/commit/1978e3c2945f8dab4fce44060e253998454605dd) | 998-14 | PPE 解绑失败保留所有权；NF 写入失败传播 | 相关上下文检查 |
| 04 | [49c05dd](https://github.com/Li-tian-suo/ponwrt/commit/49c05dd1b93e03a3ee63e9577a4709c696a7040b) | 143 | RX BA 分配、BA 停止、STA 下行状态清理 | 硬件 STA 残留未验证 |
| 05 | [b62637a](https://github.com/Li-tian-suo/ponwrt/commit/b62637a4f734d7f8266a860dc22929a588ac3932) | 144 | 98K DMA 恢复失败隔离、TX BA 提交顺序 | NAPI/IRQ/TX worker 恢复与卸载需验证 |
| 06 | [d060f57](https://github.com/Li-tian-suo/ponwrt/commit/d060f575494c0e9f7df807d6f68da4da5bbeeee5) | 145、998-15 | MCU reset 握手超时、无效 reset 请求、PPE GC closing | 12 处前置上下文及 5 个新 hunk 格式检查 |
| 07 | [a602572](https://github.com/Li-tian-suo/ponwrt/commit/a6025724fd026438e43500c2daa81bfca0d4a625) | 146、998-16 | WED 迟到 completion 隔离、重复 close、UDP 统计 | 16 处前置上下文及 5 个新 hunk 格式检查 |
| 08 | [2532717](https://github.com/Li-tian-suo/ponwrt/commit/25327174e99d0bccf2d9f123b0873c3c40923daf) | 998-17 | NF 异常槽位 UNCERTAIN、UDP GC 计数 | 5 个 hunk 格式检查；隔离不等于硬件停止转发 |
| 09 | [c8e2cfd](https://github.com/Li-tian-suo/ponwrt/commit/c8e2cfdbefdb6d9e52ce4a9f06785bf1ed156548) | 998-18 | VLAN metadata 拒绝、GC 逐桶持锁 | 4 个 hunk 格式检查；性能未实测 |
| 10 | [feeeddd](https://github.com/Li-tian-suo/ponwrt/commit/feeedddd1938641847a551e0ceecef1443aa6979) | 147 | 98K host adapter ring 初始化与 regmap 错误传播 | npu.c/dma.c 77 处前置上下文；3 个新 hunk 格式检查 |
| 11 | [af3b671](https://github.com/Li-tian-suo/ponwrt/commit/af3b671b82508edc107cb20833247b3d54207d65) | 148 | NPU 早期清理、HIF2 引用及链表锁 | 72 处前置上下文；3 个新 hunk 格式检查 |
| 12 | [c2c7154](https://github.com/Li-tian-suo/ponwrt/commit/c2c715408a42692b7f2f8fdfe9ba311535580a02) | AN7583 板级/CI | 固定 PON 驱动版本、BDBOB 完整型号及 0x780 长度检查 | 固定驱动两处 BDBOB 上下文重放 |
| 13 | [2ed6e8c](https://github.com/Li-tian-suo/ponwrt/commit/2ed6e8cce9e09c977eb20f4516c466652119ab91) | UBI/CI | 检查实际 UBI 卷名、FIP 大小、Full manifest | 文件内容复核；未运行升级 |
| 14 | [0cb1aab](https://github.com/Li-tian-suo/ponwrt/commit/0cb1aabc348a37db2ce466540e84d2d1bfdd23a3) | Full CI | MT7916 固件和驱动显式选择，3 项 guard 检查 | 配置文本核对；未实际 defconfig |
| 15A | [4774412](https://github.com/Li-tian-suo/ponwrt/commit/47744124ba094041a8b1ae1044e21b6ee2c114cd) | Fullcone 011/012 | 移植 czghzh 端口范围与锁卡死修复 | 36/36 源码上下文重放；未编译 |
| 15B | [ede2a7a](https://github.com/Li-tian-suo/ponwrt/commit/ede2a7a9cf06fabf7322d9265d880d5e0585fd35) | 149、998-19 | 适配 czghzh SER 与 WED/WDMA 恢复 | 24 个前置 mt76 hunk、7 个 WED hunk 重放；4 个适配 hunk 格式检查 |

第一轮后续格式修正：[c5f62e1](https://github.com/Li-tian-suo/ponwrt/commit/c5f62e10b175e573b67d9d0889f49d5ace654a90)。历史记录不覆盖实际测试证据，后续失败应追加结果及对应修正提交。

## 3. 未关闭事项与优先级

| ID | 优先级 | 事项 | 关闭条件 |
|---|---|---|---|
| V01 | P0 | 完整 mt76、mac80211、Airoha kernel、Fullcone 补丁链 | 固定实际 kernel/mt76 源码版本，全链顺序应用成功，不依赖 fuzz；记录命令、失败位置和日志 |
| V02 | P0 | Kconfig / feeds / 构建依赖 | AN7581 三机型及 AN7583 独立 profile 的实际 defconfig、选包及 guard 核验，检查重复/冲突/缺失包；核对 manifest 格式 |
| V03 | P0 | 142/144/145/146/147/148/149 交互 | 复核 legacy published queue retain 条件，部分初始化失败、NAPI disable/enable 对称、IRQ/worker 停止与启动、SER MCU reload 后启动失败、重复 WED reset；仅修有确证的回归 |
| V04 | P0 | PPE/Fullcone 补丁交互 | 完整源码检查 NF 所有权及 generation、L2 子流释放、GC 生命周期、NAT tuple 销毁与锁；确认新增 API、结构字段和宏存在 |
| V05 | P0-刷机前 | UBI/FIT/U-Boot 兼容 | AN7583 当前 0x8a000000 尚未启动验证，旧 0x88000000 与当前 QDMA reserve 重叠；核对解压大小、U-Boot 地址、分区和恢复镜像；不盲目改地址 |
| V06 | P1 | 无线与 98K NPU | 双频关联/DHCP、收发、正常重连、重启后正常；验证 PPE/QDMA/WED/NPU；禁止使用此前 INVALID 的手机结果作为证据 |
| V07 | P1 | PON 与 AN7583 隔离 | 空 LOID 用户正常注册，保留合法非空 LOID 模式；两款 UBI 设备专用 NPU 未被 98K 替代；不写 factory/EEPROM/校准 |
| V08 | P1 | PPE 残留与隔离 | 检查正常设备下线/隔离后流表释放，硬件停止转发需独立证据；异常槽位隔离非自动恢复 |
| V09 | P2 | Flow Stats | 两目标目前关闭；AN7583 上游与 AN7581 patch 991 CPU-init 明确不支持现行统计初始化。独立实现并验证，不通过强开 Kconfig 或未经确认的 mailbox 命令假装实现 |
| V10 | P2 | 多 BSS、GC 性能、WRED/SMP | 保留五元组冲突降级与上游参数；有实测和硬件匹配依据再调整 |
| V11 | P2 | WED/PCIe/STA 深层异常恢复及 RX 分片 ABI | 自动恢复、辅助 HIF 独立卸载、硬件 STA 残留、分片元数据仍未确认；不要盲目修改 ABI |
| V12 | P2 | czghzh 剩余差异 | 只在有明确功能收益时选择性移植；不覆盖主线、PON feed 和板级配置 |

P0 是进入正式编译前应优先完成的源码/配置门槛；V05 是刷机前门槛，不要求为了获取镜像而先完成实机验证。P1 是正式稳定发布门槛。P2 不应阻塞首次完整编译。

## 4. 下一次接续操作（按顺序）

- [ ] 读取 master HEAD、本文件及详细审计文档，确认是否有外部新提交。
- [ ] 完成 V01–V04，记录实际检查输出；发现确定问题才改代码。若工具缺少完整源码或执行环境，记录阻塞，不伪造通过。
- [ ] 获取用户对统一编译的授权，确认运行目标及固定版本。只使用 Full 工作流：`.github/workflows/full-three-devices.yml` 与 `.github/workflows/full-fiberhome-an7583.yml`；旧 release.yml 暂保留，不作为本轮首选。
- [ ] 编译通过后记录镜像、manifest、SHA256、构建日志、源版本；失败按实际首个错误定位修复。
- [ ] 刷机前报备并核对 V05、已知可回退固件与恢复方式。禁止自动刷机。
- [ ] 分设备执行 V06–V08；仅最小必要触发流。测试结束后才能认定修复有效。
- [ ] 编译和实机通过后建立回退标签，归并自有补丁；核对归并前后最终源码一致。Enceka 原始补丁保留，czghzh 来源与署名保留。

## 5. 日志追加规范

每次工作结束追加一条，不删除历史失败：
```
日期 / 轮次：
起始 HEAD：
问题 ID / 现象 / 证据：
修改文件 / 补丁 / 来源：
提交 SHA：
静态检查命令及结果：
编译结果（未启动 / FAIL / PASS）：
实机型号 / 固件 SHA256 / 结果（未测试 / FAIL / PASS / INVALID）：
残留风险、回退点：
下一步（只列尚未完成的事项）：
```

状态只使用：待检查、已定位、已提交、静态通过（注明范围）、编译通过、实测通过、失败、INVALID、延后。不能用静态通过替代编译通过或实测通过。

约束：不写 EEPROM/factory，不改 BOSA 校准数据，不做 Wi-Fi 注入，不进行寄存器试错，不触发未获授权的编译/刷机。无背景任务运行承诺。已有补丁的保护措施可能降低故障恢复可用性；所有未验证的硬件路径保留明确风险说明。

## 2026-12-08 — exp 集成第一批（U01 部分完成）

来源 b65715754c1b58782f5d672073d17aadecd96d0b；共享 DTSI 依据 2fb1474/e6e35d1。HG5585F CT/CU 与 ZN515 统一引用 an7581-npu-mt7916-wlan.dtsi，原 NPU pkt/BA 保留地址、固件名称、属性以及静态 QDMA pool 保持原值，ZN515 的额外 FIT mem8192/mem16384 不变。未改变 H3C（不在当前目标列表）或 AN7583，未新增构建分支。核对旧 NPU 节点及保留内存文本与共享定义一致。尚未执行 dtc/完整编译。

CMA 暂不合入运行路径：e6e35d1 的 qdma_hfwd_desc_store 在目标池分配、原池回退、最低池回退全部失败后仍到 enable_dma；airoha_qdma_setup_hfwd_queues 在 LMGR 初始化超时后释放可能仍被引用的 DMA 内存。须先建立故障隔离、完整回退与初始化/清理顺序证据，再移植并保留 AN7583 静态路径。999-01/02/03 与审计包未引入，需与本地 998-14..19、997 及 149 验证兼容，禁用默认实验行为。U01 尚未关闭，U02/U03 待完成；无构建或刷机。

## 2026-12-08 — R01 跨分支研究（仅文档）

用户暂停继续代码合并，先研究分支。研究报告：[docs/enceka-branch-research.md](docs/enceka-branch-research.md)。核对作者 ABI v1 实测、SQM RAM 验证及 rebuild GPON loopback 的限制。新增研究问题 R01-A DPI SRAM 共享锁超时仍继续访问；R01-B/C CMA 恢复失败后启 DMA 与 LMGR timeout 释放风险。custom 的客户端统计依赖 flowtable 生命周期接口，硬件字节来源待核实；952/953 独立安全修复列为优先研究。旧代码合并计划 U01–U03 暂停，下一轮执行研究报告 R02 项。代码基准 309c3d832fc6f77ee0312e18fd4afcc66d48dad7 不变，无驱动变更、编译或实机操作。

## 2026-12-09 — R04 SER/WED 生命周期复审（已定位，未修复）

上游 czghzh 63e46786 已由 15A/15B 部分移植，本库 149、998-19、Fullcone 011/012 均已有记录，禁止重复引入。核对 990-01/02、998-19、144/146/149：SER-01 WED reset helper 为 void，超时仅日志；SER-02/04 busy 与 WDMA RX reset 返回值丢失；SER-03 reset_dma 仍进入 ring reset；SER-05 TX-free 等待耗尽仍继续；SER-08 early init 在整体 reset 超时后继续配置；SER-09 detach 在 WDMA/WED reset 未确认完成时释放 TX buffer/rings。SER-06 legacy/98K/Clanker 路径需隔离，SER-07 MCU reload 后 NPU start 成功但后续初始化失败的清理待查。静态证据不等于实机 DMA 仍活动。

V03 扩展：检查共享 void reset_dma/start/stop/detach ops 与 mt76 调用链，不能只在 provider 内部 return（上层仍可重启/清理）；不得把 WED running=false 当作硬件已停，不得无条件释放 uncertain DMA。确认停止/复位成功后才允许 ring reuse；失败应贯穿上层恢复及 teardown，需评估设备隔离与资源保留，不擅自改通用 MediaTek ABI。busy 超时可作为强制复位的触发条件而非必然终止条件，但强制复位及最终静止状态必须独立确认。下一步固定 mt76 源 21c0868e、核查完整 ops/callers 和 detach 所有权；V01 全链尚未执行。仅文档变更，无固件编译、刷机或寄存器操作。

## 2026-12-09 — R05 上游采纳矩阵（仅研究）

固定 mt76 21c0868e12ee8a40705c83cae12d189aafad6a18，对照 0e7b96bfdac0fbb10814a8e8fb86db2f52f66892：共同祖先 467ae2e3f190baf737e15e318906da0dc7d0ab91，ahead 103/behind 18 不代表实际新增功能。实际文本 mt7915/dma.c、mt7915/npu.c、dma.c 完全相同；CTXD/TX FCTRL/NPU RX/headroom 已有，wed_token 超时恢复及 WHNAT 互斥已有。STA num_sta 防重计数暂缓：固定 mt7915 全复位调用 mt76_reset_device，清 wcid 指针、位图、sta 标志及 num_sta 后 restart_hw；sta 标志在关联/断开及跨 BSS 时变化，不等价于计数所有权。143 保留。Channel Context/Beacon Monitor 新增 release/acquire 主要用于 mt7996，mt7915 用 ieee80211_emulate_*，暂不移植。Flow Priority 通用回调仅在已检查的 mt7996 mmio 注册，mt7915 未注册；990-02 有 PPE/TC 接口但未发现 flow_prio，不能视为 SQM/硬件 QoS。默认 WED、整体 mt76 升级不采纳。完整树及补丁链未重放。

ImmortalWrt aea2f22457dddef7af401bf81397af40d66d53fa：e76bf17 SerDes DTS 修复依赖 eb9e4148d4 新 USB PHY；本库 220-07 仍读取 airoha,serdes-port/airoha,scu 并处理 PHY_MODE_PCIE，DTS 保留旧绑定，不单独迁移。a825b1c MDIO _RST 更名依赖 583e7f00049e 新时钟绑定；本库 DTS 与 600-10 均用 AN7583_MDIO0/1，不单独改名。6896c32 AFE IRQ regmap backport 及 eeb59c0 hunk 刷新依赖新版 AFE；当前 200-02 未见 irq->regmap 等新增成员使用，不单独引入。三项都是依赖特定上游变更的修复，非当前基线已证实缺陷。target/linux/generic/kernel-6.18 固定 .60；保持 .60，.66 整体升级须先做完整 V01 补丁链及配置对照，不仅更改 hash。下一轮集中处理 R04 SER-01..09 和 V01；无需继续逐项重复审查已判定无直接收益的 mt76 特性。仅文档更新，无驱动/固件/板级修改、编译或刷机。未验证实机。

## 2026-12-09 — R06 WED 生命周期与错误传播（已定位）

基准 97f542e415929857945d25f7bc3ac189ac68406f。实际执行 JS 精确文本 hunk 重放：从 990-02 创建 airoha_wed.c（1690 行），992 1/1、998-19 7/7 hunks 均唯一上下文匹配，结果 1676 行；只验证这三个补丁对此单文件的组合，不等于 V01 全链或 C 编译。读取 Linux v6.18.60 include/linux/soc/mediatek/mtk_wed.h，固定 mt76 21c0868e 的 dma.c、wed.c、mt7915/dma.c、pci.c、init.c、mac80211.c。公共 start/stop/reset_dma/detach 均 void，active 只检查 ops。SER-10 WDMA RX timeout 后仍重置索引；SER-11 TX BM reset timeout 后继续 enable；SER-12 init_done 提前置位；SER-13 start 内 dma_enable 失败 stop 后静默返回；SER-14 stop 未确认 DMA drain；SER-15 probe unwind detach 后仍 free_device；SER-16 通用 mt76_dma_cleanup 在 WED detach 前已清 TX/RX 队列和 page_pool，单独延迟 WED 自有 ring free 不能保护全部 DMA；SER-17 flow_add offload_enable 失败仍启用外部中断，且 is_active 仅表示 attached；SER-18 FE reset callback 失败只日志，reset_complete 对所有已连接实例发出，需核对 FE 调用链及 completion generation。SER-16..18 为静态风险，未证实硬件故障；不能直接禁止所有 FE reset 或把所有 busy timeout 等同永久故障。

修复边界：优先考虑 Airoha 专用错误状态/可选 checked ops，保持其他 MediaTek provider 原语义；明确 attached/running/quiesced/uncertain 区别，首次失败锁存，成功启动后才允许 offload；在上层 queue cleanup 前确认所有相关 DMA 停止，失败时由设备生命周期所有者处置资源及设备引用，不允许简单 early return 留下指向已释放 mt76 对象的 hw->wed_dev。不能单改 running/ops 或直接将 void 改 int。需下一轮核对实际本地 mt76 142..149 叠加、FE reset 调用者、共享 header 补丁及 devm 资源所有权，再形成成套候选。未修改驱动、未编译、未刷机；V01、V03 仍开放。

## 2026-12-09 — R07 mt76 SER/DMA 重放及候选修复

基准 6dceb1d60607e38fcc2b3590a1662565f6e623f9，mt76 21c0868e。实际 JS 唯一上下文重放：先核对 100/101/110/130 目标文件；mt7915/dma.c 131..149 中 131(1)、133(2)、134(6)、149(3) 共 12/12，结果 764 行。mt7915/mac.c 130..149（143 仅 main.c）中 130(1)、134(1)、141(1)、144(9)、145(3)、149(1) 共 16/16，结果 2501 行。首轮 mac.c 重放误纳入 130 的 mt7996 hunk，修正按文件块解析后成功；不是源码冲突。以上为单文件上下文检查，非完整 quilt/patch 构建。SER-19：全复位 token_put/idr_init 在 dma_reset 前，dma_reset 队列清理先于 WFSYS/WED reset 和 radio disable，98K stop 无法保证 WED/radio 静止。SER-20：mt7915_dma_enable 的 HIF busy poll 结果未处理。SER-21：mac_restart 的 MCU firmware/EEPROM/mt7915_run 错误进入 out，仍清 reset、启动 TX NAPI/worker，再由 full_reset 重试；NPU 已启动后同样如此。SER-22：txbf_init 返回值可能被 run 覆盖，需确认是否允许降级；未改。SER-23：非98K dma_reset 和 MCU handshake 错误仍可能被忽略，须独立研究，不能扩大 98K 修复假定。

候选 tools/ser-review/150-mt7915-contain-full-restart-errors.patch（6c30c9f4d8448a6295285a3f41decc09b28d8bb0；e901c27a768014cdb53a796b616b821e767673b2 校正行号）：复用 144 terminal containment，将 149 的 NPU-start 失败分支统一到 out；仅对98K 且 ret 非零的 full restart 路径重新置 RESET/MCU_RESET、停止 RX NAPI 后调用 dma_recovery_fail，避免清 reset 或恢复 TX worker。候选两 hunk 对重放 mac.c 唯一匹配 2/2，2501→2506 行，行号已修正。保留非98K 原行为，不改 txbf 策略、不触碰寄存器/固件；候选在 tools 下不参与正式构建。该修复只做软件故障隔离，不能证明 DMA drain，也不解决提前 token/queue cleanup、WED detach 或 NAPI 计数和挂起竞态。下一步先核对 WED FE 回调、mt76 poll 返回约定和实际 DMA 所有权，评估 checked ops 及候选是否能一起启用。V01/V03 未关闭，无 C 编译、实机或刷机。

## 2026-12-10 — R07B recovery timeout propagation candidate

基准 59c9a0b974f7ed8c6b7a1bac658d1780891e9e05。固定 mt76 util.c 验证 __mt76_poll 返回 bool（匹配 true、超时 false，10us 循环）；mt7915_dma_enable 未检查 HIF idle；mt76_wed_dma_reset 为 void，FE completion 3*HZ 超时仅日志。mt7915_dma_disable 无静止确认返回值。核对 131..149 的文件块，仅 131/133/134/149 修改 mt7915/dma.c，wed.c/mt76.h 无修改；重放 DMA 12/12。新候选 tools/ser-review/151-mt76-check-98k-recovery-timeouts.patch（0910d4d42c930087cd5895dec65afeac61ac1e68，172b8befdeec13226b66516afb6f96227826d1d6 修正 EOF 上下文）：新增 checked FE completion helper，保留原 void wrapper；98K dma_reset 若 completion 超时锁存 wed_reset_uncertain 并返回错误；98K recovery 中 HIF idle timeout 返回 -ETIMEDOUT（不改变 initial probe 或非98K 返回行为）。生成时对重放/原始三个文件的四处替换唯一匹配，修订 EOF 后检查四个 hunk 计数 4/4。未执行 C 编译或完整 quilt。FE provider 的 airoha_wed_fe_reset/complete 在 990-02 中只有定义/声明，v6.18.60 原始 airoha_eth.c 未找到相关调用，GitHub code search 空结果不是全树无调用证据；仍需完整链确认。SER-20/18 部分候选，不关闭；150/151 都在 tools 下，未启用；提前队列清理、硬件静止、NAPI 竞态及 teardown 仍未解决。不写寄存器，不编译/刷机。

## 2026-12-12 — U01/U02 官方 mt76 更新筛选与候选移植

ImmortalWrt master fd1d588c866204832bd7dbefd1c22add17128454 对比 aea2f22457dddef7af401bf81397af40d66d53fa ahead 223；Enceka/czghzh/Sirherobrine23 mt76/ClankerNPU 已检查分支未变化。官方 mt76 更新 a09ffc456da753b510c63bffbbf708370d23ec2c 固定 openwrt/mt76 e64dbfa64ab35b700e0ebe27f94bcf8392fa0d97，不直接替换本库 21c0868e，保留 98K RX ABI。候选均位于 tools/ser-review，不参与正式构建：

- 152-mt76-connac-rx-ba-band.patch，87950cb4760fb2edebadfabefea79987619741ca：官方 05e54cdbe3910fbddc87fc61b37a4d0052afd2bd，三文件八 hunk 唯一精确上下文应用，mt7615 四处调用保留 band 0，connac 传 mvif->band_idx。现有补丁目标清单未修改三个文件。尚未全树搜索额外调用者、C 编译及双频 BA 测试。
- 153-mt7915-republish-global-wcid.patch，d208a8931bec0ee7d2e1ead13ef9904994001538：官方 de22bbe17a626cc36c3f6d9748a61a306bb3dbfc，init.c/mac.c/mt7915.h 前置 hunk 1/16/12 全部精确重放，候选四 hunk 匹配。按本地 TWT 上下文调整，共用 probe 的全局 WCID 初始化。保留官方 reset 调用不检查 helper 返回的语义，依赖 mt76_reset_device 清空位图后 WCID0 可分配；异常分配处理尚待验证，不称已完全解决。
- 154-mt7915-rx-txs-bounds.patch，b31e45e9c2b9a12e60669572bd0e3d6242bcf888：官方 b44e6b269c854bb9a9167843e1320f05aa888465 和 7311c39c7bf054f990ba7cad37ae4b9c92f5fd3a，合并两个独立 skb_headlen 检查，重放 mac.c 前置 16 hunk 后候选 2/2 精确匹配。仅官方相应 RX/TXS 路径，不代表 NPU 私有 RX 已审计。

U01 并发组：mmio.c 134/141/142/144/146 共7 hunk 精确重放，确认 1eebf4b 需要与 146 的 dma_recovery_failed/wed_reset_uncertain、completion reinit、151 checked FE timeout 联合适配。不可无条件吞掉 -ESHUTDOWN，须区分正常 MCU reset pending 与 terminal failure；还需确认 intra_flush 与 FE/PPE 锁序。ea9165b 需要统一 reset/dump work 入队的锁和 hw_init_done 生命周期；固定 mcu.c 仍直接 queue_work，不应仅移植 init.c/mac.c 部分；d7cb0ff 依赖 1b1cffe 引入的 full_reset_queue 和 MCU command-lost 机制。1b1cffe 的 L1 abort 会重新启用 NAPI/worker 再排 full reset，不能覆盖本地 144/145/150/151 的 98K terminal containment。待整体设计。A-MSDU 6a2f145/9a52272 应配套，需检查 NPU 路径 RCU/queue 生命周期。mac80211 key/EAPOL/queue 修复待 U03。当前仅提交候选和日志，未启用正式补丁、未完整 quilt/C 编译、未刷机。SER-01..23、V01/V03 保持开放。

## 2026-12-12 — U02B STA/TWT/A-MSDU candidate backports; U03 initial screen

155-mt7915-sta-twt-lifecycle.patch (da709876fa02b61e494613517ab4dc77de052bc0, afceffab3d2c50050ea62f97a1678d826576e494): combine official 4d24c73/22c089b/734f912/8db5c6a. Replay affected active mac.c 16/16, main.c 16/16 (includes 143 and NPU teardown), original debugfs.c contexts. Preserve NPU STA clear/intra_sta, detach residual TWT nodes while retaining firmware table count on failed delete, clear table_mask/n_agrt only in full reset, protect RC list with sta_poll_lock and TWT stats with device mutex. Revised 155 to follow 153 and merge overlapping main.c hunk contexts; final 5/5 hunk counts verified. Actual combined mac.c replay of active 16 hunks + 150(2)/153(1)/154(2)/155(2) succeeds 23/23 unique exact context, result 2521 split lines. This checks only mac.c composition, not all candidate files or quilt/C compile. TWT reset must only occur after successful firmware reload; prior full-reset exhausted retry path remains an issue.

156-mt76-rx-amsdu-lifetime.patch (302044c3088b9509a20fbd43b2e791059ab4b6a3): paired official 6a2f14547f724e6c4f882cfb44e81f04e6e82357 and 9a5227284c5ab94788eb41c2f1474e4111cc9708. Sequential exact replay against fixed mt76 for mac80211.c, mt76.h, mt7615/sdio.c, mt7615/usb.c: 12/12. Protect parked A-MSDU with per-queue lock, detach station-owned partial aggregates, validate WCID still published when releasing, flush partial aggregates on PHY/device unregister. Preserve upstream USB/SDIO teardown changes in candidate. Need verify NPU RX callers hold appropriate RCU/BH context and all queue producers stopped before unregister; not a claim all stale-pointer cases solved. Combined file has sequential mac80211.c diff blocks; standard patch/quilt validation pending.

U03: local mac80211 patches/subsys listing 113 entries; no exact corresponding named patches for 516/517/548/551/552/553. Reviewed a7ac070 (disable decap for software-only PTK), f44feaf (drop 802.3 TX if key not uploaded), 033eb01 (same for fast xmit) plus previously read 600c9e8/49bcaca/5b1bb78. Strong backport candidates; check backports 7.2 actual source and local patch composition, not filenames alone. No U03 code staged yet. No new branch, no active patch changes, no compilation/flash. First broad replay attempt exceeded per-call tool limit; narrowed per-file replay succeeded as above. V01/V03 remain open.

## 2026-12-12 — U03 mac80211 key/control-port and reconfig candidates

本库 backports-7.2.tar.zst 固定 SHA256 6ec76a4cb0988b5382b2fc5053610a56ada90b8ef6a5a4f2807cd433badb9454 与官方 release asset digest 一致；tag backports-v7.2 指向 2580fa90cb794dd27dfe259859c1f6cc74ef355c，只含生成工具，net/mac80211 源码不在该 tag，release archive 下载未成功。改用 gregkh/linux v7.2 五个源文件作为参考，不能等同实际生成包。上游固定 ImmortalWrt fd1d588c866204832bd7dbefd1c22add17128454。

- 157-mac80211-key-and-control-port-safety.patch：516/517/551/552/553 五项，1bab6774f71998911420f480cfcc1dd85818fceb；22479b9da5fa48885788da6e8e30b012b2a3a42a 适配。551 最终 upstream 使用 497 引入的 ieee80211_control_port_dest_ok，当前 v7.2 原始文件没有该 helper；候选改为已有 ieee80211_is_our_addr + PAE group 地址检查，不引入 tagged EAPOL 功能；去除对较新 RX_NO_FLOW_LEARN 上下文的依赖。552 官方上下文有 tainted check，本库 009 引入的 ieee80211_select_key_8023 允许 NULL key；候选保留 NULL/open network 语义，仅对存在而 tainted 或未上传的 key 丢弃，保持 DONT_ENCRYPT 分支。516/517/553 保留官方内容。注意 601 intra-BSS hooks、AP_VLAN tailroom 514、其余 local patches、tagged EAPOL 497..499 尚需完整联合核对。
- 158-mac80211-reconfig-queue-recovery.patch：548，7623685609c88af194f7b07454e67d109ce68995，恢复失败后设备再次打开才解除 SUSPEND 队列停止原因；不替代 mt76 terminal containment，也不能直接唤醒故障硬件。

实际唯一上下文重放：gregkh/linux v7.2 的 key.c/rx.c/tx.c/iface.c/util.c，先叠加本库 009(3/3)、012(1/1)，再 157(12/12)、158(2/2)，共18/18。157/158 的最终 hunk 行数亦检查。首次拼接 trimEnd 去掉空白上下文导致行数验证失败，修正后才提交。以上只是参考源码及两项本地前置补丁，不是实际 backports tarball 或全链。未启用、未 C 编译、未刷机。优先下一轮合并 U01 reset/work 生命周期，待真实发布包可访问再做全链，谨防重复造补丁。

## 2026-12-12 — U01B MT7915 recovery work registration and teardown

Base d5e2b3da57112a6fd92258b1903779d4743c8016, fixed mt76 21c0868e12ee8a40705c83cae12d189aafad6a18. New candidate tools/ser-review/159-mt7915-recovery-work-lifetime.patch, commit 7e72211a73aae1d822643210baca775b60ac1c73. Adapt official ea9165bbc199f83575e0fe84dee5be887b9c0871 and d7cb0fff992a7a5201edb00c7e4cf847e4a8e5e5 without depending on later full-reset queue/command-lost infrastructure. Use dev->mt76.lock for hw_init_done set/clear and reset/dump scheduling; gate MCU timeout recovery during probe and after unregister, and retain 144 terminal dma_recovery_failed guard. Close dump-to-reset scheduling under same lock; cancel init/dump/reset works before unregister or late probe unwind. Recovery bools no longer share bitfield storage. No changes to NPU ABI, register accesses, DMA ownership, or firmware.
Exact context replay on four files init.c/mac.c/mcu.c/mt7915.h: active 30/30, existing candidates 150(2)/153(4)/154(2)/155(2), new 159(9), total 50/50. Source re-read confirms 144 terminal guard retained. Base irq-mask helpers use separate mmio.irq_lock, init_work initialized before the late unwind paths. This is not comprehensive lockdep, full patch chain, C compilation or hardware testing. 159 remains in tools, not active.

U01 remaining: 1eebf4b WED join assumes generic MCU send rejects during MT76_MCU_RESET with -ESHUTDOWN; pinned mcu.c mt76_mcu_skb_send_and_get_msg has no such check, mt7915_mcu_set_ser sends without response. Cannot blindly swallow -ESHUTDOWN or claim atomic exclusion from IRQ reset. 146 completion reinit and terminal latch remain; 141 intra_flush takes mt7915_intra_lock and PPE flush, must check lock order and FE provider lifetime before moving under mdev->mutex. 1b1cffe requires shared MCU command-gating infrastructure and non-98K retry separation. Do not import upstream L1 abort that resumes TX/NAPI on uncertain 98K DMA. V01/V03 remain open. No active driver changes, no master build/flash. Independent zhaodie/full workflow kept separate.

## 2026-12-12 分支审查：CI 诊断选择性迁移

- 从 `debug/release-verbose` 的 `491f6821d1943c1e69a949d995fce5854e5793fa` 提取失败诊断功能，不合并其旧 AN7583 基线。提交：`584dab4`（release）、`2a030c8`（三机型 Full）、`aca7177`（FiberHome UBI Full）。仅在 make 失败后打印最近 40 个非空包日志的尾部及最多 30 条依赖错误；保留失败状态、原有 build.log/诊断上传及手动触发机制。
- 本地独立 Bash 语法检查及无 logs 目录、含空格路径和依赖错误的模拟日志测试通过；尚未运行 GitHub Actions 或实际固件编译。
- AN7583 旧验证固件已迁移至 `package/firmware/fiberhome-an7583-npu-firmware/files/`：RV32 Git blob `57c6aca9f7d37525755d61cac6daad3cc950a883`，DATA Git blob `cea39ff21763e384ac33407c2d8680b6869df183`，均与 `hg5580a-hg5380a` 完全一致；共享 DTS 选择该固件，独立 Full 工作流选择对应包。未重编译或实机复验，旧分支暂保留。
- master 已固定 Naoki66 PON userspace，不直接移植旧 integration 的 LOID 补丁。RX08、r16、zhaodie/full 等实验分支暂不合并；未删除分支、未改 NPU/Wi-Fi 驱动、未主动触发云编译。

## 2026-12-12 WSL2 ARM64 实际重放与局部编译

- d4bf9d9e6c 合并远端 426dfc1c28，保留 CI 更新。2f56c8e51e 修复补丁链，17666dba9a 将唤醒移至 drv_start 成功后并在 mt7915_start 持锁检查 DMA/WED 终止标志。
- 修正前次结论。610/611 原目录未被 PatchDir 使用，旧 610 含字面反斜线 n、缺循环变量，旧 611 删除成功唤醒，160 原 hunk 损坏。改用 subsys，按 157/158 来源重建，保留正常重配置唤醒、无密钥路径和普通 802.11 软件加密路径。未上传 PTK 禁用 fast RX，802.3 和 fast TX 无软件加密能力时拒发。删除/重装密钥及 NPU PN、BA 仍需实测。
- Windows 链接复制失败后在 Ubuntu /home/codex-linux ext4 重新解包 Linux 6.18.60，SHA256 3c2f44ef6acc021a7ad444d9a2e6ec1ef488ff09368793d0004a6080f69d621e。generic/files overlay 后按 C 序 git apply --verbose，final.log 233+284+75+203=795，281 个 offset，零 fuzz/reject。初次失败及修订过程见本地 source-replay/evidence 下 strict、fresh、last 等日志。993 提供 PPE reason API，994–997 扩展 RX/mailbox，998 系列依赖前序 PPE/WED，999 为交换机补丁。
- backports 7.2 按 Makefile 259 份 patch -F0，611 最终版另行重放比对。mt76 21c0868e 正式 26 份加候选 150–156 实际 git apply，159 已作为正式 150，勿重复。161 分别应用。候选 150/151 依赖本地恢复隔离，153/155 涉及同一 reset，156 涉及跨设备 RX，不合并。GNU patch -F0 另在 mt76 145 失败，未证明完整 quilt。
- ARM64 GCC 局部 Kbuild，generic + AN7581 配置片段。初次缺 NETFILTER 导致 nf_route 未声明，启用相关依赖后 retry.log 中流表路径、PCS、Airoha ETH/QDMA、PPE、WED、NPU 对象通过。启用两项 NPU 的 mt76.o、mt7915e.o 及候选组合对象通过，161 后正式 main.o 重编通过。mac80211.o 通过，缺内核 Module.symvers，modpost 失败。非完整 OpenWrt 构建，无云编译、实机或刷写。
- 160 部分写入可能已发布 DMA，ring_error 标记 published/retired，阻止重试并保留 ring/buffer，可能占用内存，不能证明 DMA 已停。未变更 AN7583 固件或假设 Clanker ABI。仍需验证 144/146/149 与 FE 并发、token/NAPI、卸载和 UBI 双机型。回退用 git revert 17666dba9a 后再 revert 2f56c8e51e，会恢复旧补丁缺陷，不建议直接发布。

## 2026-12-12 mt76 严格重放及 98K 回收顺序

de0b157297 刷新 145/146/148 上下文。从 21c0868e 两棵干净树分别用 GNU patch -p1 -F0 --forward 和 git apply 逐份应用正式 27 份，16 个 GNU offset，零 fuzz/reject，diff -qr 排除 .git 后一致。
296a61e272 候选 162 未启用。正式链后依次应用候选 150–156、162，mac.c/dma.c 与 ARM64 局部编译树一致，mt7915e.o 链接成功。NAPI 和 TX worker 暂停期间，98K 两条恢复路径在 checked FE 返回及 HIF idle 后、重启前回收队列和 token。不能证明 WED drain；尚需验证迟到 IRQ、WED 队列所有权和终止后卸载。未编译完整模块或实测。日志 source-replay/evidence/gnu.log、delaycc.log。本轮回退依次 revert 296a61e272、de0b157297。

## 2026-12-12 WED 超时传播候选 4fb40dea95

163 应用于 Linux 平台 999 之后，给 mtk_wed_ops 追加 checked 回调，原 void 调用保留。检查已有 WED busy/reset、WDMA RX、TX FIFO 和 early init 等待结果。164 应用于 mt76 候选 162 之后，98K WED 失败时锁存 uncertain，禁止继续回收。两树独立应用后 cmp 一致，ARM64 Airoha built-in.a、mt76.o、mt7915e.o（含 NPU）重编通过，见本地 evidence/wedcc.log、checkedcc.log。仅候选，需要同步重编所有 WED 使用者，不可混用旧模块。未验证原 FIFO 阈值、FE 等待者超时、卸载时 DMA 所有权及硬件恢复。不启用即回退，仓库撤销用 git revert 4fb40dea95。

## 2026-12-12 FE completion 候选 a667bc1a42

165 接 163/164，先初始化 completion 后发布 reset 位，98K 第二阶段在途时拒绝复用，终止失败唤醒 FE 并返回错误，超时在重新取得 RTNL 前锁存。GNU patch -F0 后四文件 cmp 一致，ARM64 mt7915e.o 重编成功，见 fe-final.log。Airoha Ethernet C 目录仅找到 FE reset 定义，未证明回调实际触发。unregister 的 token_put 仍先于 dma_cleanup，不能将软件关断等同 DMA 停止；需验证 RTNL/hw_lock、迟到回调和卸载，不启用候选。回退 git revert a667bc1a42。

## 2026-12-12 卸载顺序候选 1cef5c92ca

166 接 165（内核 163）。跟踪主 IRQ 注册与 PCI 向量所有权，解绑共享 IRQ 后排空 tasklet，避免 devres 在 ieee80211_free_hw 后才注销；DMA 禁用、NPU 清理、TX worker 停止及 TX NAPI 删除后，才归还 Token 到 TXWI 缓存。两组 NAPI 已安装后的 probe 失败走 stop_hw。GNU patch -F0 实际应用，8 文件 cmp 一致。ARM64 含 NPU，MT798X_WMAC 开/关两次 mt76.o 和 mt7915e.o 均通过，见本地 source-replay/evidence/{166,stop2cc,166cc}.log。未验证总线静止，WED stop 不提供 drain 确认，硬件超时后卸载、HIF2 独立移除、NAPI 安装前的部分分配回滚仍开放。未改正式链。回退 git revert 1cef5c92ca。

## 2026-12-12 HIF2 和 NAPI 前回滚

cdc09bf532 候选 167 接 166。用原子识别号，释放列表锁后持设备引用并 trylock 重新核验驱动、映射及识别号。建立主 PCI 设备对 HIF2 的 managed device link，避免仅持 device 引用而 devres 已释放。仍需验证供应端先解绑、并发探测、延迟重试及热移除。
6162029d79 候选 168 接 167。WFDMA enable 前失败时按实际 page_pool 所有权回滚，处理 WED TX-free 预填充，避免按提前赋值的 ndesc 对未安装的 NAPI 做 disable。需分配故障注入以及 WED 访问停止验证，未覆盖全部 DMA 分配生命周期。
独立树 GNU patch -F0 实际应用后 pci.c、init.c 与编译树 cmp 一致。ARM64 NPU 开启、MT798X_WMAC 开及关两次增量编译链接 mt7915e.o 成功。日志 source-replay/evidence/{167-168,hifcc,poolcc,paircc}.log。未启用、未实测。回退顺序 6162029d79、cdc09bf532。

## 2026-12-15 HG5585F-CT Clanker r13 integration

See [scope, build and verification](docs/hg5585f-ct-clanker-r13-merge.md).
The master history above is reference material, not a list of enabled mt76 patches.
