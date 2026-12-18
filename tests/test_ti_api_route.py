from pathlib import Path
import re
import unittest


CONFIG = Path(__file__).parents[1] / "nginx/conf.d/ti.hanasand.com.conf"


class ThreatIntelligenceRouteTest(unittest.TestCase):
    def test_ti_host_keeps_api_and_redirects_pages_to_hanasand(self):
        config = CONFIG.read_text()
        self.assertRegex(config, r"(?m)^\s*server_name ti\.hanasand\.com;")
        self.assertRegex(config, r"(?ms)location = /api\s*\{.*?proxy_pass http://127\.0\.0\.1:18080;")
        self.assertRegex(config, r"(?ms)location \^~ /api/\s*\{.*?proxy_pass http://127\.0\.0\.1:18080;")
        self.assertRegex(config, r"(?m)^\s*return 301 https://hanasand\.com\$request_uri;")
        self.assertIn("include snippets/proxy-headers.conf;", config)


if __name__ == "__main__":
    unittest.main()
