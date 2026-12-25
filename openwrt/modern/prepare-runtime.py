#!/usr/bin/env python3
"""Apply narrowly scoped runtime ports to the staged modern package only."""
import sys
from pathlib import Path

root = Path(sys.argv[1])

def edit(name, old, new):
    path = root / name
    data = path.read_text()
    if data.count(old) != 1:
        raise SystemExit(f"Port anchor missing or ambiguous in {name}: {old[:80]!r}")
    path.write_text(data.replace(old, new, 1))

daemon = "luasrc/linkmeterd.lua"
# Explicit UART chosen by the modern first-boot defaults. Keep procd in charge.
edit(daemon, '  prepare_daemon()\n  if uci.cursor()', '  local ok, code, err = prepare_daemon()\n  if not ok then\n    nixio.syslog("err", err or tostring(code))\n    os.exit(1)\n  end\n  if uci.cursor()')
# Disable the old SPI recovery routine without affecting standalone control.
edit(daemon, '''      nixio.syslog("warning", "No response from HeaterMeter, running avrupdate")
      lmdStop()
      if os.execute("/usr/bin/avrupdate -d") ~= 0 then
        nixio.syslog("err", "avrupdate failed")
      else
        nixio.syslog("info", "avrupdate OK")
      end
      lmdStart()''', '''      nixio.syslog("warning", "No AVR response; check UART and hardware (automatic programming disabled)")''')
# Shell 'stty' is provided by BusyBox, but its installed path can differ.
edit(daemon, '"/bin/stty -F "', '"stty -F "')
# Avoid calling the legacy flash handler (missing LuCI controller) or reset command.
edit(daemon, '  os.execute("jffs2reset -y -r")', '  nixio.syslog("warning", "AVR requested full host reset; use the OpenWrt reset procedure instead")')
admin = "luasrc/luci/controller/linkmeter/lmadmin.lua"
edit(admin, '  entry({"admin", "lm", "fw"}, call("action_fw"), "AVR Firmware", 40)\n', '')
edit(admin, '  if node.inreq and nixio.fs.access("/usr/share/linkmeter/alarm") then', '  if nixio.fs.access("/usr/share/linkmeter/alarm") then')
edit(admin, '''    local cmd = '/usr/bin/wifi-client -s %q -e %q -m %q' % { ssid, encrypt, mode}
    if key then cmd = cmd .. (' -p %q' % { key }) end
    if band then cmd = cmd .. ' -b ' .. band end''', '''    local quote = require("luci.util").shellquote
    local cmd = '/usr/bin/wifi-client -s ' .. quote(ssid) .. ' -e ' .. quote(encrypt) .. ' -m ' .. quote(mode)
    if key then cmd = cmd .. ' -p ' .. quote(key) end
    if band then cmd = cmd .. ' -b ' .. quote(band) end''')
edit(admin, "      cmd = cmd .. ' -c ' .. channel", "      cmd = cmd .. ' -c ' .. quote(channel)")
# The modern helper reloads the network itself, including DHCP and firewall.
edit(admin, '    luci.util.ubus("network", "reload", {})\n', '')
api = "luasrc/luci/controller/linkmeter/api.lua"
edit(api, '  entry({"lm", "api", "fw"}, call("action_api_fw")).leaf = true\n', '')
# No code or secrets from the Wi-Fi scan should be taken as markup.
wifi = "luasrc/luci/view/linkmeter/wifi.htm"
edit(wifi, "    var ssid = item.ssid;", "    var ssid = $('<div>').text(item.ssid || '').html().replace(/\"/g, '&quot;').replace(/'/g, '&#39;');")
edit(wifi, "'<big><strong>' + item.ssid + '</strong></big><br />' +", "'<big><strong>' + ssid + '</strong></big><br />' +")
# Default external registration is disabled in first-boot configuration.
# Remove TLS-verification bypass for notification HTTP calls.
alarm = root / "root/usr/share/linkmeter/alarm"
data = alarm.read_text()
alarm.write_text(data.replace("curl -k -s", "curl -s"))
