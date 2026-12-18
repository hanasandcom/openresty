from pathlib import Path
import re
import unittest


CONFIG = Path(__file__).parents[1] / "nginx/conf.d/ti.hanasand.com.conf"


class ThreatIntelligenceRouteTest(unittest.TestCase):
    def test_ti_host_keeps_api_and_drops_non_api_requests(self):
        config = CONFIG.read_text()
        self.assertRegex(config, r"(?m)^\s*server_name ti\.hanasand\.com;")
        self.assertRegex(config, r"(?ms)location = /api\s*\{.*?proxy_pass http://127\.0\.0\.1:18080;")
        self.assertRegex(config, r"(?ms)location \^~ /api/\s*\{.*?proxy_pass http://127\.0\.0\.1:18080;")
        self.assertRegex(config, r"(?ms)location /\s*\{.*?return 444;")
        self.assertIn("include snippets/proxy-headers.conf;", config)


if __name__ == "__main__":
    unittest.main()
