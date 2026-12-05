# 构建信息

## 源码与分支

- 开发分支：`dev/hg5585f-clanker`
- 固定基线：`ab2f73dc4ff240b146fde3c841212f2de0db6426`
- 目标：`airoha/an7581`，设备 `fiberhome_hg5585f-ct`
- 构建树：`/root/ponwrt-v2.1-stage1`
- 构建策略：`taskset -c 0 make -j1`
- `CONFIG_NET_AIROHA_NPU=y`
- `CONFIG_NET_AIROHA_FLOW_STATS` 未启用

## ClankerNPU

- 上游提交：`8872070fc3859fe45b41af8acc72be2553ecce71`
- 编译参数：`SOC=AN7581 WIFI=MT7916 CLANKER=1`
- 架构：`rv32imc_zicsr_zifencei` / `ilp32`
- RV32 SHA256：`79ab2cb2359f3a4d233bb4389941119143ffcbc3589d707e00adb1a95b858f67`
- DATA SHA256：`7875b2efff6da9641761f9a0222ac0f3f27031033c75bf50568cee24998fa483`
- 当前源码归档：`H:\Deepseek\5585F\build-artifacts\v21-clanker-stage2\source\clanker\clanker-stage2-source.tar.gz`
- 源码归档 SHA256：`a98e3e7b337891837efacb4f16825eee392bbda2ecf9ea545081792c78353d91`

## RX07 补丁 SHA256

- `997-net-airoha-npu-clanker-kite-mailbox-abi.patch`：`cfb195c61ffc5336aa75ea293624e5456e0d2b3ae9432e949580730251c25009`
- `135-mt76-mt7915-hif2-wed-tx-only.patch`：`cd590d10f8fdfe173ef6ae3f315ca1340f9bbc95e5118f9e329aa5b02523a275`
- `136-mt76-mt7915-rx-ring-contract.patch`：`b16058103026b3064c00fec03092d1c1dd7aebfb1bd93a81f1b07bb687ee6238`
- `137-mt7915-clanker-fix-mailbox-hwnat-init.patch`：`cc42c2f2bfa13642f4606368cb1e298a9f664e3ff40de03c3e1890a069debaa5`
- `138-mt7915-clanker-fix-driver-model.patch`：`f9bf129d282ecb314b642df81abad20d40007b323b8ada7582c60ebb298e6cde`
- `140-mt7915-stop-wed-before-full-reset.patch`：`cb9fbb85afd994f8a0142dec3e57cf949b1367963d2049b8064dee5c38b07414`

## mt76 展开源码快照

- 目录：`research/source-snapshots/mt76/`
- 上游归档：`/root/ponwrt-v2.1-stage1/dl/mt76-2026.11.26~21c0868e.tar.zst`
- 上游提交：`21c0868e12ee8a40705c83cae12d189aafad6a18`
- 构建方式：固定上游归档加软件包完整补丁集，包括 131-138 和 140。
- 完整哈希：`research/source-snapshots/mt76/SHA256SUMS`
- `mt7915/npu.c`：`33c32fe8c2a520b565b009581a7d27558d6a84c49a381b94d8b07f92d96842e2`
- 旧快照问题：曾误导出未打补丁的上游文件，现已替换并验证与上游不同。

## LuCI WED/PPE

- 上游：`https://github.com/Li-tian-suo/luci-app-wedppe.git`
- 固定提交：`f50aaae7fa5d2026d1b4ad974a322bc0bf3200ef`
- 版本：`3.0.0-r1`

## RX05 固定回退产物

- Sysupgrade SHA256：`f92a53a62df5b95baf6afbd79995dae0c53d46df0ba90474cd7007cb3f2ac333`
- Recovery SHA256：`846e949f2da78522efd97af7201a44773fcc5677303d5f016be1efe9f168b3e0`
- Git 回退点：`9d495f03f81bae12b1b8d5c349cbb8612c3ce457`

## RX07 状态

- 内核增量构建：进行中，只有日志出现 `EXIT=0` 才算成功。
- 软件包构建：待内核成功后执行。
- 完整镜像：待生成。
- 镜像 SHA256：待生成。
- RX07 tag：只有在镜像生成、内容核验且具备明确版本证据后创建。