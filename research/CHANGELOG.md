# Changelog

## RX08-A Clanker MT7916D 双 PCIe 映射

- 新增 `139-mt76-mt7915-clanker-dual-pcie.patch`。
- 使用 `airoha_npu_is_clanker_kite()` 独立识别 Clanker 双 PCIe 能力，不把 Clanker 标成 98K。
- 双 PCIe MT7916D 在 HIF2 存在时使用 port 2/3。
- Band0 Radio Ring 使用主 PCIe BAR0，Band1 使用 HIF2 BAR0。
- 保留 32 位地址溢出检查、Clanker 1536 项 Radio RX Ring 和现有 NPU/WED 能力。
- 增加 Band、port、主 BAR、HIF2 BAR、寄存器偏移、最终地址和 Ring 数量日志。
- mt76、`mt7915e.ko` 和 APK 增量构建通过。
- 实机验收尚未执行，当前状态为 `BUILD_PASS`。

## RX07 mailbox ABI 修复

- 增加 `airoha,npu-clanker-kite` DTS 能力标识。
- 公共 Airoha NPU 驱动将 98K 和 Clanker 统一识别为 MT7916 limited Wi-Fi ABI。
- 门控 WiFi SET `30+` 和 GET `10+` 命令，避免 31、32、33 越界进入 Clanker 分发表。
- reserved-memory 初始化按能力跳过 TX BufID 和 NPU TX Packet 命令。
- mailbox 失败日志记录 slot、type、cmd、ifindex、len、原始 CTRL3、status 和 errno。
- Clanker 设备树指定 RV32 与 DATA 固件。

## RX06 宿主驱动 ABI 修复

- Clanker Kite 不再发送错误的 WiFi SET_WAIT 命令 30。
- MT7916 Clanker `DRIVER_MODEL` 从宿主枚举 3 修正为 Clanker 索引 2。
- 固件类型继续由 DTS 能力标识判断，不以 model 2 反推 98K。

## RX05 宿主驱动与 Clanker 固件

- MT7916 TX-only WED 下初始化 HIF2。
- 设置 PDMA_BAND，映射 TX-free 中断。
- MT7915 默认 1536 项 Radio RX Ring，98K 单独限制到 768。
- WED 全复位前先停止 NPU、WED 和 WFDMA。
- Clanker RX 冷初始化失败时回收 Buffer ID 和未发布描述符。
- 描述符地址接口检查 `rxd_2g_init_done` 和 `rxd_5g_init_done`。
- 活动环拒绝重新映射 PCIe 地址和重复初始化。
- 增加 RISC-V 发布屏障。
- RX05 已通过双频及双频同时关联的基础实机验证。
