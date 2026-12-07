#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ $EUID == 0 ]] || { echo "Run with sudo"; exit 1; }
target=/etc/hni_gateway
user=$(cat "$target/service-user")
group=$(id -gn "$user")
home=$(getent passwd "$user" | cut -d: -f6)
backup="$target/sender.py.pre-bridge"
unit=/etc/systemd/system/hni_bridge.service
dropin=/etc/systemd/system/hni_meshtastic.service.d/bridge.conf
[[ -f "$target/sender.py" && -d "$target/data" ]]
[[ ! -e "$backup" && ! -e "$unit" && ! -e "$dropin" ]] || { echo "Existing bridge or backup found; refusing to overwrite"; exit 1; }
python="$(dirname "$(readlink -f $home/.local/bin/meshtastic)")/python"
sudo -u "$user" "$python" -c 'from meshtastic.serial_interface import SerialInterface; from pubsub import pub'
# Stage a precisely scoped patch and refuse if the installed sender differs.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
/usr/bin/python3 - "$target/sender.py" "$tmp" <<'PY'
from pathlib import Path
import sys
src = Path(sys.argv[1]).read_text()
old = '''cmd = [str(config.MESHTASTIC_CLI), "--port", config.MESHTASTIC_PORT,
                       "--sendtext", part, "--ch-index", str(channel)]'''
new = '''cmd = [sys.executable, str(config.BASE / "hni_bridge.py"), "--send", str(channel), part]'''
if src.count(old) != 1:
    raise SystemExit("Installed sender.py does not match HNI v3; no changes made")
patched = src.replace(old, new)
compile(patched, "sender.py", "exec")
Path(sys.argv[2]).write_text(patched)
PY
cp -p "$target/sender.py" "$backup"
recover() {
  echo "Installation failed; restoring original Meshtastic sender"
  systemctl stop hni_bridge.service 2>/dev/null || true
  systemctl disable hni_bridge.service 2>/dev/null || true
  cp -p "$backup" "$target/sender.py"
  rm -f "$unit" "$dropin" "$target/hni_bridge.py"
  systemctl daemon-reload
  systemctl start hni_meshtastic.service || true
}
trap 'recover; rm -f "$tmp"' ERR
systemctl stop hni_meshtastic.service
install -o root -g "$group" -m 640 hni_bridge.py "$target/hni_bridge.py"
install -o root -g "$group" -m 640 "$tmp" "$target/sender.py"
cat > "$unit" <<EOF
[Unit]
Description=HNI Meshtastic to MeshCore Bridge
After=network.target

[Service]
Type=simple
User=$user
Group=$group
WorkingDirectory=$target
ExecStart=$python -u $target/hni_bridge.py --serve
Restart=always
RestartSec=10
UMask=0077
Environment=PYTHONDONTWRITEBYTECODE=1

[Install]
WantedBy=multi-user.target
EOF
mkdir -p "$(dirname "$dropin")"
cat > "$dropin" <<'EOF'
[Unit]
Wants=hni_bridge.service
After=hni_bridge.service
EOF
# Preview by default. Existing EAS/weather TX works over the local socket.
rm -f "$target/data/bridge_forward.enabled"
systemctl daemon-reload
systemctl enable --now hni_bridge.service
ready=false
for i in $(seq 1 30); do
    if sudo -u "$user" /usr/bin/python3 "$target/hni_bridge.py" --ping 2>/dev/null; then ready=true; break; fi
    sleep 2
done
[[ $ready == true ]]
systemctl start hni_meshtastic.service
systemctl is-active --quiet hni_meshtastic.service
trap - ERR
echo "Bridge installed in preview mode. Enable forwarding after checking the journal."
