# Modern RRDtool; the headless LinkMeter graph uses the Lua data API.
include $(TOPDIR)/rules.mk
PKG_NAME:=rrdtool
PKG_VERSION:=1.11.0
PKG_RELEASE:=1
PKG_SOURCE:=rrdtool-$(PKG_VERSION).tar.gz
PKG_SOURCE_URL:=https://github.com/oetiker/rrdtool-1.x/releases/download/v$(PKG_VERSION)/
PKG_HASH:=24c345b5c077c1b2b2fcbc1a364f1da051650fb6743ad5213096adc04c862ed4
PKG_LICENSE:=GPL-2.0-or-later
PKG_LICENSE_FILES:=COPYING
PKG_BUILD_PARALLEL:=1
PKG_INSTALL:=1
include $(INCLUDE_DIR)/package.mk

define Package/rrdtool
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=RRDtool with Lua 5.1 bindings (no graph renderer)
  DEPENDS:=+glib2 +liblua +libpthread +libxml2
endef

CONFIGURE_ARGS += --enable-shared --disable-static --disable-rpath \
	--disable-docs --disable-examples --disable-rrdcgi --disable-rrd_graph \
	--disable-rrdcached --disable-libdbi --disable-librados --disable-libwrap \
	--disable-perl --disable-python --disable-ruby --disable-tcl --disable-lua
CONFIGURE_VARS += rd_cv_ieee_works=yes rd_cv_null_realloc=nope

# Do not invoke the upstream Lua configure probe: it runs host Lua and assumes
# the host and target ABI match. Build the binding explicitly for target Lua 5.1.
define Build/Compile
	$(call Build/Compile/Default)
	$(SED) 's/luaL_error(L, rrd_get_error())/luaL_error(L, "%s", rrd_get_error())/g' $(PKG_BUILD_DIR)/bindings/lua/rrdlua.c
	$(TARGET_CC) $(TARGET_CPPFLAGS) $(TARGET_CFLAGS) $(FPIC) -shared \
		-I$(PKG_BUILD_DIR) -I$(PKG_BUILD_DIR)/src -DLUA51 -DLIB_VERSION='"$(PKG_VERSION)"' \
		-o $(PKG_BUILD_DIR)/rrd.so $(PKG_BUILD_DIR)/bindings/lua/rrdlua.c \
		-L$(PKG_BUILD_DIR)/src/.libs $(TARGET_LDFLAGS) -lrrd -llua -lm
endef

define Package/rrdtool/install
	$(INSTALL_DIR) $(1)/usr/lib $(1)/usr/lib/lua $(1)/usr/bin
	$(CP) $(PKG_INSTALL_DIR)/usr/lib/librrd.so.* $(1)/usr/lib/
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/rrd.so $(1)/usr/lib/lua/
	$(INSTALL_BIN) $(PKG_INSTALL_DIR)/usr/bin/rrdtool $(1)/usr/bin/
endef

$(eval $(call BuildPackage,rrdtool))
