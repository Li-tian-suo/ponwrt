# luci-app-wedppe

面向 **Airoha AN7581**（PonWrt / OpenWrt）的 **WED / PPE 硬件卸载实时监控** LuCI 插件，附带一个事务式 WAN/LAN 角色切换工具。

> 设备实测环境：FiberHome HG5585F CT（AN7581 + MT7916D，WED `wed_enable=Y`）

---

## 一句话

在前台打开 LuCI 页面时采集 WED 环、PPE 流表、硬件中断、CPU 与端口速率，**只读、无常驻进程、页面关闭即停**；对没有 WED/PPE 的设备自动降级显示，不报错。

---

## 界面与功能

页面路径：**状态 → WED / PPE**（`admin/status/wedppe`）

| 区块 | 内容 |
|---|---|
| ① 硬件运行状态 | WED / PPE / NPU 三张状态卡：接口是否存在、寄存器是否可读、PPE 是否初始化、NPU 是否连接。三者分开判断，不合并成一个"已开启" |
| ② PPE 流量卸载 | 已绑定 / 未绑定计数，以及"实际卸载证据"（是否曾观察到绑定条目） |
| ③ 硬件中断与 CPU | WED / MT7915e / Ethernet 三个 IRQ 速率合成一张卡；CPU 总占用大号数字 + CPU0–3 微型进度条 |
| ④ 网络吞吐量 | WAN 下载/上传合并卡，附采样接口标注 |
| ⑤ 硬件调试信息 | 默认全部折叠：WED 寄存器（按 Ring 索引 / PCIe / TX Buffer Manager / WPDMA / WDMA / WED_CTRL 分组）、MT7915e 模块参数、PPE 配置、绑定阈值、PPE 流表、接口累计计数、设备信息 |
| ⑥ WED 与路由模式 | 持久化设置 + 事务式 WAN 端口切换（见下） |

### 图表

- SVG 实时折线，纵轴按峰值自适应 1/2/5 步长（不是固定 0–100%），小数点级波动也看得见
- 横轴为真实时间，可选择 **15 秒 / 30 秒 / 1 分钟 / 5 分钟 / 15 分钟** 窗口
- **点击图表放大**到整屏（再点还原），放大后纵向空间更大、曲线更清楚
- 图例可点击开关：CPU 图默认只画总占用一条，需要时再打开 CPU0–3
- 右上角 `LIVE` 呼吸灯，暂停刷新时变 `PAUSED`
- 数据只存在当前页面内存，最多保留 15 分钟，关页面即消失

### 流表

- 卡片列表：`[IPv4 5T] [BND]` 徽章 + 原始/转换 5 元组两行
- 超长 IPv6 自动截断，**点击卡片展开完整内容并复制到剪贴板**
- 支持按 `全部 / 已绑定 / 未绑定` 筛选，支持关键字搜索
- 空状态区分四种情况：无 PPE 接口 / 未初始化 / 筛选后为空 / 已初始化但暂无流

### 移动端

- 单列紧凑列表：每个状态一行，`标签 ……… 值`，带彩色状态点，不再是大卡片堆叠
- 三个 IRQ 合成一行三列；CPU 各核显示为 `C0:20% C1:2%` 这样的微型标签
- 寄存器/参数表：等宽字体，长值自动换行或横向滚动
- 右下角回到顶部按钮，标题下可选警告条（如 `⚠ 硬件加速链路未完全连接（NPU 未连接）`）

---

## 设计约束（为什么它很轻）

| 约束 | 实现 |
|---|---|
| 体积小、无二进制 | 后端为 POSIX shell（约 365 行），前端为 LuCI JS + 一份 CSS；打包成 apk 约 21 KB |
| 依赖仅 `luci-base` | `LUCI_DEPENDS:=+luci-base`、`LUCI_PKGARCH:=all`，不引入 kmod、不引入 uhttpd 模块 |
| 无守护进程、无定时器 | rpcd 每次 ubus 调用 exec 一次脚本、输出 JSON 后立即退出；空闲时零常驻内存 |
| 只在页面打开时采集 | JS 轮询前检查 `document.hidden` 与 `root.isConnected`，不可见或已卸载就跳过且重置基线；暂停按钮直接停止一切 RPC |
| 无 WED/PPE 设备不报错 | 后端探测 `/sys/kernel/debug/wed*`、`/sys/kernel/debug/ppe` 是否存在，缺失时返回空结构；前端显示"接口未检测到"而不是错误 |

