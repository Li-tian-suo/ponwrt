# SPDX-License-Identifier: Apache-2.0
#
# luci-app-wedppe - WED / PPE hardware offload monitor
# Target: Airoha AN7581/AN7583 (PonWrt)

include $(TOPDIR)/rules.mk

LUCI_TITLE:=WED / PPE hardware offload monitor
LUCI_DESCRIPTION:=Real-time view of WED TX rings, PPE flow bindings, offload registers and per-port counters.
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all

PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=PonWrt

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature