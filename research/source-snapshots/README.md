# 源码快照说明

本目录保存当前构建树中应用补丁后的关键源码，用于固定 commit 的只读审查。

## Airoha 内核

- `drivers/net/ethernet/airoha/airoha_npu.c`
- `include/linux/soc/airoha/airoha_offload.h`
- `target-config/config-6.18`
- `dts/`：HG5585F CT 及 USB-SFP 变体设备树。
- `patches-6.18/994-net-airoha-npu-mt7916-98k-rx-compat.patch`
- `patches-6.18/997-net-airoha-npu-clanker-kite-mailbox-abi.patch`

## mt76

- `mt7915/npu.c`
- `mt7915/dma.c`
- `mt7915/pci.c`
- `mt7915/mmio.c`
- `mt7915/mt7915.h`
- 补丁 `131–138` 和 `140`

这些文件不是独立开发源。修复进入正式补丁后，必须重新构建并更新本快照。