采样节奏：主状态 1 秒；流表 3 秒、寄存器 5 秒、配置 10 秒（按需分频）。折叠的面板不触发对应 RPC。

---

## 数据来源

| 项目 | 来源 |
|---|---|
| WED 环/寄存器 | `/sys/kernel/debug/wed0*`、`/sys/kernel/debug/wed1*` |
| PPE 配置/流表/阈值 | `/sys/kernel/debug/ppe/{config,bind,entries,bind_rate}` |
| CPU | `/proc/stat`（字段 2–9 加权，guest 不计入） |
| 中断 | `/proc/interrupts` 中 `wed`、`mt7915e`、以太网中断行 |
| 端口速率 | 网络设备 sysfs 计数器的差值 |
| MT7915e 参数 | `/sys/module/mt7915e/parameters/*` 与 `/etc/modules.d/*mt7915e*` |

---

## 判读口径（重要，避免误判）

- **WED v1 只加速 TX（host→WiFi）方向**，host 的 RX 走 PPE 旁路。因此 **IRQ 为 0 或计数为 0 不能说明卸载失败**。
- **绑定条目数 ≠ 真实转发量**。"实际卸载证据"卡片只说明"本页曾观察到绑定发生"，不下"加速已生效"的结论。
- PPE 表容量、逐流归属、绑定事件时间等字段内核调试接口**没有提供**，插件不会编造，界面直接写"接口未提供"。
- 寄存器数值只做原样展示（高亮表示变化，不代表异常）；**插件不含任何写寄存器的接口**。
- 固件默认 WAN 是 `pon0`。如果把 `lan1` / USB 3.0 网口改成 WAN，需要同时确认 `firewall.@defaults[0].flow_offloading=1`、`flow_offloading_hw=1` 且 WED 已在对应接口上附着，否则看到的可能是"没有硬件加速"，而不是"插件坏了"。第 ⑥ 区块就是为这个场景准备的。

---

## 安装

### 方式一：编进固件（推荐）

把本仓库放到构建树的 `package/` 下任意位置，例如：

```sh
git clone https://github.com/Li-tian-suo/luci-app-wedppe.git package/luci-app-wedppe
```

然后在 `.config` 里选中：

```
CONFIG_PACKAGE_luci-app-wedppe=y
```

或者只给特定机型启用（PonWrt 的做法，见 `target/linux/airoha/image/an7581.mk`）：

```make
define Device/fiberhome_hg5585f-ct
  DEVICE_PACKAGES += luci-app-wedppe
endef
```

编译后随固件进入 rootfs，无需额外操作。

### 方式二：安装 apk 包

```sh
apk --no-network add --allow-untrusted /tmp/luci-app-wedppe-2.0.4-r1.apk
rm -f /tmp/luci-indexcache.*.json      # 清 LuCI 菜单缓存
/etc/init.d/rpcd restart
```

### 方式三：手工拷贝（调试用）

把 `root/` 下的文件按目录结构复制到设备对应位置，`htdocs/` 下的两个 JS 与 CSS 复制到 `/www/luci-static/resources/`，然后：

```sh
chmod 755 /usr/libexec/rpcd/wedppe /usr/libexec/wedppe-router
/etc/init.d/rpcd restart
```

---

## 事务式 WAN / LAN 切换

用途：把 WAN 在 `pon0` 与 `lan1`–`lan4` 之间切换（例如临时把铜口当 WAN 用），一次性处理：

