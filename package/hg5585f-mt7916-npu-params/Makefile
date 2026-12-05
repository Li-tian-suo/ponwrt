# SPDX-License-Identifier: Apache-2.0
#
# Device-specific first-load parameters for the HG5585F MT7916D.
# The shared kmod-mt7915e package defaults to npu_enable=0 because the
# same package is used by boards without a Clanker/98K NPU firmware.

include $(TOPDIR)/rules.mk

PKG_NAME:=hg5585f-mt7916-npu-params
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=PonWrt

include $(INCLUDE_DIR)/package.mk

define Package/hg5585f-mt7916-npu-params
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=HG5585F MT7916 NPU first-load module parameters
  DEPENDS:=+kmod-mt7915e
  PKGARCH:=all
endef

define Package/hg5585f-mt7916-npu-params/description
  Selects the Clanker NPU RX path on the first mt7915e load of HG5585F.
  The image build executes this postinst after all packages are unpacked.
endef

define Package/hg5585f-mt7916-npu-params/postinst
#!/bin/sh
mkdir -p "$${IPKG_INSTROOT}/etc/modules.d"
printf '%s\n' 'mt7915e wed_enable=Y npu_enable=1' \
	> "$${IPKG_INSTROOT}/etc/modules.d/mt7915e"
exit 0
endef

define Build/Compile
endef

define Package/hg5585f-mt7916-npu-params/install
	$(INSTALL_DIR) $(1)/etc/modules.d
endef

$(eval $(call BuildPackage,hg5585f-mt7916-npu-params))
