# HNI Bridge add-on for HNI Gateway v3
Direction: Meshtastic configured channel -> MeshCore configured channel, chat only.
Own Meshtastic node ID is always excluded, so all existing gateway alerts,
weather messages, startup messages and multipart continuations are excluded.
Known EAS names and common automation prefixes are also filtered. Other
third-party automated alerts with unknown identities/formats cannot be identified
with certainty. Direct messages and non-text packets are never forwarded.
Bridge does not use Pushover. Existing independent senders remain intact.

Installation (from the extracted folder, as your service account):
  sudo bash install.sh
This validates the v3 sender.py source and backs it up. It stops only the
Meshtastic sender briefly, adds a persistent radio listener and a local private
Unix socket for the existing Meshtastic sender, then restarts that sender.
MeshCore, weather and Pushover services are not restarted. Alert histories,
configuration and weather data are preserved. MeshCore transmissions share
the existing RF lock and 140-byte UTF-8 packet limit.

The service initially runs in preview mode. Send a normal channel chat message
from another Meshtastic node; the journal should contain a preview.
  sudo journalctl -u hni_bridge.service -f
Verify the HNI Meshtastic sender is still healthy:
  sudo systemctl status hni_bridge hni_meshtastic --no-pager
  sudo journalctl -u hni_meshtastic.service -n 30 --no-pager
To enable live forwarding:
  sudo touch /etc/hni_gateway/data/bridge_forward.enabled
To pause forwarding (does NOT stop the listener or alert sender):
  sudo rm -f /etc/hni_gateway/data/bridge_forward.enabled
Normal text and sender names may appear in the local journal.
Packet IDs are held in a persistent 24-hour dedup database when forwarding.
If a send fails or has uncertain acceptance, it is not automatically retried.
The chat queue is bounded; traffic may be dropped rather than blocking alerts.
Radio acceptance is not a delivery acknowledgement.

Rollback (from the extracted folder):
  sudo bash rollback.sh
This restores sender.py and resumes the original CLI-based gateway.
Keep the backup for verification; installer refuses to overwrite it.
Tests: PYTHONPATH=/etc/hni_gateway python3 test_offline.py
Offline tests do not exercise hardware or prove RF delivery.

## Prerequisites
Install and verify https://github.com/louie535/hni-gateway first. Use the same
service account and configured channel. Configure BLOCK_NAMES in the gateway
local configuration with the short and long names of both gateway radios.
Run installer/rollback with sudo; use sudo for enable flags if needed.
