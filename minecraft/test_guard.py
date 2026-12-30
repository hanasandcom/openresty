import unittest
from setup_dns import repair_missing


class RepairTest(unittest.TestCase):
    def test_missing_only(self):
        address = dict(host='np', type='A', data='128.39.142.218', ttl=300)
        srv = dict(host='_minecraft._tcp.np', type='SRV', data='np.hanasand.com.', port=443)
        records = [srv]
        repair_missing(records, [address, srv], records.append)
        repair_missing(records, [address, srv], records.append)
        self.assertEqual(records, [srv, address])

    def test_conflicts(self):
        address = dict(host='67', type='A', data='128.39.142.218')
        for kind in ('CNAME', 'A', 'AAAA'):
            with self.assertRaises(RuntimeError):
                repair_missing([dict(host='67', type=kind, data='other')], [address], self.fail)
