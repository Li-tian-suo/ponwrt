# SPDX-License-Identifier: Apache-2.0
#
# luci-app-wedppe - WED / PPE hardware offload monitor
# Target: Airoha AN7581/AN7583 (PonWrt)

include $(TOPDIR)/rules.mk

LUCI_TITLE:=WED / PPE hardware offload monitor
LUCI_DESCRIPTION:=Real-time view of WED TX rings, PPE flow bindings, offload registers and per-port counters.
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all
PKG_VERSION:=3.0.0
PKG_RELEASE:=1

PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=PonWrt

# rpcd 只把 /usr/libexec/rpcd/ 下可执行的脚本注册成对象。文件在 git 里若丢了
# 执行位（Windows 克隆常见），装进固件就是 0644，前端会报
# "RPC call to wedppe/status failed ... Object not found"。这里兜底补一次。
# 注意：必须在 luci.mk 之前定义，BuildPackage 在 include 时就会取走 postinst。
define Package/luci-app-wedppe/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] || {
	chmod 755 /usr/libexec/rpcd/wedppe /usr/libexec/wedppe-router /etc/init.d/wedppe-wan 2>/dev/null
	/etc/init.d/rpcd restart >/dev/null 2>&1
}
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature