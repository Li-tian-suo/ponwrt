# HG5585F / EN7581 NPU 工程变更日志

> 2026-12-07（UTC+8）补录。依据远端 Git 历史及 Actions 查询重建；不是此前逐次维护的原始记录。历史功能状态以对应提交为准，源码检查不等于编译或实机通过。范围：2026-12-06 Enceka 合并基线至 [3d804d29](https://github.com/Li-tian-suo/ponwrt/commit/3d804d293436588bf554ddd09cf4f401fe2becb6)，共 38 个提交、21 个净变更文件。更早的项目历史不在本次补录范围内。

## 1. 基线与恢复点

| 类型 | Git 提交 | 证据 / 限制 |
|---|---|---|
| 98K 合并前验证 | [5dfa5dda](https://github.com/Li-tian-suo/ponwrt/commit/5dfa5dda594c169c3fef83da8060a8dda554ad95) | [Actions 47644563845](https://github.com/Li-tian-suo/ponwrt/actions/runs/47644563845) success；2026-12-06 20:49:28 UTC+8 完成。仅证明该 integration 提交构建成功，不证明合并后 master 或实机通过。 |
| Enceka 合并 | [c539823d](https://github.com/Li-tian-suo/ponwrt/commit/c539823d87d988a4e7214dadec70308a44b01dc3) | 合并 7009a7f8 和 5dfa5dda；包含此前 HG5380A/HG5580A UBI 及 98K 优化。 |
| 98K 源码回退基线 B0 | [1a0b77a3](https://github.com/Li-tian-suo/ponwrt/commit/1a0b77a3c8a91108cdbe866932f4475663bafdf3) | SRAM patch 顺序修正后的 master；不是已验证的可刷镜像。 |
| 当前开发快照 D0 | [3d804d29](https://github.com/Li-tian-suo/ponwrt/commit/3d804d293436588bf554ddd09cf4f401fe2becb6) | 双 Provider、Host 适配及固件 r1；未完成全量编译、实机验证。 |

上游固定：Sirherobrine23/ClankerNPU `8872070fc3859fe45b41af8acc72be2553ecce71`；
MT76 固定：`21c0868e12ee8a40705c83cae12d189aafad6a18`。
目标 AN7581 + MT7916；CLANKER=0。原厂 98K 默认，不将专用二进制补丁应用于另一 Provider。

## 2. 阶段变更、依赖与验证记录

| 阶段 | 主要提交（完整 SHA 可点开） | 改动 / 依赖 | 验证与限制 |
|---|---|---|---|
| S0 主线 CI 与错误路线 | [ca4448c8](https://github.com/Li-tian-suo/ponwrt/commit/ca4448c86ebd0ab9b0175d0d7275676a7caa38d4) [c11a40f4](https://github.com/Li-tian-suo/ponwrt/commit/c11a40f475bcad46777b890506172cb697f0a0d6) [ff7a34ef](https://github.com/Li-tian-suo/ponwrt/commit/ff7a34ef404c31069a312abd5bdf11bd07aab07b) | 改 master 触发；错误接入 LibrANPU，随后停用。 | LibrANPU 工作流仅保留历史记录，不能作为有效方案。 |
| S1 固件选择与恢复 | [83e07ac8](https://github.com/Li-tian-suo/ponwrt/commit/83e07ac8f9b7a9721a430abb12436e5038be7916) [c6f4ceda](https://github.com/Li-tian-suo/ponwrt/commit/c6f4ceda07297d7a38cde5d7cc8fc96597cf6aa7) [3b46da08](https://github.com/Li-tian-suo/ponwrt/commit/3b46da08f031ef191b0454f863e65baf8da0ebe6) [7492b655](https://github.com/Li-tian-suo/ponwrt/commit/7492b6550fac7913f5b0347a4b33410a96d7ebc1) [f92f710a](https://github.com/Li-tian-suo/ponwrt/commit/f92f710a2222275951a71d395bd186897b2b76e8) [f4e07d28](https://github.com/Li-tian-suo/ponwrt/commit/f4e07d28c274593cdd7ea36c2815ea2a3bcc0595) [98e0bd93](https://github.com/Li-tian-suo/ponwrt/commit/98e0bd937cda1cce21cab717918ccb7567ab5c78) | Kconfig 互斥、固定源码构建、AN7581 文件名转换；3b46da08 使用旧树导致部分文件回退，后续恢复。记录命令 30 冲突。 | 尚无完整构建；不要单独回退恢复提交。 |
| S2 Provider Host ABI | [e8d5ee06](https://github.com/Li-tian-suo/ponwrt/commit/e8d5ee06b8a1e66250371cdd5d8c7f56cde1d16f) [92ad0bfc](https://github.com/Li-tian-suo/ponwrt/commit/92ad0bfccfbe4e4e24874fb247bd4277b035b807) [de599122](https://github.com/Li-tian-suo/ponwrt/commit/de5991222cd03129b30f6304e823ded9d36b6ad1) [4293dd2f](https://github.com/Li-tian-suo/ponwrt/commit/4293dd2f28cd832dfb722a687f0ca5ebc574d6ec) [60c0f015](https://github.com/Li-tian-suo/ponwrt/commit/60c0f0155cd301ab3596fab0185df63ae8e9384d) | 995-01 / 136，provider marker，区分 98K 与 Kite；避开已知 SET[30]、GET[10]、SET[32] 冲突。 | 补丁上下文和 hunk 多次修正；未验证全部命令语义。 |
| S3 双频、PCIe 与 CI | [e9a53764](https://github.com/Li-tian-suo/ponwrt/commit/e9a53764b43450b10277fadaf574a0d135cb176f) [318f6449](https://github.com/Li-tian-suo/ponwrt/commit/318f644965fc914d8cd703385f530b07d742709b) [077b90a4](https://github.com/Li-tian-suo/ponwrt/commit/077b90a4c22741ef6c8838924d2c3dcc82116d4b) [f2856cd8](https://github.com/Li-tian-suo/ponwrt/commit/f2856cd87eb4484211080558470d3e95c2d38f27) [5e0f43d0](https://github.com/Li-tian-suo/ponwrt/commit/5e0f43d01c02055bb1ec07c73d54102882ca2696) | 136-z、138、141；768/1536 Ring 分离，HIF2、DBDC model 2；rootfs 固件成对检查。 | 当时对 npu.c、dma.c、mt7915.h 的 93 个 hunk 做了文本上下文应用检查；不是编译。 |
| S4 DT 内存布局 | [402ede89](https://github.com/Li-tian-suo/ponwrt/commit/402ede89ca028365a54b39b44b74109ac31e099d) | 4 个实验 DTB、24 MiB packet pool、DT/marker 匹配、image 规则及 CI 检查。 | 新区间设计未经过 dtc/完整构建/实机核验。 |
| S5 RX/BA | [78fda9cd](https://github.com/Li-tian-suo/ponwrt/commit/78fda9cd557b47c0a8d908532130182ccf0c7185) [3648c5cd](https://github.com/Li-tian-suo/ponwrt/commit/3648c5cdee186a4cfac85419aad2f663694bdf1c) | 142 + 995-01；24 字节描述符长度、3500 字节复制上限、分片、BA 预留池及地址边界。 | 当时两份补丁 20 个 hunk 计数检查；语义与缓存一致性仍待验证。 |
| S6 DMA 生命周期 | [78173985](https://github.com/Li-tian-suo/ponwrt/commit/78173985d369a74e80c66ee354d277039b742d29) | 143；双队列预检、部分发布失败时保留 DMA、停止改为尽力 Force-to-CPU。 | 4 个 hunk 格式检查；无可靠 DMA drain ACK，停止后重启整机。 |
| S7 PPE 诊断 | [d3c03559](https://github.com/Li-tian-suo/ponwrt/commit/d3c035599cd38d6268d0ff6d2fa731c6d796b282) | 144；Word 2 原始计数、Provider、metadata_available 与 Flow Learning 能力显示。 | npu.c 累计 90 个 hunk 文本上下文匹配；未接通完整 FOE hash/CRSN。 |
| S8 手动 CI | [385eaf57](https://github.com/Li-tian-suo/ponwrt/commit/385eaf579556a35db93ba028c39fddb7e6b8ea1b) | 移除 push master 自动触发。 | 当时提交新增 Actions 0；旧队列不因该提交自动取消。 |
| S9 固件 r1 | [3d804d29](https://github.com/Li-tian-suo/ponwrt/commit/3d804d293436588bf554ddd09cf4f401fe2becb6) | 本地源码补丁 001，TDMA 长度下溢、Buffer ID、4 KiB 边界、最小帧补齐；构建缓存 r1、补丁 SHA256 校验。 | 10/10 JS 边界逻辑模拟；非编译后的固件测试。新增 Actions 0。 |

## 3. 当前已知问题与放行条件

- P0：完整内核/MT76/DTB 补丁应用和双 Provider 编译尚未验证；不能把上述历史的部分静态检查累计视作当前整树测试。
- P0：固件 TDMA 多核同步、Fast Pipeline 发布/消费顺序、Buffer ID 回收和异常分片仍待审计。
- P0：停止后的 DMA/无线 PCIe 访问是否完全停止未证实，禁止宣称可热重载；审计初始化失败及所有资源所有权。
- P0：确认新 DTB 的全局 reserved-memory 无重叠、实际 DRAM 覆盖及 initramfs/rootfs 固件 marker 可见性；核对实际编译后的地址与固件 ABI。
- P1：PPE FOE hash/CRSN 的完整元数据未建立；现有实验 Provider 的 Host Flow Learning 标为 unsupported。不能据此宣称全部有线 PPE 关闭或无线硬件加速成功。
- P1：BA/BAR、授权、PN/重放、IPv4/IPv6/PPPoE、Intra-BSS 需要独立验证。
- P2：LuCI Provider 和能力监控尚未接入。
- 上游整体再分发许可未确认，不发布实验 BIN 至公共 Release，直到核实授权。
- 云编译手动触发，先集中修 Bug，再审查通过后分别验证两套 Provider。刷机、寄存器试错、EEPROM/factory 写入及流量测试不属于当前工作。

## 4. 回退手册

### A. 仅关闭实验 Provider

在 menuconfig 选择原厂 98K，确保 `CONFIG_AIROHA_MT7916_NPU_VENDOR_98K=y` 且另一选项关闭，恢复三项原厂 guard（默认 y），重新生成配置、核对 DTB 与 firmware pair/marker。仅切换 Provider 不等于回退全部 Host 补丁；新镜像仍需验证。不要混用 BIN、DTB、marker。

### B. 对照历史源码（不修改 master）

先检查本地工作区并获取远端最新历史。使用 detached worktree，避免覆盖当前构建树：

```sh
git status --short
git fetch origin master
git worktree add --detach ../ponwrt-98k-baseline 1a0b77a3c8a91108cdbe866932f4475663bafdf3
```

若需要实际已构建过的 integration 源码，使用上表 5dfa5dda 而非 B0。旧工作流可能含自动触发；不要推送其历史配置。不得将旧产物直接当作当前可刷版本。

### C. 回退单次改动或整个适配阶段

先检查 `git show <SHA>`、`git log --oneline <SHA>..origin/master` 和 `git diff <SHA> origin/master`。有后续依赖的补丁应按逆序成组撤回；回退前必须确认无其他人的变更被覆盖。使用 `git revert --no-commit <SHA>` 在本地审查，存在冲突则解决或 `git revert --abort`。不要使用 force push、reset --hard 或盲目 revert 全部 38 个提交。历史 S8 手动 CI 必须保留，防止回退后自动启动构建。完成逆向 diff、重新记录日志、得到确认后再提交回退。这里未实际执行任何回退。

### D. 固件回退

必须核验设备型号、刷机格式、原有可恢复固件的 SHA256/MD5、大小和恢复路径；源码提交不是固件备份。未确认可恢复产物前不刷机。保留 UBI/ITB 设备规则，不改 EEPROM/factory。用户批准每次刷机前，先报告改动、方式和风险。

## 5. 完整 Git 提交账本

时间均为 UTC，按从旧到新排序。链接含完整 SHA；父提交列用于追溯。提交主题来自 Git，保留历史错误命名。阶段表不重复罗列所有修正偏移的提交，以下账本覆盖全部 38 个提交。

| UTC 时间 | 提交 | 父提交（短 SHA） | Git 原始提交主题 |
|---|---|---|---|
| 2026-12-06 16:32:13 | [ca4448c8](https://github.com/Li-tian-suo/ponwrt/commit/ca4448c86ebd0ab9b0175d0d7275676a7caa38d4) | `1a0b77a3` | ci: run HG5585F 98K validation on master |
| 2026-12-06 16:36:49 | [c11a40f4](https://github.com/Li-tian-suo/ponwrt/commit/c11a40f475bcad46777b890506172cb697f0a0d6) | `ca4448c8` | ci: add isolated pinned LibrANPU firmware builds |
| 2026-12-06 16:54:49 | [ff7a34ef](https://github.com/Li-tian-suo/ponwrt/commit/ff7a34ef404c31069a312abd5bdf11bd07aab07b) | `c11a40f4` | ci: retire unintended LibrANPU workflow |
| 2026-12-06 16:57:33 | [83e07ac8](https://github.com/Li-tian-suo/ponwrt/commit/83e07ac8f9b7a9721a430abb12436e5038be7916) | `ff7a34ef` | firmware: select vendor 98K or experimental Sirherobrine23/ClankerNPU |
| 2026-12-06 17:09:49 | [c6f4ceda](https://github.com/Li-tian-suo/ponwrt/commit/c6f4ceda07297d7a38cde5d7cc8fc96597cf6aa7) | `83e07ac8` | fix(npu): match Sirherobrine23 firmware output names |
| 2026-12-06 17:10:48 | [3b46da08](https://github.com/Li-tian-suo/ponwrt/commit/3b46da08f031ef191b0454f863e65baf8da0ebe6) | `c6f4ceda` | mt76: document dual MT7916 NPU firmware ABI paths |
| 2026-12-06 17:33:12 | [7492b655](https://github.com/Li-tian-suo/ponwrt/commit/7492b6550fac7913f5b0347a4b33410a96d7ebc1) | `3b46da08` | fix(npu): restore provider selection and validation workflow |
| 2026-12-06 17:33:15 | [f92f710a](https://github.com/Li-tian-suo/ponwrt/commit/f92f710a2222275951a71d395bd186897b2b76e8) | `7492b655` | fix(npu): restore provider selection and validation workflow |
| 2026-12-06 17:33:28 | [f4e07d28](https://github.com/Li-tian-suo/ponwrt/commit/f4e07d28c274593cdd7ea36c2815ea2a3bcc0595) | `f92f710a` | fix(npu): restore pinned Sirherobrine23 firmware builder |
| 2026-12-06 17:35:02 | [98e0bd93](https://github.com/Li-tian-suo/ponwrt/commit/98e0bd937cda1cce21cab717918ccb7567ab5c78) | `f4e07d28` | docs(npu): record confirmed Kite mailbox command collision |
| 2026-12-06 17:50:11 | [e8d5ee06](https://github.com/Li-tian-suo/ponwrt/commit/e8d5ee06b8a1e66250371cdd5d8c7f56cde1d16f) | `98e0bd93` | fix(npu): select MT7916 host ABI from firmware provider marker |
| 2026-12-06 17:50:51 | [92ad0bfc](https://github.com/Li-tian-suo/ponwrt/commit/92ad0bfccfbe4e4e24874fb247bd4277b035b807) | `e8d5ee06` | fix(mt76): skip Kite SET_WAIT command 30 collision |
| 2026-12-06 17:51:33 | [c25701f0](https://github.com/Li-tian-suo/ponwrt/commit/c25701f0095bc8328fe23f70939c59260b84b892) | `92ad0bfc` | fix(npu): correct provider patch hunk offsets |
| 2026-12-06 17:51:37 | [2f7ef726](https://github.com/Li-tian-suo/ponwrt/commit/2f7ef7266324619ad33091b80343de23ebfe7016) | `c25701f0` | fix(mt76): correct Kite ABI patch hunk counts |
| 2026-12-06 17:52:01 | [e0e5f869](https://github.com/Li-tian-suo/ponwrt/commit/e0e5f86948066eb7a7a264ffd15e8c11755d8159) | `2f7ef726` | fix(firmware): ship explicit MT7916 NPU provider identity |
| 2026-12-06 17:52:13 | [de599122](https://github.com/Li-tian-suo/ponwrt/commit/de5991222cd03129b30f6304e823ded9d36b6ad1) | `e0e5f869` | fix(firmware): add provider marker to MT7916 firmware package |
| 2026-12-06 17:52:51 | [4293dd2f](https://github.com/Li-tian-suo/ponwrt/commit/4293dd2f28cd832dfb722a687f0ca5ebc574d6ec) | `de599122` | docs(npu): document provider marker and Kite ABI guards |
| 2026-12-06 17:55:57 | [47e757aa](https://github.com/Li-tian-suo/ponwrt/commit/47e757aad9055d0ad1f8ed20024f1569059152c1) | `4293dd2f` | fix(mt76): align Kite ABI patch offsets after 98K pipeline patch |
| 2026-12-06 17:56:11 | [c7a29848](https://github.com/Li-tian-suo/ponwrt/commit/c7a2984849f5a1c71caf41660972ccffe4e73fa8) | `47e757aa` | fix(mt76): correct cumulative Kite patch offsets |
| 2026-12-06 18:01:18 | [e9a53764](https://github.com/Li-tian-suo/ponwrt/commit/e9a53764b43450b10277fadaf574a0d135cb176f) | `c7a29848` | fix(mt76): preserve Kite RX ring size and dual-PCIe routing |
| 2026-12-06 18:02:02 | [c3442c50](https://github.com/Li-tian-suo/ponwrt/commit/c3442c5063c4d48ae361da89bf3fe6885ead3620) | `e9a53764` | docs(npu): document Kite ring size and HIF2 routing |
| 2026-12-06 18:02:13 | [cec08a2a](https://github.com/Li-tian-suo/ponwrt/commit/cec08a2a09d0b94c29bd4a7f0b1af5ad7c40ea27) | `c3442c50` | docs(mt76): clarify provider-specific RX ring limits |
| 2026-12-06 18:04:20 | [b45f37f8](https://github.com/Li-tian-suo/ponwrt/commit/b45f37f8382c1daf8141433e16581b3b64c9a3b7) | `cec08a2a` | fix(mt76): align Kite HIF2 patch context |
| 2026-12-06 18:05:17 | [60c0f015](https://github.com/Li-tian-suo/ponwrt/commit/60c0f0155cd301ab3596fab0185df63ae8e9384d) | `b45f37f8` | fix(npu): declare MT7916 provider marker firmware dependency |
| 2026-12-06 18:05:33 | [a2fdf987](https://github.com/Li-tian-suo/ponwrt/commit/a2fdf987c74c8b3b37a2e36b5523796e37ff804b) | `60c0f015` | fix(mt76): correct dual-PCIe patch hunk count |
| 2026-12-06 18:06:12 | [e4927211](https://github.com/Li-tian-suo/ponwrt/commit/e4927211262c74d68f8af67f6f5bc7fe8c0d4162) | `a2fdf987` | docs(mt76): clarify dual-PCIe port mapping for both providers |
| 2026-12-06 18:12:31 | [318f6449](https://github.com/Li-tian-suo/ponwrt/commit/318f644965fc914d8cd703385f530b07d742709b) | `e4927211` | fix(mt76): preserve Kite prototype through intra-BSS patch |
| 2026-12-06 18:12:59 | [dc704ae9](https://github.com/Li-tian-suo/ponwrt/commit/dc704ae9088f47ae05302e92ef40d2723478ffab) | `318f6449` | fix(mt76): adjust intra-BSS patch offset after Kite helper |
| 2026-12-06 18:15:10 | [077b90a4](https://github.com/Li-tian-suo/ponwrt/commit/077b90a4c22741ef6c8838924d2c3dcc82116d4b) | `dc704ae9` | ci(npu): verify firmware package provider marker |
| 2026-12-06 18:15:26 | [f2856cd8](https://github.com/Li-tian-suo/ponwrt/commit/f2856cd87eb4484211080558470d3e95c2d38f27) | `077b90a4` | fix(ci): write provider marker artifact with newline |
| 2026-12-06 18:25:34 | [5e0f43d0](https://github.com/Li-tian-suo/ponwrt/commit/5e0f43d01c02055bb1ec07c73d54102882ca2696) | `f2856cd8` | fix(npu): correct Kite DBDC probe and validate installed firmware pair |
| 2026-12-06 18:31:55 | [402ede89](https://github.com/Li-tian-suo/ponwrt/commit/402ede89ca028365a54b39b44b74109ac31e099d) | `5e0f43d0` | fix(npu): reserve separate Kite packet pool and enforce DT provider match |
| 2026-12-06 18:35:26 | [78fda9cd](https://github.com/Li-tian-suo/ponwrt/commit/78fda9cd557b47c0a8d908532130182ccf0c7185) | `402ede89` | fix(mt76): decode Kite RX descriptor lengths and preserve reserved BA pool |
| 2026-12-06 18:37:05 | [3648c5cd](https://github.com/Li-tian-suo/ponwrt/commit/3648c5cdee186a4cfac85419aad2f663694bdf1c) | `78fda9cd` | fix(npu): validate Kite reserved DMA ranges before boot |
| 2026-12-06 18:39:54 | [78173985](https://github.com/Li-tian-suo/ponwrt/commit/78173985d369a74e80c66ee354d277039b742d29) | `3648c5cd` | fix(mt76): guard Kite partial DMA ring publication and stop |
| 2026-12-06 18:42:56 | [d3c03559](https://github.com/Li-tian-suo/ponwrt/commit/d3c035599cd38d6268d0ff6d2fa731c6d796b282) | `78173985` | mt76: expose Kite RX metadata capability and diagnostic counters |
| 2026-12-06 18:45:03 | [385eaf57](https://github.com/Li-tian-suo/ponwrt/commit/385eaf579556a35db93ba028c39fddb7e6b8ea1b) | `d3c03559` | ci: run HG5585F validation only on manual dispatch |
| 2026-12-06 18:47:41 | [3d804d29](https://github.com/Li-tian-suo/ponwrt/commit/3d804d293436588bf554ddd09cf4f401fe2becb6) | `385eaf57` | fix(npu): bound Kite firmware TDMA lengths and isolate patched build cache |

## 6. 净变更文件清单（B0 → D0）

[完整比较](https://github.com/Li-tian-suo/ponwrt/compare/1a0b77a3c8a91108cdbe866932f4475663bafdf3...3d804d293436588bf554ddd09cf4f401fe2becb6)

| 路径 | 状态 | 行数变化 |
|---|---|---|
| `.github/workflows/hg5585f-98k-validation.yml` | modified | +70/-7 |
| `.github/workflows/libranpu-build.yml` | added | +10/-0 |
| `docs/hg5585f-npu-provider.md` | added | +167/-0 |
| `package/firmware/airoha-en7581-mt7916-npu-firmware/Makefile` | modified | +48/-6 |
| `package/firmware/airoha-en7581-mt7916-npu-firmware/patches-sirherobrine23/001-an7581-kite-tdma-length-bounds.patch` | added | +63/-0 |
| `package/kernel/mt76/patches/134-mt76-mt7915-adapt-npu-rx-for-airoha-98k.patch` | modified | +15/-6 |
| `package/kernel/mt76/patches/136-mt76-mt7915-skip-kite-mailbox-collisions.patch` | added | +57/-0 |
| `package/kernel/mt76/patches/136-z-mt76-mt7915-kite-dual-pcie-and-ring-size.patch` | added | +48/-0 |
| `package/kernel/mt76/patches/138-mt76-mt7915-watch-one-npu-ppe-hash.patch` | modified | +2/-2 |
| `package/kernel/mt76/patches/141-mt76-mt7915-direct-intra-bss-ppe-offload.patch` | modified | +3/-2 |
| `package/kernel/mt76/patches/142-mt76-mt7915-kite-rx-descriptor-and-ba-pool.patch` | added | +185/-0 |
| `package/kernel/mt76/patches/143-mt76-mt7915-kite-ring-publish-lifetime.patch` | added | +105/-0 |
| `package/kernel/mt76/patches/144-mt76-mt7915-kite-ppe-capability-and-rx-diagnostics.patch` | added | +52/-0 |
| `scripts/build-sirherobrine23-npu.sh` | added | +37/-0 |
| `target/linux/airoha/dts/an7581-fiberhome-hg5585f-ct-kite.dts` | added | +3/-0 |
| `target/linux/airoha/dts/an7581-fiberhome-hg5585f-ct-usb-sfp-kite.dts` | added | +3/-0 |
| `target/linux/airoha/dts/an7581-fiberhome-hg5585f-cu-kite.dts` | added | +3/-0 |
| `target/linux/airoha/dts/an7581-fiberhome-hg5585f-cu-usb-sfp-kite.dts` | added | +3/-0 |
| `target/linux/airoha/dts/an7581-fiberhome-hg5585f-kite.dtsi` | added | +19/-0 |
| `target/linux/airoha/image/an7581.mk` | modified | +4/-4 |
| `target/linux/airoha/patches-6.18/995-01-net-airoha-npu-mt7916-provider-id.patch` | added | +180/-0 |

## 7. 后续记录模板（每次代码提交同步更新）

### YYYY-MM-DD / 变更编号 / 简短标题
- Base: 完整父提交 SHA；关联需求或缺陷；目标板和 Provider；固定上游版本。
- Root cause: 证据及定位（文件/函数/行/协议字段）；未经证实的假设单独标注。
- Changes: 精确文件路径、补丁编号、修改前后行为、依赖及影响范围（含原厂 98K）。
- Verification: 实际命令/方法、结果、日志或 Actions 链接；未运行的项目明确列出。
- Rollback: 回退范围和顺序、配置/固件配对要求、已知副作用。
- Status: draft / static-checked / build-passed / hardware-validated / blocked；每个 Provider 独立记录。
- Commit: 本记录随代码同一提交保存，完整 SHA 由 Git 历史提供（避免提交自引用）；下一阶段可补上对应链接。

## 8. 后续工程记录

### 2026-12-07 / S10 / Fast Pipeline 所有权交接（r2）
- Base: `225201bda6d2fd56ee7a0176c710bcc03833c856`；目标 HG5585F AN7581/MT7916，Sirherobrine23/ClankerNPU 固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Root cause: `npu_wifi_rx.c:776-779,856-859`（固定上游），消费者先写空 ID 再清长度，生产者可能在中间接管槽位；新长度可被旧消费者覆盖。volatile 不提供跨 hart 硬件排序。上游 `npu_wifi_init.c:179-184` 已将锁 10/11 分配给 Wi-Fi 队列，不能直接挪用。
- Changes: 新增 `package/firmware/airoha-en7581-mt7916-npu-firmware/patches-sirherobrine23/002-an7581-kite-pipeline-ownership.patch`；生产者读空 ID 后 acquire fence，写长度后 release fence 才发布 ID；消费者读 ready ID 后 acquire，清长度并 release 后才发布空 ID。保留 r1 补丁 001。构建脚本、固件包 Makefile、手动 CI 同步切换 r2 缓存，按固定顺序校验两个源码补丁 SHA256；PKG_RELEASE 8→9；更新架构文档。原厂 98K 二进制、三项 guard、DTB 及 Host 代码均不改。
- Verification: 两个修改块均在固定上游源码中唯一精确匹配；补丁 001 涉及其他源文件，不改变本补丁上下文。JS 顺序一致性模型枚举两组写操作的 6 种交错：旧实现合法交错 3 种，2 种可清零新长度；修复后合法交错 1 种，0 种出现该竞争。此为逻辑模型，不是 RV32 编译、弱内存模型证明或实机测试。手动触发保持不变。
- Rollback: 单独回退 S10 提交（含补丁 002、缓存 r2、manifest、包版本、CI 路径和文档）；恢复 r1 构建规则并重新生成固件，不能混用缓存，禁止强推。原厂 98K 仍为默认。
- Status: static-checked（仅上述源码/模型检查）；实验 Provider 完整编译、缓存一致性、TDMA 多核锁、Fast Flag 运行中切换及实机尚待验证。原厂 98K 未重新编译。
- Commit: 本记录与代码同一原子提交；以 Git 历史为准。

### 2026-12-07 / S11 / TDMA 多核提交保护（r3）
- Base: `c3e28272b092d3ea9899668f4159729ff9b39bbb`；上游 `8872070fc3859fe45b41af8acc72be2553ecce71`；HG5585F AN7581/MT7916，实验 Provider。
- Root cause: `npu_tdma.c:685-745` AN7581 实现无生产者锁，BA mailbox 与 RX hart 可能竞争 sw_idx。上游另一 Kite 路径使用 mutex 0（565-566）；源代码锁占用审查未发现 AN7581 Kite 的其他明确使用者，10/11 已用于 Wi-Fi 队列。硬件锁语义仍待验证。
- Changes: 新增 `package/firmware/airoha-en7581-mt7916-npu-firmware/patches-sirherobrine23/003-an7581-kite-tdma-serialize.patch`。先保存并清 MIE，检查锁 0 获取结果；获取后再读取 sw_idx，限制软/硬索引在 Ring 范围，所有持锁错误路径统一 unlock；加 fence 保护 DMA 描述符所有权、doorbell 和生产者索引，退出恢复原 MIE；避免锁内 printf。构建脚本、固件 Makefile、手动 CI 统一 r3、三补丁 manifest，PKG_RELEASE 9→10。原厂 98K 路径、DTB、Host 不改。
- Verification: 从固定上游精确应用 001 中 npu_tdma.c 的 1 个 hunk，再按实际源码生成 003；002 只修改 npu_wifi_rx.c。静态控制流检查：4 个持锁错误跳转指向唯一 unlock，1 个获取失败跳过 unlock；无云编译。未运行 RV32 编译、实际锁争用、DMA、时延及实机测试。
- Rollback: 成组 revert 本次 S11 提交，恢复 r2 三处构建路径、两补丁 manifest 及 Release 9；不得混用 r2/r3 BIN。保留手动 CI。
- Status: static-checked（有限源码及控制流）；硬件锁与中断时延、BA 路径递归风险、缓存一致性仍待验证。锁竞争可能增加丢包，满环重试持锁可能增加延迟。原厂 98K 未重新编译。
- Commit: 与代码同一提交，Git 历史提供完整 SHA。

### 2026-12-07 / S12 / RX、Host 队列及 Buffer 所有权（r4）
- Base: `236a10d0b02a7bd0cd1b732704baa7efb7d0f99c`；上游 `8872070fc3859fe45b41af8acc72be2553ecce71`；HG5585F AN7581/MT7916 实验 Provider。
- Root cause: 上游 npu_wifi_rx.c 492–625 未限制 RX 整圈扫描，分片 count 截断、替换 buffer 入队失败泄漏、refill 使用 NPU VA；BA TID/BSS 可能越界，reorder 分配失败丢失 ID。npu_wifi_fwd.c 84–163 在发布后读已转移 buffer；异常非末片可能停留在同一槽。npu_hostadpt.c 32–51 只等待一个 ring；npu_tdma.c 859–891 无 ID 所有权检查。
- Changes: 004 `004-an7581-kite-rx-ba-bounds.patch` RX/BA 边界及回收；005 `005-an7581-kite-host-queue-ownership.patch` Host 转发、发布屏障、ring 边界、真实复制长度；006 `006-an7581-kite-bufid-ownership.patch` 共享 mutex 28、MIE 与 ID bitmap；构建脚本/固件包/手动 CI 统一 r4 和六补丁 manifest，PKG_RELEASE 10→11。原厂 98K 路径不改。
- Verification: 五个固定上游文件按序应用前置 5 个 hunk，新增 004/005/006 分别 9/6/2 个 hunk，均唯一精确匹配且完整文本回读一致。4-ID 软件池逻辑模型遍历 1248 个可达状态、3264 次合法转移及 5040 次拒绝非法/重复归还，无重复分配。前两次预提交分别因缩进及重复上下文中止、未写远端；本次使用实际源码及扩大上下文生成 diff。仅源码与模型检查，非 RV32 编译或实机。
- Risks/open: 700 B 新 BSS 尚未验证链接余量；共享锁失败可能保留 ID 导致容量下降；真实锁/中断/缓存语义待验证。BA 并发、完整分片一致性、DMA timeout、RX 初始化部分失败及 SET_DESC ACK 传播仍需处理，PPE hash/CRSN 未接通。
- Rollback: 整组 revert S12（004–006、r4 缓存、六补丁 manifest、Release 11、CI 路径及文档），恢复 r3 并重建匹配固件；保留手动 CI，不混用缓存、不强推。
- Status: static-checked（限以上检查）；未执行完整编译、硬件测试或刷机。
- Commit: 与代码同一原子提交。

### 2026-12-07 / S13 / 初始化事务、SRAM 与分片完整性（r5）
- Base: `92d386bff9ceff856fefd4dd87813eb620370dc4`；上游 `8872070fc3859fe45b41af8acc72be2553ecce71`；HG5585F AN7581/MT7916，Sirherobrine23/ClankerNPU。
- Root cause: npu_wifi_init.c 原 RX init 逐项分配并写描述符、重复初始化直接释放旧 ID；npu_wifi_kite.c SET_DESC 无条件返回 1；共享 Pipeline 每频段清零。npu_sram.c 容量检查使用 AND 且只验证起点、忽略锁返回。npu_wifi_fwd.c 分片只检查部分序号，不核对总长度，重试耗尽仍提交后续片；npu_wifi_rx.c 短描述符和长度下溢。
- Changes: 007 `007-an7581-kite-rxd-init-transaction.patch`，全量预分配后发布，失败只尝试归还未发布 ID，持久 published 标志拒绝重复初始化，队列及计数器判空、SET_DESC 返回真实失败、Pipeline 初始化一次。008 `008-an7581-sram-allocation-bounds.patch`，锁返回、记录数与对齐末端检查。009 `009-an7581-kite-rx-chain-integrity.patch`，完整片数/序号/总长/片长/ID 检查，保留下一帧首片，重试耗尽停止后续提交，RX 短包与长度校验。脚本/包/手动 CI 同步 r5、九补丁 manifest，PKG_RELEASE 11→12；原厂 98K 不改。
- Verification: 固定上游七个受影响文件应用相关前置 13 个 hunk，新补丁 007/008/009 分别 9/1/2 个 hunk，逐段唯一匹配、计数及修改后完整文本一致。JS 逻辑模型：1537 个 RX 分配结果（含全部失败位置及成功），9/9 SRAM 边界，10/10 分片用例。模型不等同真实 C 执行；未重新检查不受影响文件的全部前置补丁。无 RV32 编译/实机测试。
- Risks/open: void buf_id_free 不能证明归还成功；SRAM 已分配块保留，失败后可重用但不能保证全部初始化路径安全。重复发布被拒绝、须整机重启。已提交的 Host 分片前缀无法撤回；DMA timeout/drain、完整 BA 链表锁、PPE 元数据、SRAM/链接容量及跨核一致性仍需验证。没有恢复自动 CI。
- Rollback: 整组 revert S13（007–009、r5/九补丁 manifest、Release 12、手动 CI 路径、技术及变更日志）；恢复 r4 后重建匹配 pair，不混用缓存，不强推。
- Status: static-checked（仅所述检查）；两套 Provider 完整构建与实机均未重新验证。
- Commit: 与代码同一原子提交。

### 2026-12-07 / S14a / Reorder 节点池所有权（r6）
- Base: `08a006a89085d2a5abe5d03875158dc1326b9623`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: 010 使用共同 mutex 8、保存恢复 MIE、检查获取失败、内存屏障、主/次节点池独立 ownership bitmap、地址与索引边界、拒绝重复归还。显式返回 pool_type。同步 r6、十补丁 manifest、PKG_RELEASE 13、手动 CI 路径；原厂 98K 不改。
- Verification: 上游源文件精确匹配新增 hunk；4 节点 ring 模型 1248 个状态、3264 次合法转移，无重复分配或合法归还被拒。004 的 BA hunk 在此段之后。未执行 RV32 编译、链接或实机验证。
- Risks/open: 额外 bitmap 约 876 B（取决于实际池常量），锁失败保留节点，容量可能下降；需确认初始化仅一次、实际变量类型、IRQ/锁顺序及 BSS 余量。BA entry/BAR/timeout 原子性尚未修复。
- Rollback: 整组 revert S14a，恢复 r5/九补丁 manifest/Release 12，重新生成匹配 firmware pair，不混用缓存。

### 2026-12-07 / S14b-1 / BA 节点生命周期（r7）
- Base: `be363cb483cdc0f51a314ba7a7f769613f7b52cc`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: 011 修复 MPDU 归还前残留 A-MSDU continuation 指针、重用节点未清零 MSDU count、计数下溢、零窗口滑动不前进。同步 r7、十一补丁 manifest、Release 14 和手动 CI 路径。原厂 98K 不改。
- Verification: 相关两个上游文件按序精确重放 14 个前置 hunk，新增四个 hunk 完整文本回读一致；27 个计数/引用模型用例。未执行 C/RV32 编译或硬件测试。
- Risks/open: 仅修复节点生命周期；BAR/Timeout/Reset/RX 完整事务锁尚未解决，当前加锁失败与并发风险仍存在。零窗口回 Host 不等于 BA 状态恢复。不要将 r7 视作硬件可用证明。
- Rollback: 整组 revert 本提交，恢复 r6/十补丁 manifest/Release 13，重建匹配固件 pair。

### 2026-12-07 / S14b-2 / BA 事务锁（r8）
- Base: `dda0fbcb170966b1b96c358afc7a5019aa29a86e`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: 012 将 RX/Timeout/flush/BAR/Reset/ADDBA 统一为固定 mutex 5，保存恢复 MIE，锁失败 RX 回 Host、Mailbox 返回失败；内部 helper 禁止再次获取 BA 锁。统一索引，检查 band，已发布 RX 后拒绝 DBDC 模式变化；双核 fast path 回通用分类。移除持 BA 锁的节点诊断 printf。同步 r8、十二补丁 manifest、Release 15。98K 不变。
- Verification: 五个文件精确重放 25 个相关前置 hunk、五个新 hunk，完整文本一致；检查旧 helper 调用消除及 RX/INIT 不再直接获取 BA 锁。未执行真实 C/RV32 编译或实机测试。
- Risks/open: 全局锁串行化可能增加 Host fallback 和丢包，转发及多节点 flush 持锁、IRQ latency、跨核 cache/lock、初始化发布顺序及 Host 对失败 ACK 的处理待验证；仅针对固定 AN7581/MT7916 构建。未声称完整无竞争。
- Rollback: 整组 revert，恢复 r7/十一补丁 manifest/Release 14，重建匹配 firmware pair。

### 2026-12-07 / S15a / Host DMA 超时隔离（r9）
- Base: `5796dd75813c7fd565e9b77fd3406ca25c69e228`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: 013 为 AN7581/MT7916 同步 Host channel 3 增加 100000 次有界轮询、清除陈旧完成状态、超时锁存停用；未确认完成返回 -2，不发布描述符、不推进 Host index、不归还当前 source ID、不重试不确定传输；后续未启动的包可安全丢弃。检查整帧 Host queue 获取锁失败。保留通用/异步 DMA。同步 r9、十三补丁 manifest、Release 16；98K 不变。
- Verification: 四个相关文件重放 15 个前置 hunk，3 个新 hunk 文本重放一致；35 个逻辑模型用例。未执行 C/RV32 编译或实机验证。
- Risks/open: 假定 channel 3 唯一 core-3 消费者、启动时空闲、完成状态 W1C；需硬件验证。轮询预算非实测时间；超时后 Host RX 不能继续，隔离 ID 不自动回收，需完整复位（不是单独重启软件）。已发布分片前缀不能撤回。Host 初始化等待、完整生产者锁/IRQ 与 TDMA drain 尚待审查。
- Rollback: 整组 revert 恢复 r8/十二补丁 manifest/Release 15，重建匹配 pair。

### 2026-12-07 / S15b / TDMA 初始化及 Host queue 防护（r10）
- Base: `c6764c99fc4eae40e357c1fefb30975006db23ba`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: 014 拒绝空 TDMA ring 分配后继续设置 DMA，启用前 fence；提交检查 packet buffer base，TDMA/Host 统计地址检查；Host 整帧生产者保存恢复 MIE 避免 PPE ISR 同 hart 重入 mutex 10，检查 queue base/index、ready flag 和消费边界。同步 r10、十四补丁 manifest、Release 17；98K 不变。
- Verification: 三文件精确重放 14 个相关前置 hunk、新增 3 个 hunk，文本一致。未执行 C/RV32 编译或硬件测试。
- Risks/open: TDMA PPE return 的陈旧/重复事件仍不能凭 ID bitmap 证明代际所有权；不猜测硬件 drain/reset 或 FOE hash/CRSN。Host 初始等待保留以避免未经验证的启动时序回归；运行时 DMA 超时由 013 隔离。实际 IRQ/锁顺序、SRAM/BSS、ABI 与性能待编译和实机验证。
- Rollback: 整组 revert，恢复 r9/十三补丁 manifest/Release 16 并重建匹配 pair。

### 2026-12-07 / S16 / 静态审查收尾与编译门禁（r10 不变）
- Base: `054550bb28154e40e17e5eb4e6919f449639539e`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。
- Changes: build script 增加 --check-only（固定上游、逐补丁 git apply --check/apply，退出前不编译、不更新缓存），检查 Makefile 的有序 manifest 和 upstream SHA；真实构建增加 ELF __stack_base/__stack7 地址及 8×16KiB stack extent 校验。固件源码、Provider、Release、r10 缓存内容不改；手动 CI 不改。
- Verification: 从十个原始 Git 提交取回完整 001–014 新增补丁，核对新增文件行数；十个固定上游源文件按顺序精确重放 50/50 hunk，核对旧/新行数及唯一上下文；旧 BA helper 不再出现；全量 manifest 14/14、r10 三处一致、CI 仅 workflow_dispatch。reorder index 全部为 u16，匹配 010 指针类型。SRAM 表全部列出区域按 32 字节上取整 417824 B/491520 B（理论余量 73696 B，不含未列出的默认区；不是运行时占用）。
- PPE/ABI: 复核 144 MT76 patch，Kite metadata_available=0、flow_learning=unsupported；无已验证 FOE hash/CRSN 传递，不引入推测映射。24MiB pkt reserve 覆盖 5600×4096 B，98K 默认选项保留。不可据此宣称完整 Wi-Fi PPE 流学习实现。
- Gate: 静态阶段结束。下一步先运行 --check-only 和单独 RV32 build，再验证两种 OpenWrt provider；真实 git apply/编译、链接空间、Host ACK、IRQ/DMA/PPE 返回代际和硬件行为尚未验证。本次未执行新脚本、未启动 CI、未刷机。
- Rollback: revert 本审查/脚本提交，无需改变固件 r10 manifest。

### 2026-12-07 / S17 / 独立 RV32 验证入口（r10 不变）
- Base: `1212c433c138c8c291ceb8ab53fd9c940f5d746d`。
- Changes: 新增 `.github/workflows/hg5585f-npu-rv32.yml` 手动 workflow，仅固定上游补丁检查及裸机 AN7581/MT7916 RV32 编译链接，不运行 feeds、OpenWrt 或刷机；支持 check_only，默认完整 RV32 验证。只上传源码提交、patch manifest、工具链版本、编译日志、二进制长度及 SHA256，不发布二进制。
- Verification: workflow 文本检查确认仅 workflow_dispatch，默认不自动排队；核对现有 build script 的 --check-only 与输出缓存目录格式。当前本地环境无 GitHub DNS、无 GNU RV32 交叉工具链，未能执行真实 git apply/编译。GitHub 当前连接无新 workflow dispatch 接口，尚未触发该任务。
- Gate: 手动触发独立 RV32 workflow，取得实际日志后再修复编译错误或进入双 Provider OpenWrt 构建。未改动固件、Release、原厂 98K 或既有整包工作流。
- Rollback: revert 本提交，移除独立工作流及对应文档。

### 2026-12-07 / S17a / 修复 Git patch context（r11）
- Base: `d42ec3242f64e5aa9af0698a549f36166ca93527`；实际 RV32 run 47754015143/job 146413149276 在 `git apply --check` 报 `npu_tdma.c:685`，未进入编译。003 的整段替换没有统一 diff 上下文；010、012、013、014 同类格式一起修复。
- Changes: 五个补丁的 13 个 hunk 将相同首尾行改为标准 context 行；逐 hunk 验证旧/新文本、行数完全不变，不更改固件 C 语义。不放宽 git apply；构建脚本打印当前补丁名称。补丁摘要改变，缓存 r11、Release 18，CI 路径同步。98K 固件不改。
- Verification: 13/13 个 hunk 具有首尾 context，旧/新行序列逐字相等。此前文本重放不足以发现真实 Git 上下文要求，真实 Git 重放仍需新一次 workflow；本地 DNS 无法解析 github.com，无 GNU RV32 工具链。本次未执行新构建。
- Rollback: revert 本提交恢复 r10 补丁格式、缓存、Release 17（r10 已知 git apply 失败）。

### 2026-12-07 / S17b / RV32 编译通过；S18 双 Provider 入口（r11 不变）
- Validated commit: `7c3eec3496633aad67c2812110537df084279a8e`，固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`；AN7581 MT7916 CLANKER=0，r11 / Release 18。实际 Actions run [47754268483](https://github.com/Li-tian-suo/ponwrt/actions/runs/47754268483)，job 146413956344，结论 success，13:10（UTC+8）。14/14 补丁两次真实 Git apply 通过，GNU 工具链安装、RV32 编译及 ELF 链接/栈检查通过，两个固件 SHA256 校验均 OK。链接器 DRAM 50228 B / 2 MiB (2.40%)、SRAM 16900 B / 64 KiB (25.79%)；该 SRAM 是链接区，不是运行时 SRAM 分配表。证据 artifact 16031567852，ZIP digest sha256:c79bed9202429ec3bdc8044a1072c495fae487b113aa0a8d9ab64bc1293499fe；单独固件 hash/size 位于 artifact，尚未读取，不以 ZIP digest 代替。
- Changes: HG5585F CT 整包手动 workflow 增加 both 选项，matrix 两个独立 provider job、fail-fast=false、provider 独立 cache key 与 artifact name；defconfig 前清除旧 choice 并检查互斥。默认仍 vendor-98k。保留单独构建选项、现有 DTB/固件校验及 ITB 格式。固件补丁、源码、r11/Release 18 不变。
- Verification: 工作流文本检查仅 workflow_dispatch、matrix provider 用于配置/编译/缓存/上传；仍指向 r11；新 matrix 尚未运行。双 Provider feeds 分别获取，必须核对 feeds.lock 才可比较同依赖版本；并行 runner 可受配额限制。当前接口不支持 dispatch，新整包工作流未触发。
- Gate: S17 standalone RV32 build-passed（仅上述 commit）；S18 两套整包构建待验证。仍不允许未经确认的刷机，尚无硬件通过证据或 PPE 流学习能力。
- Rollback: revert 本提交移除 both 选项和记录；不改变已通过的 r11 固件源。

### 2026-12-07 / S18a / 双 Provider 内核失败诊断
- Base: `5194bcb519bf626985d84fe7ed23083043189d0c`。Actions run 47757020591，98K job 146422591054 于 14:21:58、Sirherobrine23/ClankerNPU r11 job 146422591496 于 14:10:53（UTC+8）均在 target/linux 启动约 9 秒后失败。日志只有 `ERROR: target/linux failed to build`；工具链完成，r11 独立 RV32 通过。两者均出现 Qt5/fwknopd 循环依赖，但继续通过配置、下载、工具链阶段。实际首个 kernel 错误未知。
- Evidence: 从 gregkh/linux v6.18.60 两个 NPU 相关源文件出发，选定 13 个 platform patch 的 59 个 hunk 顺序文本匹配；994 的重复上下文在 502/525，按 header 位置选 GET 函数 525，后续 995 匹配。此为子集文本模拟，不是完整 GNU patch 或构建证据；不能认定根因。本地无法解析 github.com/cdn.kernel.org，不能取得完整内核 tarball。
- Changes: 增加独立手动 kernel patch preflight：读取仓库 kernel version/hash、校验官方 tarball、按 OpenWrt overlay 与 backport/pending/hack/platform 顺序调用原 scripts/patch-kernel.sh，失败保存日志和 .rej。不安装交叉编译器、不构建 OpenWrt、不刷机。整包工作流的 make 增加 V=s，防止隐藏下一次首个错误。不改任何 NPU/内核补丁、r11/Release 18 或默认 Provider。
- Verification: 对照 include/quilt.mk、include/target.mk、include/kernel.mk、rules.mk 的顺序及 CP flags。脚本/新 CI 尚未实际运行；GitHub 连接不支持新任务 dispatch，须手动运行诊断。若补丁 replay 通过，需继续真实 kernel config/build 的详细日志定位；不将 preflight 当作 kernel compile。
- Rollback: revert 本诊断提交，移除诊断入口并恢复原构建日志级别。

### 2026-12-07 / S18b / 995-01 内核补丁上下文修正
- Base: `d840d34599fe0c5f19f117e39bf5d77140f2d76f`。实际 kernel preflight [47765875573](https://github.com/Li-tian-suo/ponwrt/actions/runs/47765875573)，job 146450806393，失败时间 14:42:39（UTC+8）。此前各 generic 及 platform patch 至 994 应用成功；995-01 的 airoha_npu.c hunk #4 (614) 和 airoha_offload.h hunk #2 (310)、#3 (369) 被 GNU patch 拒绝；reject artifact 16036676238。995-01 是已确认首个内核 prepare 阻塞；后续 patch 尚未验证。
- Changes: 按 v6.18.60 和选定前置补丁重构 994 后的两个文件，为 995-01 重新生成 10 个 unified diff hunk（正常 5 行首尾上下文，文件尾除外），更新行号。避免原纯插入 hunk 的不平衡上下文及 GNU patch 模糊匹配。旧/新补丁在重构文件上的预期输出逐字相同；不改变 Provider C 语义、r11、Release 18、DTB 或原厂 98K 固件。
- Verification: 57 个相关前置/旧 hunk 文本重放；新 10 个 hunk 重放结果完全相等；随后 995 mailbox doorbell 的 2 个 hunk 仍可文本匹配。真实 GNU patch 失败有 CI 日志证据；修复后的全量 GNU patch 尚未执行，短上下文为推断的具体格式原因，需重跑 kernel preflight。未启动整包编译或刷机。
- Rollback: revert 本提交恢复旧 995-01（已知 prepare 失败）；不回退 RV32 修订。

### 2026-12-07 / S18c / 完整内核补丁验证通过
- Validated commit: `97c58eb7da3845ed3b4f410ffdd10c0c8fd2a17b`；实际 [kernel preflight run 47767721389](https://github.com/Li-tian-suo/ponwrt/actions/runs/47767721389)，job 146456670810，success。Linux 6.18.60 tarball SHA256 校验 OK，14:56:24（UTC+8）完成 GNU patch 重放。
- Evidence: 统计真实日志 Applying 行：generic backport 233、pending 285、hack 75、Airoha platform 197，共 790；17 条 fuzz 成功记录，0 个 FAILED hunk。995-01、995、996、998 系列与最后 999 全部通过。Artifact 16037107697。fuzz 不等于语义/编译验证。
- Gate: S17 r11 standalone RV32 已通过，S18 kernel-patch preflight 已通过，允许重新执行手动 both 整包构建；保留原厂 98K 默认、实验 r11、Release 18、ITB 和 V=s 详细日志。双 Provider 整包编译及实机尚未通过；不使用旧失败 run 的 Re-run。此次仅记录证据，不改源码、配置或 CI，不触发新任务，不刷机。
- Rollback: revert 本记录提交即可，995-01 修复保留。

### 2026-12-07 / S19a / 98K 对照与 Kite Host DMA 清除等待（r12）
- Base: `aa9c773e7b28ccc183f5e49044d018ed336d263f`；双 Provider Actions run 47771565590 两 job 均 success。实机 98K 5 GHz open AP 认证/关联/授权通过，15 秒 NPU RX descriptors Band0 +506、Band1 +662；r11 为 0/0，Band1 累计 52，Host producer=consumer=52，两个 station 列表为空。98K 2.4 GHz 客户端关联、转发卸载及吞吐未验证；两次采样背景流量不完全一致。
- Reference: 原始 98K RV32 blob 0033f6c819998df58516a4634c964cca83129706，98260 B，文件偏移 0x3a6e..0x3aaa 的 DMA 函数采用通道位轮询后写位掩码到 0x1fb30204。上游 host_out_wait 同样轮询后写 8。尚未完整反汇编修复后的固件或证明 MMIO 延迟。
- Changes: 新增 015，Kite Channel 3 stale completion 写后有限轮询取代单次 readback，保留未确认完成永久隔离及 source ID 所有权；NDBG 40..45 记录 submit/complete/stale/clear-fail/timeout/poison-drop。复用上游 SRAM debug block，不改变 ABI/layout、98K、DTB、Linux driver、BA 或 TDMA。缓存 r12、Release 19、15 补丁 manifest 与 CI 同步。
- Verification: 固定上游两目标文件重放 3 个前置 hunk，核对新补丁上下文与 hunk 行数；未实际 git apply、RV32 编译、刷机或验证 W1C、轮询时长、NDBG host mapping。此为候选修复，尚未证实 poison 为故障根因。NDBG 计数基于单 hart 所有权假设；不通过命令区写入或清除。
- Rollback: 原子 revert 本提交恢复 r11/Release 18/14 补丁 manifest 和 CI；保留已经正常工作的 98K。先完成静态审查，再由用户确认手动编译；不自动触发。

### 2026-12-07 / S19b / Kite NDBG 只读 Linux 诊断
- Base: `c7108ed868c90f26bf51885cdffdb1bf8f196225`；固定上游 `8872070fc3859fe45b41af8acc72be2553ecce71`。015 的三个 hunk 在重放 005/013/014 后逐行唯一匹配；未实际 Git apply 或编译。
- Evidence: 上游 npu_internal.h / docs/debug.md 定义 NDBG host 0x1e906800、magic NDBG、layout=1、size=0x1000，hart records 0x80 stride 0x30，counter 0x280 + index*4。仓库 an7581.dtsi 的 NPU MMIO resource 从 0x1e900000 开始，大小 0x313000。135 仅向 98K 发送 FAST_FLAG，不能把 Kite fast_pipeline=0 直接当作故障。
- Changes: 新增 mt76 145，仅 Kite provider 的现有 npu_rx 读取固定 header、40..45 DMA 计数和 hart loop/beat/last_mail/traps。校验 header 后读取，错误不伪造零，不读写 command mailbox，不增加映射，不改变 98K 分支。r12/Release 19/固件 manifest 不变。
- Verification: 核对 144 后的 provider 段及 135 后续 context；42 个固定读偏移均对齐、在 4 KiB 内且不触及 command 区，无重复。尚未重建完整 mt76 树进行 GNU patch/编译；尚未实机确认 NDBG 可读、不同步快照及固件 SRAM 可见性。DMA 计数只适用于匹配 r12 固件，不是直接 poison flag。
- Rollback: revert 本提交移除 145 与文档，保持 r12 固件计数及 98K 不变。未触发 CI 或刷机。

### 2026-12-07 / S19c / 双频 RX 所有权与可见性（r13）
- Base: `8d9179b985a7831ae5868f38fb4b9fb4de59aabc`；98K 实机双 RX 通道推进，Kite r11 Band0=0/Band1=52。此前 145 在固定 mt76 npu.c 重放 91/91 hunk。此次核对固定上游 npu_wifi_rx.c，Core 2 在等待 2.4G init 时缓存 model=0，可能在 model=2 的 DBDC Ring 发布后仍执行一次 RX，违反 Core 1/2 单消费者约定。此为源码风险，不是已验证硬件根因。尚无原厂二进制 RX doorbell 批次的可靠反汇编结论。
- Changes: 016 每次读取 init 快照后重新读取 model；DBDC 立即退出 Core 2 的 2.4G RX，保留现有 Core 1 调度及 fast flag。RX DONE 后 acquire fence，进入 band RX 后 acquire fence；三个现有 CIDX doorbell 前加 fence、volatile 写，不改 1536 Ring/128 cadence。NDBG slots 46..49 为完成 RX 链及 CIDX 写次数（各 band）；145 增加 fw_rx 输出。r13/Release 20/16 firmware patches 与 build manifest、workflow 同步。98K 不变。
- Verification: 固定上游 RX/header 重放 13 个相关前置 hunk、10 个新 hunk，输出逐字一致；145 旧上下文未变，新 hunk 行数 75；manifest 一致。未实际 Git apply、RV32 编译、硬件验证。模型假定发布 Ring 前设置 model，活跃期间不切换；fence 不代替硬件 cache coherency；frame 统计含无效完整链，kick 仅统计 RX 路径 CIDX 写，不等于 radio 硬件接受。原厂 RX 反汇编/活跃 model 切换 ABI 仍需审查。
- Rollback: 原子 revert 本提交恢复 r12/Release 19/15 patches 及旧 145，保留 98K 正常基线。不触发 CI、不刷机。

### 2026-12-07 / S19d / Kite Linux MAC RX diagnosis (r13-based development branch)
- Base: `aec75a489e817852a49448e1cd21f5f3ce962fd1`; keep master and active run 47814840571 unchanged. RV32 preflight 47814607622 succeeded. Added mt76 146 and raised mt76 package release 7 to 8; NPU firmware remains r13.
- Native and NPU PKT_TYPE_NORMAL counts, mac_fill_rx failures, parsed management/auth/assoc_req/reassoc_req counts and submission to mt76_rx. Only Kite updates these counters. Both PHYs share device statistics; native includes non-NPU queues, not a per-band measurement. Counters do not imply hostapd accepted a frame or client association. No frame contents logged and no packet routing, encryption, BA, WED or PPE change.
- Context checked against fixed mt76 source and 145 postimage; inspected preceding local patches touching mac.c/header. No kernel compilation or hardware validation. This is diagnostic code, not a proven fix. Revert this commit to remove 146 and restore mt76 release 7. Do not start another CI run before evaluating r13.

### 2026-12-07 / S19e / Kite queue and buffer pool diagnosis (r14 development branch)
- Base: `07fa8f39b9caf8c01ede41e4df4d152cb4adb55e` (master remains r13). 017 adds per-hart NDBG slots 50..89 for software-pool alloc/free lock failure, empty pool, piNode lock failure and queue rejection. Core 3 slots 90..91 count piNode host-submit success/failure. No allocation, release, retry, or DMA ownership semantics changed. Counts are cumulative 32-bit events, not a live ownership bitmap. They cover these specific paths, not every type of loss.
- 145 reads and sums per-hart slots only after existing NDBG header validation; exposes fw_queue_pool. Matching r14 firmware required. No extra mappings, no writes. r14 cache, release 21 and 17 patch manifests synchronized. 146 remains a host MAC observation patch. 98K code/binaries unchanged.
- Checked 6 new hunk contexts against preceding 006/014/016 postimages, checked 42 offsets and manifest. No full patch replay, RV32 build, Linux build or hardware test. This is diagnostic work, not a Wi-Fi fix. Revert restores r13 firmware and removes extra queue counters. No CI dispatch.

### 2026-12-07 / S19f / non-data RX host bypass (r15 candidate)
- Base: `8dff2e2d42e95f2c7561570e529de53e164b15b9`; master r13 unchanged. The fixed MT7916 Linux descriptor definitions confirm DW1 bit 14 indicates Group 4, whose FC starts at byte 24. The old normal Kite classifier admits some non-data frames; if they reach WCID=0 handling they are freed without host submission. No trace proves failed association actually took this path; 98K binary classifier parity remains unverified.
- 018 adds an exact 802.11 type guard for AN7581/MT7916 and routes non-data through existing host fallback. Data predicate, WCID=0 data policy, no-BA test path, rings, DMA and 98K unchanged. Slots 92/93 count bypass events; 145 exposes fw_nondata. r15/Release 22/18 patches synchronized. Reuse debug/r14-wifi-rx rather than create another branch.
- Checked 65,536 FC values in a predicate model: all 16384 data values unchanged; 36864 additional non-data values bypass BA. Two new hunk contexts checked against preceding postimages; actual patch application, RV32/Linux compilation and hardware tests pending. Counter not proof of host delivery. Revert this commit to restore r14. No CI dispatch or flash.

### 2026-12-07 / S19g / MT7916 RX format eligibility (r16 candidate)
- Base: `c9717db9e4712ca11ad1a143228995823c53b9fb`; master remains r13. Pinned mt76 mt76_connac2_mac.h and mt7915/mac.c define ten-bit WLAN_IDX, Group 4 at byte 24, HDR_TRANS bit 13, HDR_OFFSET bits 15:14 (two bytes per unit), and Group 5 consumed only with Group 3. Pinned Kite npu_wifi_ba.c pkt_enqueue_bridge submits TDMA from hdr+2 and current BA records use eight-bit WCID. No 98K binary classifier equivalence is claimed.
- 019 rejects WCID high bits before truncated statistics/BA use; after 018 non-data check, routes WCID 0, untranslated, non-2-byte-padded, fragmented, Group5-without-Group3 and sub-Ethernet-header payloads to existing Host path. Only AN7581/MT7916 normal classifier. Existing eligible data predicate, no-BA test mode, DMA, BA table representation and 98K unchanged. This reduces offload eligibility, not hardware RX. Linux keeps existing validation and security policy. Slots 94/95 expose fw_format; all 96 NDBG counter slots now allocated or reserved. Do not add more without layout review.
- Verified 393216 predicate combinations against independent expected eligibility (1530 eligible). Model is not execution of RV32 code. Three hunk contexts and manifest checked. Actual patch application, firmware/kernel build, performance and association verification pending. Fallback does not prove packet delivery. Revert this commit to restore r15, package release 22 and 18 patches. No CI dispatch or flash.
