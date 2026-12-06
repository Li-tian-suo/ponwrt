# PonWrt

PonWrt 基于 [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)，增加了对 Airoha AN7581 和 AN7583 PON 设备的支持。

> **本仓库为自用维护版**：已实测实现 WED/PPE 硬件流量卸载，并修复了 LOID 为空导致 PON 反复掉线的问题。详见 [README.wedppe.md](README.wedppe.md)。配套监控插件：[luci-app-wedppe](https://github.com/Li-tian-suo/luci-app-wedppe)。

## ⚠️ 免责声明

PonWrt 是一个用于研究和开发的开源光猫固件项目。

刷写固件或修改 PON 相关配置存在风险，可能导致设备无法启动、配置或设备数据丢失、PON 无法注册等问题。操作前请务必备份原厂固件及设备相关数据。

使用者应自行确保相关操作符合当地法律法规及运营商相关规定。请勿将本项目用于未经授权的网络接入、冒用或复制他人设备身份，或干扰运营商网络正常运行。

因刷写、配置或使用本项目产生的设备故障、网络服务异常及其他后果，由使用者自行承担。

## 支持设备

| SoC | 设备 | Profile | 原厂校准/身份数据分区 |
| --- | --- | --- | --- |
| AN7581 | FiberHome AN4475-G2 | `fiberhome_an4475-g2` | `factory`（2 MiB AN4-2MiB） |
| AN7581 | FiberHome HG5382A | `fiberhome_hg5382a` | `factory` |
| AN7581 | FiberHome HG5585F CT | `fiberhome_hg5585f-ct` | `factory` |
| AN7581 | FiberHome HG5585F CU | `fiberhome_hg5585f-cu` | `factory` |
| AN7581 | Gemtek XG2010G | `gemtek_xg2010g` | `dsd` |
| AN7581 | Nokia XG-040G-MD UBI | `nokia_xg-040g-md-ubi` | `bosa`、`ri` |
| AN7581 | Nokia XG-040G-TF UBI | `nokia_xg-040g-tf-ubi` | `bosa`、`ri` |
| AN7581 | UnionMan UNG00A | `unionman_ung00a` | `reservearea` |
| AN7581 | ZNXT ZN504XG-D | `znxt_zn504xg-d` | `reservearea` |
| AN7581 | ZNXT ZN515XG-D | `znxt_zn515xg-d` | `reservearea` |
| AN7583 | Nokia XG-040G-MF | `nokia_xg-040g-mf`、`nokia_xg-040g-mf-ubi` | `bosa`、`ri` |
| AN7583 | FiberHome HG5380A | `fiberhome_hg5380a-ubi` | `bosa`、`ri` |
| AN7583 | FiberHome HG5580A | `fiberhome_hg5580a-ubi` | `bosa`、`ri` |

## 编译

```sh
#  安装编译所需的工具链和库
sudo apt update -y
sudo apt full-upgrade -y
sudo apt install -y ack antlr3 asciidoc autoconf automake autopoint binutils bison build-essential \
  bzip2 ccache clang cmake cpio curl device-tree-compiler ecj fastjar flex gawk gettext gcc-multilib \
  g++-multilib git gnutls-dev gperf haveged help2man intltool lib32gcc-s1 libc6-dev-i386 libelf-dev \
  libglib2.0-dev libgmp3-dev libltdl-dev libmpc-dev libmpfr-dev libncurses-dev libpython3-dev \
  libreadline-dev libssl-dev libtool libyaml-dev libz-dev lld llvm lrzsz mkisofs msmtp nano \
  ninja-build p7zip p7zip-full patch pkgconf python3 python3-pip python3-ply python3-docutils \
  python3-pyelftools qemu-utils re2c rsync scons squashfs-tools subversion swig texinfo uglifyjs \
  upx-ucl unzip vim wget xmlto xxd zlib1g-dev zstd

#  或者使用ImmortalWrt一键脚本安装依赖
sudo bash -c 'bash <(curl -s https://build-scripts.immortalwrt.org/init_build_environment.sh)'

#  拉取源码
git clone https://github.com/pbs05/ponwrt.git
cd ponwrt

#  更新并安装 feeds（软件包源）
./scripts/feeds update -a
./scripts/feeds install -a

#  选择配置 以目标7581为例
cp configs/an7581.config .config
#  若目标是 AN7583，改用下面这行：
cp configs/an7583.config .config


#  开始编译
# -j$(nproc) 表示用所有 CPU 核心并行编译，加快速度
make defconfig
make -j$(nproc)
```

固件位于 `bin/targets/airoha/an7581/` 或 `bin/targets/airoha/an7583/`。

## 云编译（GitHub Actions）

不用本地装编译环境，直接用 GitHub 的服务器编译：

1. Fork 或使用本仓库
2. 打开仓库页 → **Actions** → 左侧选 **Release PonWrt**
3. 右侧 **Run workflow** → 填写参数 → **Run workflow**
4. 等待 1.5~3 小时(full 实测约 98 分钟),完成后在 Release 页下载产物,或在本次运行页的 Artifacts 区下载

### 产物：直接下载镜像，不用解压

Release 里放的就是可刷写的固件本体（`.itb`），**下载下来直接刷，不需要任何解压工具**。

| 文件名 | 用途 |
|---|---|
| `<前缀>-<机型>-squashfs-sysupgrade.itb` | 正常刷机用（U-Boot Web 或 LuCI 里刷写） |
| `<前缀>-<机型>-initramfs-recovery.itb` | 救援/恢复用（内存运行，刷坏了救砖） |
| `sha256sums` | 校验用 |
| `profiles.json` | 本次编了哪些机型（在 Artifacts 里） |

`<前缀>` 由你选的配置决定：

| 选了什么 | 文件名前缀 |
|---|---|
| `config=full`，device 留 `auto` | `ponwrt-full-` |
| `config=hg5585f`，device 留 `auto` | `ponwrt-hg5585f-` |
| `config=an7581` / `an7583` | `ponwrt-an7581-` / `ponwrt-an7583-` |
| 指定单台设备（`config=full` + device=`znxt_zn515xg-d`） | `ponwrt-full-znxt_zn515xg-d-` |

例如 `full` 配置下的 HG5585F CT 刷机包就叫：

```
ponwrt-full-fiberhome_hg5585f-ct-squashfs-sysupgrade.itb
```

> 之前用 tar 包（`.tar.zst`）发布，Windows 上 Bandizip 6.x 等工具打不开，已改掉。
### Run workflow 参数说明

| 参数 | 含义 |
|---|---|
| **Release tag** | 必填。发布标签，如 `v1.0`。**留空会报 "Workflow could not be run"** |
| **Mark as prerelease** | 勾选后 Release 标记为预发布版本 |
| **Build configuration** | 编译哪套配置（见下表） |
| **device**（下拉） | 只编一台指定设备；选 `auto` 表示按配置文件默认的设备集编 |
| **custom_device**（文本框） | 下拉里没有的设备，直接填精确 profile 名（如 `fiberhome_hg5382a`），填了会覆盖下拉框 |

### Build configuration 对应的硬件与软件包

| 配置 | 平台 | 编哪些设备 | 软件包 |
|---|---|---|---|
| `an7581` | AN7581 | 该平台全部 13 台（HG5585F CT/CU/USB-SFP、ZN504/ZN515、Nokia MD/TF、AN4475-G2、HG5382A、UNG00A、XG2010G 等） | 精简集（`an7581.config` + `release.config`，约 300 包） |
| `an7583` | AN7583 | 该平台全部 4 台（XG-040G-MF、HG5580A、HG5380A） | 精简集（`an7583.config` + `release.config`） |
| `hg5585f` | AN7581 | **只编 HG5585F CT / CU 两台** | 与 `full` 完全相同的全量包（336 包） |
| `full` | AN7581 | HG5585F CT / CU、ZN515XG-D（带 Wi-Fi 的机型） | 全量包（`full.config`，336 包，含 homebox、openclash、passwall、docker 相关、NAS 相关等） |
| `all` | 两者 | 上面 4 套配置各起一个并行 job | — |

全量包清单见 [configs/full-packages.txt](configs/full-packages.txt)；跨平台通用包清单（供其他平台复用）见 [configs/generic-packages.txt](configs/generic-packages.txt)。

**HG5585F 用户建议直接选 `hg5585f`**：比 `full` 少编不需要的设备，出的固件包含全部软件包和 luci-app-wedppe 监控插件（已实测 WED 硬件加速，见 [README.wedppe.md](README.wedppe.md)）。

### 单设备编译（device / custom_device）

在 **device** 下拉里选一台设备（或 **custom_device** 里填 profile 名），workflow 只编这一台，基底软件包取你选的配置（`all` 时取 `full`）。适合：

- 只想要自己这台机器的固件，缩短编译时间
- 验证某台设备的配置是否能编过

注意设备必须与你选的配置同平台：`an7583` 的设备（HG5580A/HG5380A/XG-040G-MF）必须配 `config=an7583`，其余设备配 `an7581` / `hg5585f` / `full`，选错了 workflow 会在配置阶段立刻报错退出。

### 添加自己的软件源和软件包

**加软件源（feed）**：编辑 `feeds.conf.default`，追加一行：

```
src-git myfeed https://github.com/你的用户名/你的feed.git
```

然后 `./scripts/feeds update -a && ./scripts/feeds install -a` 重新拉取。云编译时 workflow 会自动执行这两步，你只要把 feed 地址提交进仓库即可。

**加软件包**（两种方式任选）：

1. **放进 `package/` 目录**：把包目录（含 `Makefile`）直接拷到仓库 `package/` 下，如 `package/luci-app-wedppe/`、`package/homebox/`。构建时自动被扫描。
2. **从 feed 安装**：feed 里的包在 `./scripts/feeds install <包名>` 后可用。

然后在配置里启用：

```
CONFIG_PACKAGE_你的包名=y
```

或用 `make menuconfig` 交互选择。改完 `configs/full.config` 等种子文件并提交，云编译就会带上。

> 二进制文件（如 homebox 的主程序）直接放进包目录的 `files/` 子目录即可，构建系统会原样打包。

## 刷入

HG5380A / HG5580A 仅生成 UBI FIT（`sysupgrade.itb`、`recovery.itb`），不再生成原厂 MTD `.bin`。必须先安装匹配本机的 UBI U-Boot、确认 `fip` / `ubootenv` / `ubootenv2` / `bosa` / `ri` 卷及原厂备份，禁止从原厂 MTD 系统强制升级。两款设备的校准及身份数据保留在 `bosa`、`ri` 卷，原厂尾部备份分区保持只读。

使用 [AN758x-Stock2UBI](https://github.com/pbs05/an758x-stock2ubi) 备份原厂闪存并安装 UBI 布局。启动镜像和 Web 恢复界面由 [AN758x U-Boot](https://github.com/pbs05/uboot-an758x) 提供。

刷入 PonWrt 后，通过 U-Boot Web 或 LuCI 的“网络 → PON → 配置 → PON board data”恢复原厂校准和身份数据。烽火 `factory` 需要先使用 [FiberHome Factory](https://github.com/pbs05/fiberhome-factory) 转换；转换后的烽火数据、`reservearea` 和 `dsd` 写入 PonWrt 的 `factory` 卷；Nokia 的 `bosa` 和 `ri` 写入同名卷。
