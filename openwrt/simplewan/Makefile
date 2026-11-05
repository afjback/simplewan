#
# Minimal two-WAN failover daemon for OpenWrt.
#
# SPDX-License-Identifier: MIT
#

include $(TOPDIR)/rules.mk

PKG_NAME:=simplewan
PKG_VERSION:=0.2.3
PKG_RELEASE:=1

PKG_SOURCE_PROTO:=git
PKG_SOURCE_URL:=https://github.com/filippo-agent/simplewan.git
# CI overrides PKG_SOURCE_VERSION with the built commit/tag.
PKG_SOURCE_VERSION:=v$(PKG_VERSION)
PKG_MIRROR_HASH:=skip

PKG_MAINTAINER:=Filippo's Claude Agent <claude@filippo.io>
PKG_LICENSE:=MIT
PKG_LICENSE_FILES:=LICENSE

PKG_BUILD_PARALLEL:=1

include $(INCLUDE_DIR)/package.mk

# simplewand is pure Go (no cgo), so it is cross-compiled with the build
# host's Go toolchain rather than the packages feed's golang/host, which
# bootstraps Go from source. go.mod sets the required Go version.
# golang-values.mk only derives the GOARCH/GOARM/... values for the target.
include $(TOPDIR)/feeds/packages/lang/golang/golang-values.mk

GO_BUILD_ENV:= \
	CGO_ENABLED=0 \
	GOOS=$(GO_OS) \
	GOARCH=$(GO_ARCH) \
	$(if $(GO_386),GO386=$(GO_386)) \
	$(if $(GO_AMD64),GOAMD64=$(GO_AMD64)) \
	$(if $(GO_ARM),GOARM=$(GO_ARM)) \
	$(if $(GO_ARM64),GOARM64=$(GO_ARM64)) \
	$(if $(GO_MIPS),GOMIPS=$(GO_MIPS)) \
	$(if $(GO_MIPS64),GOMIPS64=$(GO_MIPS64)) \
	$(if $(GO_PPC64),GOPPC64=$(GO_PPC64))

# The binary is stripped by the Go linker (-s -w); OpenWrt's sstrip would
# corrupt it.
RSTRIP:=:

define Package/simplewan
  SECTION:=net
  CATEGORY:=Network
  SUBMENU:=Routing and Redirection
  TITLE:=Minimal two-WAN failover daemon
  URL:=https://github.com/filippo-agent/simplewan
  DEPENDS:=$(GO_ARCH_DEPENDS) +ca-bundle +kmod-nf-conntrack-netlink
endef

define Package/simplewan/description
  A small failover daemon: it pings a target out of each WAN (bound to the
  WAN's device), tracks health with hysteresis and a recovery hold, and
  reorders the IPv4 default routes so the preferred healthy WAN wins. It never
  blackholes traffic and never tears routing down. Optional Postmark email on
  failover/recovery.
endef

define Package/simplewan/conffiles
/etc/config/simplewan
endef

define Build/Compile
	cd $(PKG_BUILD_DIR) && $(GO_BUILD_ENV) go build -trimpath -buildvcs=false \
		-ldflags "-s -w -X main.version=$(PKG_VERSION)-r$(PKG_RELEASE)" \
		-o $(PKG_BUILD_DIR)/bin/simplewand ./cmd/simplewand
endef

define Package/simplewan/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/simplewand $(1)/usr/bin/simplewand

	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/etc/config/simplewan $(1)/etc/config/simplewan

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/simplewan $(1)/etc/init.d/simplewan
endef

$(eval $(call BuildPackage,simplewan))
