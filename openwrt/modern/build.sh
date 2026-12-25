#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
modern="$repo/openwrt/modern"
release=v25.12.7
commit=9b2171e9c4934faed2e074f9075c26686b55b505
target="${1:-bcm2709}"
work="${2:-$HOME/heatermeter-build/$release/$target}"
mode="${3:-build}"
case "$target" in
  bcm2708) profile=rpi ;;
  bcm2709) profile=rpi-2 ;;
  *) echo "Supported initial targets: bcm2708 (Pi 1/Zero W), bcm2709 (Pi 2/3/Zero 2 W)" >&2; exit 2 ;;
esac
case "$mode" in configure|build) ;; *) echo "Mode must be configure or build" >&2; exit 2;; esac
[[ "$(uname -s)" == Linux && "$(id -u)" != 0 ]] || { echo "Use an unprivileged Linux build host." >&2; exit 2; }
mkdir -p "$work"
work="$(cd "$work" && pwd)"
[[ "$work" != *[[:space:]]* && "$repo" != *[[:space:]]* ]] || { echo 'OpenWrt build paths must not contain whitespace' >&2; exit 2; }
case "$work" in "$repo"|"$repo"/*) echo "Build directory must be outside the source repository" >&2; exit 2;; esac
src="$work/openwrt"
if [[ ! -d "$src/.git" ]]; then
  git clone --depth 1 --branch "$release" https://github.com/openwrt/openwrt.git "$src"
fi
[[ "$(git -C "$src" rev-parse HEAD)" == "$commit" ]] || {
  echo "Unexpected OpenWrt revision; use a fresh build directory." >&2; exit 2;
}
# Copy our feed outside the OpenWrt checkout, separate from the 2017 packages.
feed="$work/heatermeter-feed"
mkdir -p "$feed/linkmeter" "$feed/liblmfit-lua" "$feed/rrdtool"
cp -a "$repo/openwrt/package/linkmeter/." "$feed/linkmeter/"
cp -a "$repo/openwrt/package/liblmfit-lua/." "$feed/liblmfit-lua/"
cp -a "$modern/packages/rrdtool/." "$feed/rrdtool/"
cp -a "$modern/packages/linkmeter/." "$feed/linkmeter/"
python3 "$modern/prepare-runtime.py" "$feed/linkmeter"
# Never build with the legacy host/firmware/stash and router-specific patches.
rm -rf "$feed/linkmeter/targets/bcm2708/lib/preinit"
rm -rf "$feed/linkmeter/targets/bcm2708/usr/lib"
# The old SDK used a dedicated AVR update helper and auto-flashed on install.
# Initial modern images deliberately do not program the AVR.
rm -f "$feed/linkmeter/root/usr/bin/avrupdate"
install -m 0755 "$modern/runtime/avrupdate" "$feed/linkmeter/root/usr/bin/avrupdate"
install -m 0755 "$modern/runtime/config_wifi" "$feed/linkmeter/targets/bcm2708/etc/init.d/config_wifi"
install -m 0755 "$modern/runtime/wifi-client" "$feed/linkmeter/targets/bcm2708/usr/bin/wifi-client"
install -m 0755 "$modern/runtime/linkmeterd" "$feed/linkmeter/root/etc/init.d/linkmeterd"
install -m 0755 "$modern/runtime/uci-defaults" "$feed/linkmeter/config/linkmeter.uci-defaults"
# New toolchains require PIC and libraries after objects in the Lua module.
printf '%s\n' 'override CFLAGS += -fPIC -Os -I./lmfit -Wall' 'OBJ = lualmfit.o lmfit/lmmin.o' 'lmfit: $(OBJ)' '	$(CC) $(LDFLAGS) -shared -o lmfit.so $(OBJ) -lm -llua' > "$feed/liblmfit-lua/src/Makefile"
cd "$src"
# The release contains exact feed revisions rather than floating branches.
cp feeds.conf.default feeds.conf
printf 'src-link heatermeter %s\n' "$feed" >> feeds.conf
./scripts/feeds update -a
./scripts/feeds install -a -p heatermeter
./scripts/feeds install -a
cp "$modern/config/common.config" .config
printf 'CONFIG_TARGET_bcm27xx=y\nCONFIG_TARGET_bcm27xx_%s=y\nCONFIG_TARGET_bcm27xx_%s_DEVICE_%s=y\n' "$target" "$target" "$profile" >> .config
# Use the hardware UART, not a Linux console. OpenWrt already maps PL011 to GPIO14/15
# on Pi Zero W / Pi 3. Explicitly enable UART on all selected models.
sed -i 's/ console=serial0,115200//g' target/linux/bcm27xx/image/cmdline.txt
grep -qxF 'enable_uart=1' target/linux/bcm27xx/image/config.txt || printf '\n[all]\nenable_uart=1\n' >> target/linux/bcm27xx/image/config.txt
make defconfig
for symbol in "TARGET_bcm27xx_${target}_DEVICE_$profile" PACKAGE_linkmeter PACKAGE_liblmfit-lua PACKAGE_rrdtool PACKAGE_luci-compat PACKAGE_firewall4; do
  grep -qx "CONFIG_${symbol}=y" .config || { echo "Required option unset: $symbol" >&2; exit 1; }
done
mkdir -p "$work/output"
cp .config "$work/output/build.config"
{
  printf 'OpenWrt %s %s\n' "$release" "$commit"
  printf 'HeaterMeter %s\n' "$(git -C "$repo" rev-parse HEAD)"
  cat feeds.conf.default
} > "$work/output/source-lock.txt"
[[ "$mode" == build ]] || exit 0
jobs="${JOBS:-$(nproc)}"
make -j"$jobs" download
# Fail normally; preserve the full log for debugging instead of hiding errors.
make -j"$jobs" V=s 2>&1 | tee "$work/output/build.log"
output="$src/bin/targets/bcm27xx/$target"
find "$output" -maxdepth 1 -type f \( -name '*factory.img.gz' -o -name '*.manifest' -o -name 'sha256sums' -o -name 'profiles.json' \) -exec cp {} "$work/output/" \;
# Publish only fresh-card factory images, not in-place sysupgrade images.
compgen -G "$work/output/*factory.img.gz" >/dev/null || { echo "No factory image produced" >&2; exit 1; }
(cd "$work/output" && sha256sum *factory.img.gz > factory.sha256)
