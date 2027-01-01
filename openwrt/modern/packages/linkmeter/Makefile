# Modern packaging for OpenWrt 25.12; original sources remain in openwrt/package.
include $(TOPDIR)/rules.mk
PKG_NAME:=linkmeter
PKG_VERSION:=15.0.1
PKG_RELEASE:=1
PKG_BUILD_PARALLEL:=1
PKG_LICENSE:=MIT
include $(INCLUDE_DIR)/package.mk

define Package/linkmeter
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=LinkMeter BBQ controller (experimental modern port)
  DEPENDS:=+rrdtool +liblmfit-lua +lua +libuci-lua +luci-compat +luci-lib-nixio +luci-lib-jsonc +libiwinfo-lua +curl +ca-bundle
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(CP) jssrc $(PKG_BUILD_DIR)/
endef

define Build/Compile
	find $(PKG_BUILD_DIR)/jssrc -type f -name '1??-*' | sort | xargs cat > $(PKG_BUILD_DIR)/jquery-all.js
endef

define Package/linkmeter/install
	$(CP) ./root/* $(1)/
	$(INSTALL_DIR) $(1)/etc/init.d $(1)/usr/bin $(1)/etc/uci-defaults $(1)/usr/lib/lua
	$(INSTALL_BIN) ./targets/bcm2708/etc/init.d/config_wifi $(1)/etc/init.d/
	$(INSTALL_BIN) ./targets/bcm2708/usr/bin/wifi-client $(1)/usr/bin/
	$(LN) -sf wifi-client $(1)/usr/bin/wifi-ap
	$(CP) ./luasrc/* $(1)/usr/lib/lua/
	$(INSTALL_DIR) $(1)/www/luci-static/resources/js
	$(CP) ./htdocs/* $(1)/www/
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/jquery-all.js $(1)/www/luci-static/resources/js/
	$(INSTALL_DATA) ./config/email.txt $(1)/usr/share/linkmeter/
	$(INSTALL_BIN) ./config/linkmeter.uci-defaults $(1)/etc/uci-defaults/90_linkmeter
	$(LN) -sf ../lib/lua/lmclient.lua $(1)/usr/bin/lmclient
endef

define Package/linkmeter/conffiles
/etc/config/linkmeter
endef

$(eval $(call BuildPackage,linkmeter))
