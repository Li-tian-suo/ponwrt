include $(TOPDIR)/rules.mk

PKG_NAME:=airoha-en7581-mt7916-npu-firmware
PKG_RELEASE:=22

NPU_ALT_REV:=8872070fc3859fe45b41af8acc72be2553ecce71
NPU_ALT_DIR:=$(DL_DIR)/sirherobrine23-clankernpu-$(NPU_ALT_REV)-an7581-mt7916-r13-ct2-compact1
NPU_ALT_PATCH_DIR:=./patches-sirherobrine23
NPU_ALT_PATCHES:=001-an7581-kite-tdma-length-bounds.patch 002-an7581-kite-pipeline-ownership.patch 003-an7581-kite-tdma-serialize.patch 004-an7581-kite-rx-ba-bounds.patch 005-an7581-kite-host-queue-ownership.patch 006-an7581-kite-bufid-ownership.patch 007-an7581-kite-rxd-init-transaction.patch 008-an7581-sram-allocation-bounds.patch 009-an7581-kite-rx-chain-integrity.patch 010-an7581-kite-reorder-pool-ownership.patch 011-an7581-kite-ba-node-lifetime.patch 012-an7581-kite-ba-transaction.patch 013-an7581-kite-host-dma-timeout.patch 014-an7581-kite-tdma-queue-guards.patch 015-an7581-kite-host-dma-clear-diagnostics.patch 016-an7581-kite-rx-ownership-order.patch 017-kite-r13-rx-progress.patch 018-kite-an7581-port1-window.patch 019-kite-ba-order-and-timeout.patch 020-kite-ba-preserve-partial.patch 021-kite-single-return-owner.patch 022-kite-host-ring-backpressure.patch 023-kite-drain-ready-5g-bursts.patch 024-kite-batch-host-producer-index.patch 025-kite-overlap-host-descriptor-publication.patch 026-kite-prepare-next-frame-during-host-dma.patch 027-kite-retire-previous-frame-under-next-dma.patch 028-kite-bulk-host-handoff.patch 029-kite-compact-pinode.patch
PKG_CONFIG_DEPENDS+=CONFIG_AIROHA_MT7916_NPU_VENDOR_98K CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23

ifeq ($(CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23),y)
  PKG_RELEASE:=32
  NPU_PROVIDER_ID:=sirherobrine23
else
  NPU_PROVIDER_ID:=vendor-98k
