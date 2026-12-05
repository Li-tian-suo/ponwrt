# HG5585F Clanker Kite ABI 契约

本文记录当前实现和代码约束，不代表已经通过实机验证。

## 三层边界

1. mt76 `mt7915/npu.c` 负责构造 Wi-Fi mailbox 请求、管理宿主 Ring 和描述符。
2. Airoha 公共 NPU 驱动负责固件加载、mailbox 传输、内存预留和能力门控。
3. Clanker Kite 固件负责消费者索引、缓冲区回收、RX pipeline 和 TDMA 数据路径。

固件类型和硬件型号必须分开判断。98K 与 Clanker 在 MT7916 上都可能使用 `DRIVER_MODEL=2`，不能把 model 2 当作 98K 判据。

## Mailbox 命令范围

- 98K MT7916 RX-only：SET `0–29`，GET `0–9`。
- Clanker Kite：SET `0–29`，GET `0–9`。
- SET `30` 及更高编号：当前 limited ABI 不支持。Clanker 的 30 是 ARHT chip info，不是宿主旧枚举中的 HWNAT init。
- GET `10` 及更高编号：当前 limited ABI 不支持。
- 不支持的编号由公共 NPU 驱动返回 `-EOPNOTSUPP`。必要命令失败必须返回真实错误，不得伪造 `SUCCESS`。

## 关键 SET 命令

| 编号 | 名称 | 当前处理 |
| --- | --- | --- |
| 0 | PCIE_ADDR | Clanker 活动环未停止时拒绝重新映射。 |
| 1 | DESC | 启动 RX Ring，Clanker 仅接受 1536 项。 |
| 5 | DRIVER_MODEL | MT7916 Clanker 使用 2。 |
| 7 | DRAM_BA_NODE_ADDR | 保留。 |
| 8 | PKT_BUF_ADDR | 保留。 |
| 12 | IS_FORCE_TO_CPU | 保留必要 CPU 转发配置。 |
| 14 | PCIE_PORT_TYPE | 保留。 |
| 23 | TX_PKT_BUF_ADDR | MT7916 RX-only/Clanker 能力下不启用 NPU TX 内存命令。 |
| 30 | HWNAT_INIT / Clanker ARHT chip info | 不发送。 |
| 31 | ARHT_CHIP_INFO | limited ABI 不支持。 |
| 32 | TX_BUF_CHECK_ADDR | limited ABI 不支持；不能靠删除 DTS 预留内存掩盖。 |
| 33 | TOKEN_ID_SIZE | limited ABI 不支持。 |

## Ring 契约

| 项目 | 原厂 98K | Clanker Kite |
| --- | --- | --- |
| Radio RX Ring | 768 项 | 1536 项 |
| 最后索引 | 767 | 1535 |
| MT7916 DRIVER_MODEL | 2 | 2 |
| 固件类型判据 | `airoha,npu-mt7916-rx` | `airoha,npu-clanker-kite` |

Host Adapter 描述符按 512 项、每项 24 字节，数据区按 512 项、每项 4096 字节管理。不能把 Radio Ring 的 1536 项套用到 Host Adapter 或其他队列。

## PCIe port 与 BAR 映射

双 PCIe MT7916D 的硬件窗口由 HIF2 是否存在独立判断，可与 98K 或 Clanker 固件类型同时成立，但不得把 Clanker 归类为 98K。

| 项目 | 当前设备候选值 | 用途 |
| --- | --- | --- |
| 主 PCIe 设备 | `0001:01:00.0` | Band0 |
| 主 PCIe host bridge | `0x1fc20000` | 映射到 port 3 |
| 主 PCIe BAR0 | `0x24100000` | Band0 Ring 基址 |
| HIF2 PCIe 设备 | `0000:01:00.0` | Band1 |
| HIF2 BAR0 | `0x20100000` | Band1 Ring 基址 |
| Band0 RX Ring | `0x241d4540` | 1536 项 |
| Band1 RX Ring | `0x201d8550` | 1536 项 |

- `(is_98k || is_clanker) && is_mt7916() && dev->hif2` 时使用 port 2/3。
- 主 host bridge 地址为参考实现中的第二类地址时映射到 port 3，第一类地址映射到 port 2。
- Band1 的 `SET_WAIT_PCIE_ADDR` 使用 HIF2 PCIe BAR0 加实际 Ring 寄存器偏移。
- 必须在相加后执行 32 位地址域检查；溢出返回 `-EOVERFLOW`。
- 映射表是当前设备候选值。只有冷启动日志和设备状态确认后才能标成 `RUNTIME_PASS`。

## 地址与内存顺序

- 宿主对 `base + regs` 做 32 位溢出检查。
- Clanker 返回 RX 描述符基地址前，同时检查对应频段的 `rxd_*_init_done`，并通过 `fence rw, rw` 发布初始化状态。
- Clanker 对外描述符基地址使用 `0x1FFFFFFF` 掩码，表示 NPU 可见地址域；宿主仍必须保留地址范围、对齐和 DMA 边界检查。
- 冷初始化失败时清空尚未发布的描述符，归还本次申请的 Buffer ID，并恢复索引表。
- 活动 RX Ring 不允许再次执行 PCIe 地址重映射或 RX Ring 初始化。

## WED 与复位

- MT7916 WED 没有 RX 能力时，HIF2 仍必须初始化。
- WED 模式设置时保留 HIF2 对应的 `MT_WFDMA_HOST_CONFIG_PDMA_BAND`。
- TX-only WED 将 `rx_tbit[0]` 映射到 `txfree_tbit`。
- 全复位顺序为：停止 NPU 消费者，停止 WED，停止 WFDMA，再清理队列和复位 WFSYS。部分复位继续遵循 MCU 握手路径。
