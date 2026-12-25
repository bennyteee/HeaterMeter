# HeaterMeter / OpenWrt modernization (experimental)
This branch is the initial port to **OpenWrt 25.12.7**, Linux 6.12. The legacy build and the original AVR sources are retained unchanged. Do **not** upgrade your existing SD card with this branch. This is a development image until cross-build and bench tests have passed.

## Scope
* Pinned OpenWrt tag and commit; the release's own feed lock file is preserved.
* Two initial profiles: `bcm2708/rpi` (Pi 1 / original Zero W), `bcm2709/rpi-2` (32-bit Pi 2/3 and Zero 2 W). Confirm the actual hardware before choosing.
* Keep ATmega firmware and serial protocol. Modern images will not flash an AVR or change its fuses, including on startup. AVR programming and firmware-upload UI are deliberately disabled until the GPIO/SPI port is bench-tested.
* Use stock current kernel, wireless drivers, network stack, firewall and LuCI Lua compatibility runtime. Do not apply the 2017 firmware/kernel/LuCI patches.
* Headless RRDtool 1.11.0 (verified release archive SHA-256), built for Lua 5.1 without the old custom graph patches; liblmfit built with PIC.
* Modern procd supervision, explicit UART, and no serial kernel console; no automatic SD partition creation. Archives use persistent root overlay; flash endurance and available space need validation.
* Wi-Fi setup accepts explicitly supplied credentials, does not execute config files, avoids a passwordless recovery AP, and uses current UCI syntax.
* Disable default external registration; keep the stock firewall and TLS verification. This does not constitute a complete security audit.

## Build on Linux
Use a non-root Ubuntu 24.04 account with at least 40 GB free space (a clean full build can need more), and no spaces in the path:
```sh
sudo apt update
sudo apt install build-essential clang flex bison g++ gawk gcc-multilib gettext git libncurses-dev libssl-dev python3 python3-setuptools rsync swig unzip zlib1g-dev file wget libelf-dev ccache lua5.1
bash openwrt/modern/tests/check.sh
bash openwrt/modern/build.sh bcm2709 "$HOME/hm-dev/pi3" configure
bash openwrt/modern/build.sh bcm2709 "$HOME/hm-dev/pi3" build
```
Set JOBS to limit parallelism. The build script checks the pinned source revision, validates required Kconfig symbols and writes a source lock, effective configuration, log, manifest, factory image and checksum to the build directory's output subdirectory. For Pi Zero W use bcm2708. No sysupgrade image is delivered for migration.

GitHub Actions: pushes to the modernization branch run source checks and a bcm2709 full build automatically. Once the workflow exists on the default branch, **Experimental OpenWrt port** can also be started manually to select target and configure or build. The full job is experimental and may require a larger Linux runner if disk/time is insufficient. Never deploy a failed or unchecked artifact.

## Fresh-card provisioning (not yet hardware verified)
1. Shut down the smoker/HeaterMeter and clone the original SD card. Use a separate SD card for development.
2. Flash only the verified factory image for the exact board. On its FAT boot partition create `heatermeter-wifi.txt` (or use a FAT32 USB stick with `config.txt`).
3. Example WPA2 client:
   ```ini
   wifi_ssid='Your WiFi'
   wifi_password='Your password'
   wifi_mode=sta
   wifi_encryption=psk2
   ```
   For password-protected AP: use mode=ap, an SSID of your choice, a password of at least 8 characters, band=2 and channel=6, as `wifi_mode=ap`, `wifi_band=2` and `wifi_channel=6`. Connect to the AP at 192.168.201.1.
4. Or connect directly via the Pi Ethernet port (not the HeaterMeter blower jack); set computer address 192.168.200.2/24, browse 192.168.200.1. DHCP serving on wired LAN is intentionally disabled.
5. Set a strong root password immediately via LuCI; keep on a trusted LAN, no internet port forwarding. Dashboard: `/cgi-bin/luci/lm`. API: `/cgi-bin/luci/lm/api/status`. Existing `/luci` alias is a compatibility attempt, still needs checking.
6. Remove the USB stick after provisioning. Boot credentials are removed after commands succeed (not after association is proven); USB files are never changed.

## Validation gates
- [ ] Source checks and cross-build pass for both targets.
- [ ] Factory image boots on the actual Pi with the original AVR unchanged; verify UART, no kernel console on serial, no unintended reset/programming.
- [ ] Validate local network and Wi-Fi (WPA2 client and protected AP), IP access, no DHCP server on wired LAN, no external registration by default.
- [ ] Verify root authentication, API reads/writes, legacy clients, LuCI templates, live status and event stream; audit access before enabling any remote use.
- [ ] Validate RRD create/update/fetch, archive/restore, alarms, timekeeping, persistence and restart recovery. Existing RRD binary files may be architecture/version specific; export before switching.
- [ ] Confirm pit temperature, probes, blower/servo, setpoint and alarms on bench with no live fire; power-cycle and test loss of network/Pi while verifying standalone AVR behavior.
- [ ] Port and test AVR programming with modern GPIO/SPI if needed; do not use this build to update AVR firmware.
- [ ] Design and validate migration/rollback and backups; use original card until these gates pass.

Known limitations: not a drop-in replacement; the old LuCI admin firmware panel, custom Pi pages, SSDP and legacy SMTP UI are not included. No automatic AP fallback yet. No in-place migration or automatic AVR programming. The modern port uses Lua compatibility modules rather than rewriting the dashboard; some legacy LuCI calls or RRDtool build flags may need follow-up after the first Linux build. The legacy user interface must be exercised before deployment.
