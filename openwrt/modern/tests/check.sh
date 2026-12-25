#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
for script in build.sh tests/*.sh; do bash -n "$script"; done
for script in runtime/*; do sh -n "$script"; done
bash tests/test-provision.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp -a ../package/linkmeter "$tmp/linkmeter"
python3 prepare-runtime.py "$tmp/linkmeter"
# Validate every staged Lua file with the same language version as the device.
if command -v luac5.1 >/dev/null; then
  find "$tmp/linkmeter/luasrc" -name '*.lua' -exec luac5.1 -p {} \;
else echo "Lua 5.1 compiler unavailable; skipped Lua syntax check"; fi
echo "Modern source checks passed"