- `network.wan.device`（以及 **仅在跟随同一设备时** 的 `network.wan6.device`）
- `br-lan` 桥端口列表（移出所选口、把原 WAN 口放回 LAN）
- bridge-vlan 端口列表（保留 VLAN 后缀）
- 防火墙 zone 的网络列表、masq / mtu_fix、lan→wan 转发
- `firewall.@defaults[0].flow_offloading` / `flow_offloading_hw`
- `/etc/modules.d/*mt7915e*` 的 `wed_enable=Y/N`

### 流程

```
plan（纯预览）→ apply（备份+写配置+启动回退定时器）→ confirm（120 秒内确认）
                                    ↘ 超时未确认 → 自动 rollback
```

- **预览完全不碰真实配置**：在临时目录里复制一份配置，用 `uci -c <tmp> -P <tmp/delta>` 暂存修改，再 `uci export` 导出合并后的结果给你看。
- **首次备份**存 `/etc/wedppe-backup`（用于"恢复首次备份配置"），**本次事务**存 `/tmp/wedppe-transaction`。
- 应用后 **3 秒** 重载网络与防火墙；**120 秒** 内不确认则自动回退。回退进程用 `setsid` 脱离 rpcd 会话，避免 rpcd 重启把它杀掉。
- **开关 WED 需要重启才生效**，网络配置切换不需要重启。

### 安全边界

- swconfig 拓扑、自定义 VLAN 子设备、`br-lan` 不存在、端口被其他接口占用 → 直接拒绝并说明原因，不会"尽力而为"地乱改。
- 恢复 PON 默认只改网络角色，**不清空拨号账号、认证信息与 VLAN 业务参数**。
- "恢复首次备份"与"恢复固件默认 PON"是两个不同操作。

---

## RPC 接口

rpcd 对象 `wedppe`（ACL 见 `root/usr/share/rpcd/acl.d/luci-app-wedppe.json`）：

| 方法 | 权限 | 说明 |
|---|---|---|
| `status` | read | 全量状态（WED/PPE/CPU/IRQ/网络/模块参数） |
| `entries` | read | PPE 流表，参数 `{limit}` |
| `settings` | read | 前端读取的采样配置 |
| `save` | write | 保存采样配置 |
| `router_info` | read | 当前 WAN 设备、WED 参数、首次备份是否存在、是否有待确认事务 |
| `router_plan` | read | 预览切换结果（不改配置） |
| `router_apply` | write | 应用切换并启动 120 秒回退定时器 |
| `router_confirm` | write | 确认切换成功 |
| `router_rollback` | write | 立即回退本次事务 |
| `router_restore` | write | 恢复首次备份配置 |

参数：`router_plan` / `router_apply` 接受 `{port, vlan, wed, hw}`，`port` 为 `pon0` 或 `lan1`–`lan4`。

---

## 兼容性

- **完整功能**：AN7581 + MT7916/MT7915（`/sys/kernel/debug/wed*` 与 `ppe/` 存在）。实测 HG5585F CT。
- **部分功能**：有 PPE 但无 WED 调试接口 → WED 区块显示"接口未检测到"，PPE 与 CPU 正常。
- **降级**：两者都没有 → 全部显示"接口未检测到"，页面不报错、不发空请求。
- 只在 LuCI（JS）环境工作，不依赖 ucode 版本特性。

---

## 目录结构

```
.
├── Makefile                                  # OpenWrt 包定义（luci.mk）
├── htdocs/luci-static/resources/
│   ├── wedppe.css                            # 样式
│   └── view/wedppe/
│       ├── dashboard-v2.js                   # 主视图
│       └── overview.js                       # 同内容副本（兼容旧菜单路径）
├── root/
│   ├── etc/config/wedppe
│   ├── usr/libexec/rpcd/wedppe               # 后端（rpcd exec 脚本）
│   ├── usr/libexec/wedppe-router             # WAN 切换事务工具
│   └── usr/share/
│       ├── luci/menu.d/luci-app-wedppe.json
│       └── rpcd/acl.d/luci-app-wedppe.json
└── LICENSE
```

---

## 许可

Apache-2.0，见 [LICENSE](LICENSE)。