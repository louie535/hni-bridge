#!/bin/bash
set -euo pipefail
[[ $EUID == 0 ]] || exit 1
target=/etc/hni_gateway
[[ -f "$target/sender.py.pre-bridge" ]]
systemctl stop hni_meshtastic.service
systemctl disable --now hni_bridge.service || true
rm -f "$target/data/bridge_forward.enabled"
rm -f /etc/systemd/system/hni_bridge.service /etc/systemd/system/hni_meshtastic.service.d/bridge.conf
cp -p "$target/sender.py.pre-bridge" "$target/sender.py"
systemctl daemon-reload
systemctl start hni_meshtastic.service
echo "Original sender restored; histories retained."
