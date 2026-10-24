import concurrent.futures
import tempfile
from pathlib import Path
import unittest
from patches.aitoy_cost_guard import UsageLedger, CostLimitError, RedactedHeaders


class CostGuardTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.path = str(Path(self.directory.name) / 'usage.sqlite3')

    def test_restart_does_not_reset_cap_and_denied_reservation_does_not_spend(self):
        first = UsageLedger(self.path, tts_chars=10)
        first.reserve('tts_chars', 6, '2026-10-10')
        second = UsageLedger(self.path, tts_chars=10)
        with self.assertRaises(CostLimitError):
            second.reserve('tts_chars', 5, '2026-10-10')
        second.reserve('tts_chars', 4, '2026-10-10')
        with self.assertRaises(CostLimitError):
            first.reserve('tts_chars', 1, '2026-10-10')

    def test_concurrent_clients_cannot_overrun_cap(self):
        def reserve(_):
            try:
                UsageLedger(self.path, tts_chars=20).reserve('tts_chars', 2, '2026-10-10')
                return True
            except CostLimitError:
                return False
        UsageLedger(self.path, tts_chars=20).reserve('tts_chars', 0)
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            results = list(pool.map(reserve, range(30)))
        self.assertEqual(sum(results), 10)

    def test_new_day_and_separate_meter(self):
        ledger = UsageLedger(self.path, tts_chars=2, asr_ms=5)
        ledger.reserve('tts_chars', 2, '2026-10-10')
        ledger.reserve('asr_ms', 5, '2026-10-10')
        ledger.reserve('tts_chars', 2, '2026-10-11')
        with self.assertRaises(CostLimitError):
            ledger.reserve('asr_ms', 1, '2026-10-10')

    def test_storage_failure_blocks_paid_request(self):
        ledger = UsageLedger(self.directory.name, tts_chars=10)
        with self.assertRaises(CostLimitError):
            ledger.reserve('tts_chars', 1)

    def test_logging_redacts_credentials_but_transport_keeps_them(self):
        headers = RedactedHeaders({'X-Api-Key': 'REDACTED', 'X-Api-Resource-Id': 'test-resource'})
        self.assertNotIn('fixture-secret', str(headers))
        self.assertNotIn('fixture-secret', repr(headers))
        self.assertEqual(headers['X-Api-Key'], 'fixture-secret')
        self.assertEqual(dict(headers)['X-Api-Key'], 'fixture-secret')


if __name__ == '__main__':
    unittest.main()
