#!/bin/sh
#
# Build the simplewan + luci-app-simplewan packages with an OpenWrt SDK and
# assemble a single feed directory.
#
# Usage:
#   scripts/build-feed.sh /path/to/openwrt-sdk [output-dir]
#
# The package format follows the SDK: OpenWrt 25.12 and later build apk
# packages, earlier releases build opkg (ipk) packages.
#
#   apk:  if APK_SIGN_KEY points at an ECDSA P-256 private key (PEM), the
#         packages.adb index is signed with it. Otherwise it is left unsigned.
#   opkg: the Packages index is left unsigned; sign it afterwards with usign
#         (the script prints the command).
#
# Set SIMPLEWAN_SOURCE_DIR to build the daemon from a local checkout (for
# example, this repository) instead of fetching PKG_SOURCE_VERSION from git.
# The SDK then builds inside that directory, leaving its build state there
# (clean it up with git clean -fd).
#
# The daemon is cross-compiled with the go command on PATH, which must
# satisfy the go directive in go.mod (with GOTOOLCHAIN=auto, the default, an
# older go downloads the required toolchain).
#
set -eu

command -v go >/dev/null || { echo "build-feed.sh: go not found on PATH" >&2; exit 1; }

SDK="${1:?usage: build-feed.sh /path/to/openwrt-sdk [output-dir]}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${2:-$REPO_ROOT/public}"

SHA="$(cd "$REPO_ROOT" && git rev-parse HEAD)"

rm -rf "$SDK/package/simplewan" "$SDK/package/luci-app-simplewan"
cp -r "$REPO_ROOT/openwrt/simplewan" "$SDK/package/simplewan"
cp -r "$REPO_ROOT/luci-app-simplewan" "$SDK/package/luci-app-simplewan"

cd "$SDK"
./scripts/feeds update -a
./scripts/feeds install luci-base

# Build the exact committed revision.
sed -i.bak "s/^PKG_SOURCE_VERSION:=.*/PKG_SOURCE_VERSION:=$SHA/" package/simplewan/Makefile
rm -f package/simplewan/Makefile.bak

make defconfig
# The SDK treats runtime dependencies (the kernel modules, luci-base and its
# whole C dependency tree) as build dependencies, and would compile and
# package all of them. Neither package links against anything, and the feed
# publishes only our two packages, so skip them with NO_DEPS=1. The one thing
# needed is luci-base/host, which provides the jsmin and po2lmo tools used by
# luci.mk (without jsmin, the JavaScript would silently ship unminified).
make package/simplewan/compile NO_DEPS=1 ${SIMPLEWAN_SOURCE_DIR:+USE_SOURCE_DIR="$SIMPLEWAN_SOURCE_DIR"} V=s
make package/feeds/luci/luci-base/host/compile V=s
make package/luci-app-simplewan/compile NO_DEPS=1 V=s

if grep -q '^CONFIG_USE_APK=y' .config; then
	FORMAT=apk
else
	FORMAT=ipk
fi

mkdir -p "$OUT"
rm -f "$OUT"/*.apk "$OUT"/*.ipk "$OUT"/packages.adb "$OUT"/Packages "$OUT"/Packages.gz "$OUT"/Packages.sig
# Publish only our packages; dependencies come from the official feeds.
# apk names packages <name>-<version>.apk, opkg <name>_<version>_<arch>.ipk.
for p in simplewan luci-app-simplewan; do
	if [ "$FORMAT" = apk ]; then
		find bin/packages -name "${p}-[0-9]*.apk" -exec cp {} "$OUT/" \;
	else
		find bin/packages -name "${p}_*.ipk" -exec cp {} "$OUT/" \;
	fi
done

n="$(find "$OUT" -maxdepth 1 -name "*.$FORMAT" | wc -l)"
if [ "$n" -ne 2 ]; then
	echo "expected 2 .$FORMAT packages in $OUT, found $n" >&2
	exit 1
fi

if [ "$FORMAT" = apk ]; then
	( cd "$OUT" && "$SDK/staging_dir/host/bin/apk" mkndx \
		--allow-untrusted \
		${APK_SIGN_KEY:+--sign "$APK_SIGN_KEY"} \
		--output packages.adb \
		*.apk )
else
	# ipkg-make-index.sh hashes packages via $MKHASH (normally exported by make).
	export MKHASH="$SDK/staging_dir/host/bin/mkhash"
	( cd "$OUT" && "$SDK/scripts/ipkg-make-index.sh" . > Packages && gzip -fk Packages )
fi

echo
echo "$FORMAT feed assembled in: $OUT"
if [ "$FORMAT" = apk ]; then
	if [ -n "${APK_SIGN_KEY:-}" ]; then
		echo "packages.adb is signed with $APK_SIGN_KEY."
	else
		echo "packages.adb is unsigned; set APK_SIGN_KEY to sign it."
	fi
else
	echo "Sign it with:"
	echo "  usign -S -m \"$OUT/Packages\" -s <path-to-secret> -x \"$OUT/Packages.sig\""
fi
