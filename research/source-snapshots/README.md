# 源码快照说明

本目录保存与固定候选对应的已应用补丁源码，只读用于代码审查。源码快照不是第二套开发源，修复必须进入正式补丁或 ClankerNPU 实际源码，再重新生成快照。

## mt76 快照重建

- 上游归档：`/root/ponwrt-v2.1-stage1/dl/mt76-2026.11.26~21c0868e.tar.zst`
- 上游提交：`21c0868e12ee8a40705c83cae12d189aafad6a18`
- 补丁目录：`/root/ponwrt-v2.1-stage1/package/kernel/mt76/patches`
- 重建方法：解包固定上游归档，顺序应用当前软件包的全部 mt76 补丁，包括 131-138 和 140。
- 原因：完整镜像构建执行 `make` 后会清理临时 `build_dir`；使用固定归档和同一完整补丁集进行等价重建。
- 验证：`mt7915/npu.c`、`dma.c`、`pci.c`、`mmio.c`、`mt7915.h` 均与上游原文件不同。
- 文件哈希：见 `mt76/SHA256SUMS`。

关键源码哈希：

- `mt7915/npu.c`：`33c32fe8c2a520b565b009581a7d27558d6a84c49a381b94d8b07f92d96842e2`
- `mt7915/dma.c`：`7499f1497fe8109d87b2fc5d81d24f22fa3d870b4ea57d036edf0cd17cbe857f`
- `mt7915/pci.c`：`eb9b071b35e1dc19c45473ac66a7714e132b69319141537bf7bba42e107f6401`
- `mt7915/mmio.c`：`01d22bdf78a80080a3fd4ddb592bc1dd4fd3e8dee8248b8395acf091286da06f`
- `mt7915/mt7915.h`：`35363ab29549a6cec58605766e073189166a8aec9ceaadf48161f2c920a3b959`

## Airoha 内核

- `drivers/net/ethernet/airoha/airoha_npu.c`
- `include/linux/soc/airoha/airoha_offload.h`
- `target-config/config-6.18`
- `dts/`：HG5585F CT 及 USB-SFP 变体设备树。
- `patches-6.18/994-net-airoha-npu-mt7916-98k-rx-compat.patch`
- `patches-6.18/997-net-airoha-npu-clanker-kite-mailbox-abi.patch`