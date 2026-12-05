# HG5585F CT 项目状态

更新时间：2026-12-06（Asia/Shanghai）

## 固定基线

- 仓库：`https://github.com/Li-tian-suo/ponwrt`
- 开发分支：`dev/hg5585f-clanker`
- 固定基线 commit：`ab2f73dc4ff240b146fde3c841212f2de0db6426`
- 第二轮审查固定 commit：`0a91b942c5efc080739a6907eb0aaaa2958c15c4`
- `master` 保持原样。
- RX05 实机回退点：`9d495f03f81bae12b1b8d5c349cbb8612c3ce457`

## 当前阶段

当前处于 RX07 mailbox ABI 修复后的完整镜像构建阶段。RX07 内核构建已记录 `EXIT=0`，完整配置镜像仍在 `taskset -c 0 make -j1 V=s` 中运行，尚未生成 RX07 最终镜像，也尚未进行 RX07 实机验收。

## 已确认的源码成果

- RX05：MT7916 TX-only WED 下建立 HIF2，设置 PDMA_BAND，映射 TX-free 中断，并保留 MT7915/Clanker 1536 项 Radio RX Ring 契约。
- RX06：Clanker Kite 不再发送 WiFi SET_WAIT 命令 30，MT7916 DRIVER_MODEL 使用 Clanker 的索引 2。
- RX07：公共 Airoha NPU 驱动识别 `airoha,npu-clanker-kite`，对 98K 和 Clanker 的 MT7916 limited ABI 统一门控 SET 30 及以上、GET 10 及以上命令，并保留必要内存命令。
- RX05 Clanker 源码：RX 冷初始化失败回收、未就绪 RX 描述符地址拒绝、活动环禁止重复初始化、1536 项规格检查、发布屏障。
- WED 全复位前先停止 NPU、WED 和 WFDMA。

## 构建状态

- `CONFIG_NET_AIROHA_NPU=y`，因此 RX07 公共 NPU 修改必须进入内核/FIT，不能只替换 `mt7915e.ko`。
- 当前实际目标为 `fiberhome_hg5585f-ct`。
- RX07 内核构建日志：`H:\Deepseek\5585F\build-artifacts\v21-clanker-stage2\rx07-mailbox-fix\kernel-incremental-build.log`
- 只有日志出现 `EXIT=0` 才视为内核构建完成。
- 完整镜像构建日志：`H:\Deepseek\5585F\build-artifacts\v21-clanker-stage2\rx07-mailbox-fix\full-image-build.log`。
- 只有日志出现 `IMAGE_EXIT=0` 且产物校验通过，才视为 RX07 完整镜像构建成功。

## 实机状态

- RX05 已完成 2.4 GHz、5 GHz 及双频同时关联的基础验证。
- RX06/RX07 尚未在开启 `npu_enable=1` 后完成新的冷启动验收。
- Clanker RX 描述符消费与回收、WED TX 硬件路径、PPE 联合转发仍待实机计数验证。
- `npu_attached` 只表示以太网/PPE 驱动是否持有 NPU 引用，不能单独作为 NPU 数据路径成功或失败的证据。

## 未关闭事项

- `an7581-fiberhome-hg5585f-ct-usb-sfp.dts` 尚未声明 `airoha,npu-clanker-kite` 和 Clanker `firmware-name`。当前构建目标是普通 CT，不启用该变体；该差异在补丁构建和实机验证前保持记录状态。
- Clanker 双频 PCIe BAR 与 port 2/3 映射尚未完成。
- Clanker 的停止、队列排空和恢复语义尚未完成。
- BA 生命周期、缓存一致性、TDMA/PPE 联合优化仍待后续阶段。
- 第二轮审查以 `0a91b94` 为固定基线，新增 M09、M02、M06、M04、M05、M03、M07、K04 等确认项。
- 建议阶段：RX08 处理 M09/C01；RX09 处理 M02/M06/M04/C04；RX10 处理 M05/M03/M07/K04；RX11 处理 PPE/QDMA/WRED。
- 详细证据、源码位置和修复边界见 `research/REVIEW-TRACKER.md`。
- Clanker 上游缺少明确 LICENSE，公开分发前需确认授权。