endif
ifeq ($(CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23),y)
  PKG_FILE_DEPENDS+=$(wildcard $(NPU_ALT_DIR)/*) $(addprefix $(NPU_ALT_PATCH_DIR)/,$(NPU_ALT_PATCHES))
endif

PKG_CONFIG_DEPENDS+=CONFIG_AIROHA_MT7916_TDMA_LENGTH_GUARD
PKG_CONFIG_DEPENDS+=CONFIG_AIROHA_MT7916_PIPELINE_ORDER
PKG_CONFIG_DEPENDS+=CONFIG_AIROHA_MT7916_TDMA_ENQUEUE_LOCK

include $(INCLUDE_DIR)/package.mk

define Package/airoha-en7581-mt7916-npu-firmware
  SECTION:=firmware
  CATEGORY:=Firmware
  TITLE:=Airoha EN7581 MT7916 NPU firmware
  DEPENDS:=@TARGET_airoha_an7581
endef

define Package/airoha-en7581-mt7916-npu-firmware/description
  Select the vendor 98K firmware or experimental Sirherobrine23/ClankerNPU
  for EN7581 MT7916 WiFi RX hardware offload.
endef

define Package/airoha-en7581-mt7916-npu-firmware/config
	choice
		prompt "EN7581 MT7916 NPU firmware provider"
		default AIROHA_MT7916_NPU_SIRHEROBRINE23 if TARGET_airoha_an7581_DEVICE_fiberhome_hg5585f-ct && !TARGET_MULTI_PROFILE
		default AIROHA_MT7916_NPU_VENDOR_98K
		config AIROHA_MT7916_NPU_VENDOR_98K
			bool "Vendor 98K"
		config AIROHA_MT7916_NPU_SIRHEROBRINE23
			bool "Sirherobrine23/ClankerNPU (experimental)"
			help
			  Run bash scripts/build-sirherobrine23-npu.sh before building.
			  Host ABI and hardware validation are still required.
	endchoice
	config AIROHA_MT7916_TDMA_LENGTH_GUARD
		bool "Reject invalid MT7916 NPU TDMA packet lengths"
		depends on AIROHA_MT7916_NPU_VENDOR_98K
		default y
		help
		  Drop packets whose RX length is at most the parsed header length
		  plus two bytes, before the vendor NPU can submit a wrapped TDMA
		  length. The original firmware files remain unchanged.
	config AIROHA_MT7916_PIPELINE_ORDER
		bool "Order the MT7916 NPU dual-core RX handoff"
		depends on AIROHA_MT7916_TDMA_LENGTH_GUARD
		default y
		help
		  Publish the packet length before the ready buffer ID, and finish
		  reading a slot before releasing it to the producer. Add RV32 fences
		  around these ownership transfers. Requires the TDMA length guard.
	config AIROHA_MT7916_TDMA_ENQUEUE_LOCK
		bool "Serialize MT7916 NPU TDMA enqueue"
		depends on AIROHA_MT7916_PIPELINE_ORDER
		default y
		help
		  Serialize shared TDMA ring producers with firmware hardware lock 10.
		  Fence lock acquisition, descriptor publication and the TDMA doorbell.
		  Reject invalid buffer IDs and descriptor lengths. The trampoline
		  occupies reserved instruction memory above the per-core stacks.
endef

ifeq ($(CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23),y)
define Build/Compile
	[ -f "$(NPU_ALT_DIR)/SHA256SUMS" ] || { echo "Run bash scripts/build-sirherobrine23-npu.sh first" >&2; exit 1; }
	grep -qx '$(NPU_ALT_REV)' "$(NPU_ALT_DIR)/source.commit"
	(cd "$(NPU_ALT_PATCH_DIR)" && sha256sum $(NPU_ALT_PATCHES)) | cmp - "$(NPU_ALT_DIR)/source.patches.sha256"
	(cd "$(NPU_ALT_DIR)" && sha256sum -c SHA256SUMS)
	test -s "$(NPU_ALT_DIR)/en7581_mt7916_npu_rv32.bin"
	test -s "$(NPU_ALT_DIR)/en7581_mt7916_npu_data.bin"
	$(INSTALL_DIR) $(PKG_BUILD_DIR)/selected
	$(INSTALL_DATA) "$(NPU_ALT_DIR)/en7581_mt7916_npu_rv32.bin" $(PKG_BUILD_DIR)/selected/en7581_MT7916_npu_rv32.bin
	$(INSTALL_DATA) "$(NPU_ALT_DIR)/en7581_mt7916_npu_data.bin" $(PKG_BUILD_DIR)/selected/en7581_MT7916_npu_data.bin
endef
else
define Build/Compile
	$(if $(CONFIG_AIROHA_MT7916_TDMA_LENGTH_GUARD),$(STAGING_DIR_HOST)/bin/python3 \
		./tools/tdma_length_guard.py ./files/en7581_MT7916_npu_rv32.bin \
		$(PKG_BUILD_DIR)/en7581_MT7916_npu_rv32.bin)
	$(if $(CONFIG_AIROHA_MT7916_PIPELINE_ORDER),$(STAGING_DIR_HOST)/bin/python3 \
		./tools/pipeline_order.py $(PKG_BUILD_DIR)/en7581_MT7916_npu_rv32.bin \
		$(PKG_BUILD_DIR)/en7581_MT7916_npu_rv32.bin)
	$(if $(CONFIG_AIROHA_MT7916_TDMA_ENQUEUE_LOCK),$(STAGING_DIR_HOST)/bin/python3 \
		./tools/tdma_enqueue_lock.py $(PKG_BUILD_DIR)/en7581_MT7916_npu_rv32.bin \
		$(PKG_BUILD_DIR)/en7581_MT7916_npu_rv32.bin)
endef
endif

define Package/airoha-en7581-mt7916-npu-firmware/install
	$(INSTALL_DIR) $(1)/lib/firmware/airoha
	$(INSTALL_DATA) $(if $(CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23),$(PKG_BUILD_DIR)/selected,$(if $(CONFIG_AIROHA_MT7916_TDMA_LENGTH_GUARD),$(PKG_BUILD_DIR),./files))/en7581_MT7916_npu_rv32.bin \
		$(1)/lib/firmware/airoha/en7581_MT7916_npu_rv32.bin
	$(INSTALL_DATA) $(if $(CONFIG_AIROHA_MT7916_NPU_SIRHEROBRINE23),$(PKG_BUILD_DIR)/selected,./files)/en7581_MT7916_npu_data.bin \
		$(1)/lib/firmware/airoha/en7581_MT7916_npu_data.bin
	# Match the NPU platform-driver mode to the selected firmware pair.
	printf '%s' '$(NPU_PROVIDER_ID)' > $(1)/lib/firmware/airoha/en7581_MT7916_npu_provider
endef

$(eval $(call BuildPackage,airoha-en7581-mt7916-npu-firmware))
