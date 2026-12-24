# SPDX-License-Identifier: GPL-2.0-or-later
include $(TOPDIR)/rules.mk
include $(INCLUDE_DIR)/kernel.mk
PKG_NAME:=airoha-dpi-lab
PKG_VERSION:=2.0.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-2.0-or-later
PKG_LICENSE_FILES:=LICENSE
include $(INCLUDE_DIR)/package.mk

define KernelPackage/airoha-dpi-lab
  SUBMENU:=Network Support
  TITLE:=AN7581 experimental first-packet DPI (no automatic loading)
  DEPENDS:=@TARGET_airoha_an7581 +kmod-nf-conntrack +kmod-nf-flow
  FILES:=$(PKG_BUILD_DIR)/airoha-dpi.ko
endef

define Package/airoha-dpi-lab-data
  SECTION:=net
  CATEGORY:=Network
  TITLE:=AN7581 experimental DPI rule catalog and diagnostics
  DEPENDS:=@TARGET_airoha_an7581 +kmod-airoha-dpi-lab
  PKGARCH:=all
endef
define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(CP) ./src/. $(PKG_BUILD_DIR)/
	$(CP) ./LICENSE $(PKG_BUILD_DIR)/
endef
define Build/Compile
	+$(KERNEL_MAKE) M="$(PKG_BUILD_DIR)" modules
endef
define Package/airoha-dpi-lab-data/install
	$(INSTALL_DIR) $(1)/usr/share/airoha-dpi-lab $(1)/usr/sbin
	$(INSTALL_DATA) ./files/app_signatures.json ./files/custom_oaf.cfg ./files/audit.rules $(1)/usr/share/airoha-dpi-lab/
	$(INSTALL_BIN) ./files/airoha-dpi-lab $(1)/usr/sbin/
endef
$(eval $(call KernelPackage,airoha-dpi-lab))
$(eval $(call BuildPackage,airoha-dpi-lab-data))
