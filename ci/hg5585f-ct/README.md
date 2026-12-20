# HG5585F-CT：两个历史构建入口

这两个工作流只接受默认分支 `master` 上的手动触发，权限为 `contents: read`。
它们不改原有的 `release.yml`，不会自动编译或发布 Release。在 GitHub 上，
[默认分支必须先包含工作流文件](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch)；
仅查看审查分支不会显示可用的运行按钮。

- **Zhaodie buyer full**：对应 [#9](https://github.com/Li-tian-suo/ponwrt/actions/runs/49027061678)。
  由固定纯兆迭基底 `b65715754c1b58782f5d672073d17aadecd96d0b` 和本目录的增量包，
  在独立的 `src/` 检出买家提交 `a8461accba9d4bb442337f4c0c4afbdf4586e335`。
  使用该树的 CT 配置、11 项 feeds 锁、PF_RING 修补及 kmod 预检；
  保持 iStore 商店、PassWall 1、OpenClash、DiskMan、Argon 和禁用 QuickStart 的规则。
  可刷写 ITB 与清单、离线软件包、诊断报告分别上传。
- **Clanker r13 test**：对应 [#11](https://github.com/Li-tian-suo/ponwrt/actions/runs/49611784241)。
  从 `06d520c74837f5418fc72a4404b1e977bdce2e0c` 迁移入口，不从旧 CI 分支取代码。
  固定保留的 Clanker 源码 `55f2ef4104d32c45da6d701e22c1335b1b9d5921`。
  `clanker-11.feeds.lock` 由该树的 7 个 feed 地址和原始产物内的 `feeds.lock` 组合。
  两个 ITB 必须通过 CT/Kite、FDT、提供者、RV32/DATA 及升级元数据检查，
  先上传通过验收的产物，再尝试记录工具链版本。

**默认不勾选 build**：买家版只做到依赖、配置及 kmod 源目标预检；Clanker 只核对
配置、固定 feeds 和 16 个有序补丁。预检会联网并可能构建用于生成配置的宿主工具。
**勾选 build** 才执行完整固件编译。两条线在更新前检查锁文件摘要，更新后逐项比对
实际 Git HEAD。缺失、漂移或无法获取时直接失败，不使用最新分支兜底。
编译主机和外部工具链并未全部冻结，不保证两次完整固件逐字节相同。

## 验证买家快照

`zhaodie-9.bundle` 是从纯兆迭起算的 12 个提交，不是固件或整个 Git 仓库；
校验值固定在工作流中。包内历史路径 `refs/remotes/origin/zhaodie/full` 是本地包的
索引名，不会向 GitHub 请求待退役的分支。只要保留纯兆迭基底，即可离线恢复：
在已含基底的独立临时克隆中，指定本目录的增量包绝对路径执行下列命令。

```sh
git bundle verify "$bundle"
git fetch --no-tags "$bundle" refs/remotes/origin/zhaodie/full
test "$(git rev-parse FETCH_HEAD)" = a8461accba9d4bb442337f4c0c4afbdf4586e335
git diff --stat b65715754c1b58782f5d672073d17aadecd96d0b FETCH_HEAD
```

净变化仅 8 个构建相关文件。原 #9 使用完整 Git 历史，浅检出会把版本缩为
`r0-a8461ac`。新入口核对源码后，在临时构建目录使用 OpenWrt 的 `version`
机制保留原 ITB 元数据中的 `r43306-a8461accba`；不写入任何源码分支。
只有两个入口均在默认分支通过实跑、核对输出且旧分支没有新增工作或开放 PR，
才应另行评估退役旧入口。此迁移不包含驱动性能修复或硬件验收。
