#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
helper="$PWD/runtime/wifi-client"
# All tests validate input only; they never change host networking.
cat > "$tmp/good" <<'EOF'
wifi_ssid='Home BBQ'
wifi_password='password with spaces'
wifi_encryption=psk2
wifi_mode=sta
EOF
sh "$helper" --check-file "$tmp/good"
printf 'wifi_ssid="A Network"\r\nwifi_password="12345678"\r\nwifi_mode=ap\r\nwifi_band=2\r\nwifi_channel=6\r\n' > "$tmp/crlf"
sh "$helper" --check-file "$tmp/crlf"
cd "$tmp"
cat > literal <<'EOF'
wifi_ssid=$(touch executed)
wifi_password='abcdefgh'
EOF
sh "$helper" --check-file literal
test ! -e executed
cd - >/dev/null
printf 'wifi_ssid=heatermeter\nwifi_mode=ap\nwifi_encryption=none\n' > "$tmp/open"
if sh "$helper" --check-file "$tmp/open"; then echo 'Open AP should be rejected'; exit 1; fi
printf 'wifi_ssid=foo\nwifi_password=short\n' > "$tmp/short"
if sh "$helper" --check-file "$tmp/short"; then echo 'Short key should be rejected'; exit 1; fi
printf 'wifi_ssid=foo\nwifi_password=12345678\nwifi_band=9\n' > "$tmp/band"
if sh "$helper" --check-file "$tmp/band"; then echo 'Invalid band should be rejected'; exit 1; fi
echo "Wi-Fi config validation tests passed"
