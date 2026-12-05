# 构建信息

## 源码与分支

- 开发分支：`dev/hg5585f-clanker`
- 当前云端基线：`9e38dc3f356047fba05e4082f1c13a8845a4b006`
- 正式开发源码：`/root/ponwrt-hg5585f-clanker-dev`
- 实际构建树：`/root/ponwrt-v2.1-stage1`
- 目标：`airoha/an7581`
- 设备：`fiberhome_hg5585f-ct`
- 增量构建策略：`taskset -c 0-11 make -j12`
- `CONFIG_NET_AIROHA_NPU=y`
- `CONFIG_NET_AIROHA_FLOW_STATS` 未启用

## RX08-A 补丁

- 文件：`package/kernel/mt76/patches/139-mt76-mt7915-clanker-dual-pcie.patch`
- SHA256：`ac6ea493473e8adf48bfc27b87b5b2b1adff6d44176dd6535ba32496ce734258`
- 范围：MT7916D 双 PCIe port 2/3；Band1 HIF2 BAR0；保留 32 位地址溢出检查；增加映射日志。
- 不变项：FAST_FLAG、Host Adapter 生命周期、描述符 ABI、Radio RX Ring 1536 项、PPE/QDMA/WRED。

## RX08-A 增量构建

- 结果：`BUILD_PASS`
- 退出码：`0`
- 实测耗时：`84.26s`
- 日志：`/root/ponwrt-logs/build.latest.log`
- 日志已确认应用 `139-mt76-mt7915-clanker-dual-pcie.patch`。
- 展开源码已确认包含 port 2/3、HIF2 BAR0 和映射日志。当前离线 git 元数据已损坏，改用固定独立的审查对象库，不影响本地源码和构建缓存。

## RX08-A 模块产物

- `mt7915e.ko`
  - 路径：`/root/ponwrt-v2.1-stage1/build_dir/target-aarch64_cortex-a53_musl/linux-airoha_an7581/mt76-2026.11.26~21c0868e/mt7915/mt7915e.ko`
  - 大小：`1700976` 字节
  - SHA256：`ee807cf912189cce822d56609b2998b40100f007002daf4b598e9d0e6fd551b0`
  - vermagic：`6.18.60 SMP mod_unload aarch64`
- `kmod-mt7915e` APK
  - 路径：`/root/ponwrt-v2.1-stage1/bin/targets/airoha/an7581/packages/kmod-mt7915e-6.18.60.2026.11.26~21c0868e-r2.apk`
  - 大小：`85150` 字节
  - SHA256：`2e2934cd7d413da4f8201de57924209608a0936db334dd85827246d6e65b62c8`

## PCIe 映射

| 项目 | 当前设备值或候选值 |
| --- | --- |
| 主 PCIe 设备 | `0001:01:00.0` |
| 主 PCIe host bridge | `0x1fc20000` |
| 主 PCIe BAR0 | `0x24100000` |
| HIF2 PCIe 设备 | `0000:01:00.0` |
| HIF2 BAR0 | `0x20100000` |
| RX07 port | `1` |
| RX08-A 预期 port | `3` |
| Band0 Radio Ring | `0x241d4540` |
| RX07 Band1 Ring | `0x241d8550` |
| RX08-A 预期 Band1 Ring | `0x201d8550` |
| Radio Ring 数量 | `1536 / 1536` |

以上映射是构建时可从设备资源推导的候选映射，必须在 RX08-A 冷启动日志和设备状态中确认，不能仅凭编译结果标成实机通过。

## 源码快照

- 目录：`research/source-snapshots/rx08-a/`
- `mt76/`：来自实际展开并应用全部 mt76 补丁的构建源码。
- `mt76-package/`：正式源码中的 mt76 软件包及完整补丁集。
- `airoha-kernel/`：正式源码中的 Airoha target、DTS 和内核补丁。
- `BUILD-INPUTS.txt`：快照构建输入。
- `SNAPSHOT-SHA256SUMS`：快照文件哈希，清单 SHA256 为 `3010228eb272d238c6a409bd3ee50aa46de04973b8b60356ff81a18d1dda8cc8`。
- 快照内展开后的 `mt76/mt7915/npu.c` SHA256：`549df63b8a4a25f43b8d7195b0e3f8109c088c6295172eeebbba89c3ee39f73e`。

## ClankerNPU

- 上游提交：`8872070fc3859fe45b41af8acc72be2553ecce71`
- 编译参数：`SOC=AN7581 WIFI=MT7916 CLANKER=1`
- 架构：`rv32imc_zicsr_zifencei` / `ilp32`
- RV32 SHA256：`79ab2cb2359f3a4d233bb4389941119143ffcbc3589d707e00adb1a95b858f67`
- DATA SHA256：`7875b2efff6da9641761f9a0222ac0f3f27031033c75bf50568cee24998fa483`

## LuCI WED/PPE

- 上游：`https://github.com/Li-tian-suo/luci-app-wedppe.git`
- 固定提交：`f50aaae7fa5d2026d1b4ad974a322bc0bf3200ef`
- 版本：`3.0.0-r1`

## RX05 固定回退产物

- Sysupgrade SHA256：`f92a53a62df5b95baf6afbd79995dae0c53d46df0ba90474cd7007cb3f2ac333`
- Recovery SHA256：`846e949f2da78522efd97af7201a44773fcc5677303d5f016be1efe9f168b3e0`
- Git 回退点：`9d495f03f81bae12b1b8d5c349cbb8612c3ce457`

## 状态边界

- `BUILD_PASS`：补丁已应用，模块和 APK 已生成并核验。
- 尚待 `RUNTIME_PASS`：port/BAR 日志、双频关联、Ring 消费和回收必须在 RX08-A 实机冷启动后确认。
