# PonWrt 自用固件说明（WED/PPE 硬件加速 + LOID 修复）

> 本文档介绍 **Li-tian-suo 维护的自用版 PonWrt**。上游项目见 [pbs05/ponwrt](https://github.com/pbs05/ponwrt)（基于 [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)）。
>
> 实测设备：FiberHome HG5585F CT（Airoha AN7581 SoC + MT7916D WiFi 6）

---

## ⚠️ 免责声明

这是**自用研究固件**。刷写第三方固件、修改 PON 身份数据存在变砖、被运营商限制接入等风险。请自行备份原厂固件与光猫身份数据，并遵守当地法规与运营商规定。所有后果由刷机者自行承担。

---

## 1. 这个固件是什么

在 [pbs05/ponwrt](https://github.com/pbs05/ponwrt) 基础上做了两件核心事情，**均已实机验证**：

| 特性 | 状态 | 说明 |
|---|---|---|
| **WED/PPE 硬件流量卸载** | ✅ 实测通过 | AN7581 的 Airoha WED 引擎 + PPE 流表对 WiFi 流量做硬件转发，CPU 占用显著下降 |
| **LOID 为空不再掉线** | ✅ 修复 | 针对免 LOID / 密码认证线路的 PON 注册 bug（详见下文第 3 节） |
| **WED/PPE 监控页面** | ✅ 已集成 | LuCI 里新增"状态 → WED / PPE"页面，见 [luci-app-wedppe](https://github.com/Li-tian-suo/luci-app-wedppe) |

实测数据（HG5585F CT，11 分钟压力测试）：

```
WED0/WED1 中断注册成功，wed attach 完成
MT7916 固件正常下载，WED_RESET 全程为 0（零复位）
PPE 绑定计数 ib1=210001ae ib2=0003e263，WiFi 站点绑定成功
下行 1.47 GB，CPU 保持 95–97% idle
0 次 panic / oops / 超时
```

### 硬件加速生效的前提（重要）

**固件默认流量走 `pon0`（光口）**，此时硬件加速开箱即用，不需要改任何设置。

如果你的接法不同，**必须先改设置才能激活硬件加速**：

| 你的接法 | 需要做什么 |
|---|---|
| 默认（pon0 做 WAN） | 什么都不用改 |
| **lan1–lan4 做 WAN**（例如接上级路由/光猫LAN口） | ① 确认 `firewall.@defaults[0].flow_offloading=1` 和 `flow_offloading_hw=1`；② 确认该口已加入 WAN zone 且 masq 开启；③ WED 是否附着与接口绑定路径有关，改完在 LuCI"WED / PPE"页面看绑定计数是否增长 |
| **USB 3.0 网卡做 WAN** | 同上；另注意 USB 网卡驱动路径是否被 PPE 旁路——部分 USB 网卡流量不走 PPE，此时加速可能不生效，页面会如实显示（不会假装生效） |

最省事的办法：刷好固件后打开 **LuCI → 状态 → WED / PPE → ⑥ WED 与路由模式**，选择你的 WAN 口，点"预览变更"检查，然后"应用预览配置"。这个页面会**一次性**改好 WAN/WAN6 设备、br-lan 桥端口、防火墙 zone/masq、`flow_offloading(_hw)` 和 WED 参数，并且 120 秒内不确认会自动回退，不用担心失联。

---

## 2. 刷机

使用 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂闪存并转换 UBI 布局，然后通过 U-Boot Web 刷入本固件的 `sysupgrade.itb`。恢复原厂校准数据见上游 README。

---

## 3. LOID 为空掉线修复

### 原版 bug

原版 PonWRT 的 PON 守护进程（`airoha-pon-daemons`，来自 [pbs05/openwrt-pon-userspace](https://github.com/pbs05/openwrt-pon-userspace) feed）存在一个问题：

- **无论用户是否配置了 LOID**，都会向 OLT 上报 GPON 标准 ME `CLASS_CTC_LOID_AUTH`（0xFFFA），并且 LOID 字段填 24 字节全零
- OLT 收到"LOID 为空"的认证请求后，判定为无效认证，**反复踢线下线**——表现为注册成功几秒后掉线、循环 O5→O1→O5
- 这对"免 LOID / 仅密码（password-only）"线路的用户是致命的：这类线路本来就**不该上报 LOID**

### 修复方式

以补丁形式交付（因为 PON 用户态来自外部 feed）：`patches/pon/0001-pon-only-advertise-ctc-loid-me-when-configured.patch`，修三处：

| 位置 | 修复 |
|---|---|
| `omci/mib.rs` `omci_capability_entity()` | 仅在配置了 LOID 时通告 `CLASS_CTC_LOID_AUTH` |
| `omci/mib.rs` `Mib::new()` | LOID 为空时**不创建** CTC LOID ME（不再上报全零） |
| `oam/ctc.rs` `handle_authentication()` | 收到认证请求但 LOID 为空时回 **NAK**，而不是回空 LOID |

应用脚本 `scripts/patch-pon-feeds.sh`（幂等），云编译 workflow 在 `feeds install` 之后自动调用。

### 修法依据

参考了 [naoki66/OpenWrt_ONU_CONFIG](https://github.com/naoki66/OpenWrt_ONU_CONFIG) 对 GPON/CTC 认证流程的分析：

- OLT 侧对"LOID 全零"的处理是拒绝并重启认证循环
- 正确做法是：没有 LOID 就**完全不通告**这个 ME，让 OLT 走 password-only 分支
- 该仓库记录了 CTC LOID/PASSWORD 认证的 ME 模型与 O5 状态机行为，是本修复的关键参考

### 适配哪些线路

| 线路类型 | 原版行为 | 本固件行为 |
|---|---|---|
| LOID + password | 正常 | 正常（有 LOID 就照常上报） |
| **仅 password（免 LOID）** | **反复掉线** | ✅ 正常注册，O5 稳定 |
| 桥接透传（由上级设备认证） | 可能干扰 | 不再主动上报 LOID |

如果你刷完固件后 PON 仍然掉线，检查方向：① OLT 侧绑定的是 SN 还是 LOID；② `uci get pon.pon0.loid` 是否真的为空；③ `logread | grep -iE 'loid|auth|o5'` 观察认证循环。

---

## 4. 验证 WED 是否生效

刷机后打开 **LuCI → 状态 → WED / PPE**：

1. **① 硬件运行状态**：WED 显示"寄存器可读"、PPE"已初始化"
2. **② PPE 流量卸载**：用 WiFi 跑流量，"已绑定流"计数增长，"实际卸载证据"出现时间戳
3. **③ 硬件中断与 CPU**：跑大流量时 WED IRQ 上升、CPU 占用远低于软件转发
4. **⑤ 流表**：能看到具体流的五元组

注意（诚实说明）：
- WED v1 只加速 **host→WiFi 的 TX 方向**；host 的 RX 走 PPE 旁路，这是芯片设计如此
- **IRQ=0 或计数为 0 不代表卸载失败**，页面会明确提示这一点，不会误导
- 绑定计数 ≠ 真实转发量，页面只陈述"观察到绑定"，不下"已生效"结论

---

## 5. 已知限制

- an7583 平台（HG5580A/HG5380A/XG-040G-MF）代码在树内，**未实机验证**
- WED 对某些特殊流量（IPSec、某些组播）可能回退软件路径
- USB 3.0 网卡做 WAN 时 PPE 旁路行为取决于具体网卡驱动

---

## 6. 相关链接

- 监控插件源码：<https://github.com/Li-tian-suo/luci-app-wedppe>
- 上游 PonWrt：<https://github.com/pbs05/ponwrt>
- LOID 分析参考：<https://github.com/naoki66/OpenWrt_ONU_CONFIG>
- PON 用户态 feed：<https://github.com/pbs05/openwrt-pon-userspace>
- 刷机工具：<https://github.com/pbs05/an758x-stock2ubi>
