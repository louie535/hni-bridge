import sys
import types
import unittest
from pathlib import Path
# Run next to hni_bridge.py with the existing v3 shared_utils.py available.
cfg = types.ModuleType("config")
cfg.CHANNEL = 1
cfg.CHANNEL_NAME = "ExampleChannel"
cfg.BLOCK_NAMES = ("TEST1", "TEST-GATEWAY")
cfg.DATA = Path("/tmp")
sys.modules["config"] = cfg
import hni_bridge as bridge

def packet(text="Hello", sender=22, channel=1, dest=0xffffffff, ident=123, port="TEXT_MESSAGE_APP"):
    return {"from":sender,"to":dest,"channel":channel,"id":ident,
            "decoded":{"portnum":port,"text":text}}
class Tests(unittest.TestCase):
    def test_chat(self):
        self.assertEqual(bridge.eligible_chat(packet(),11,{22:{"user":{"shortName":"TEST"}}}),
                         (22,123,"[MT:TEST] Hello"))
    def test_own_id_any_content(self):
        for text in ("Hello","[2/2] 50 mph expected.","HNI WX Example City","NWS Wind Advisory"):
            self.assertIsNone(bridge.eligible_chat(packet(text,sender=11),11,{}))
    def test_gateway_names(self):
        for name in ("TEST1","TEST-GATEWAY"):
            self.assertIsNone(bridge.eligible_chat(packet(),11,{22:{"user":{"longName":name}}}))
    def test_alert_signatures(self):
        for text in ("[1/2] NWS Wind Advisory","[1/1] NWS Test","HNI WX Example City",
                     "HNI meshtastic gateway activated","HNI EAS Gateway: MONTHLY GATEWAY TEST ONLY",
                     "🔴 EAS Alert:", "🌤️ Weather Conditions:", "[MT:ABC] Hi"):
            self.assertIsNone(bridge.eligible_chat(packet(text),11,{}),text)
    def test_scope(self):
        for p in (packet(channel=0),packet(dest=11),packet(port="POSITION_APP"),packet(ident=0)):
            self.assertIsNone(bridge.eligible_chat(p,11,{}))
    def test_utf8(self):
        item = bridge.eligible_chat(packet("🌧️"*80),11,{})
        self.assertTrue(all(len(p.encode())<=bridge.MAX_BYTES for p in bridge.packets(item[2])))
    def test_ordinary_weather_chat_allowed(self):
        self.assertIsNotNone(bridge.eligible_chat(packet("Is it raining at your house?"),11,{}))
if __name__=="__main__":
    unittest.main()
