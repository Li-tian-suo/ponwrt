include $(TOPDIR)/rules.mk

PKG_NAME:=fiberhome-an7583-npu-firmware
PKG_VERSION:=1
PKG_RELEASE:=1
PKG_LICENSE:=Proprietary
PKG_FLAGS:=nonshared

include $(INCLUDE_DIR)/package.mk

define Package/fiberhome-an7583-npu-firmware
  SECTION:=firmware
  CATEGORY:=Firmware
  TITLE:=HG5380A/HG5580A validated AN7583 NOWIFI NPU firmware
  DEPENDS:=@TARGET_airoha_an7583
endef

define Build/Compile
endef

define Package/fiberhome-an7583-npu-firmware/install
	$(INSTALL_DIR) $(1)/lib/firmware/airoha
	$(INSTALL_DATA) ./files/an7583_npu_rv32_clanker.bin $(1)/lib/firmware/airoha/
	$(INSTALL_DATA) ./files/an7583_npu_data_clanker.bin $(1)/lib/firmware/airoha/
endef

$(eval $(call BuildPackage,fiberhome-an7583-npu-firmware))
