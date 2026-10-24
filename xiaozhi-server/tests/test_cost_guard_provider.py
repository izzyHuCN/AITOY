import asyncio
import importlib.util
from pathlib import Path
import sys
from types import ModuleType, SimpleNamespace
import unittest
from unittest.mock import AsyncMock, Mock, patch
from patches.aitoy_cost_guard import CostLimitError


class BaseTTS:
    async def send_text(self, speaker, text, session):
        self.sent.append(text)
        return 'sent'
    def to_tts(self, text):
        self.sent.append(text)
        return ['fixture']


class QuietLogger:
    def bind(self, **kw): return self
    def warning(self, *args, **kw): pass
    def info(self, *args, **kw): pass
    def debug(self, *args, **kw): pass


fake_tts = ModuleType('core.providers.tts.huoshan_double_stream')
fake_tts.TTSProvider = BaseTTS
fake_logger = ModuleType('config.logger')
fake_logger.setup_logging = QuietLogger
with patch.dict(sys.modules, {'core.providers.tts.huoshan_double_stream': fake_tts, 'config.logger': fake_logger}):
    spec = importlib.util.spec_from_file_location('cost_guard_tts_fixture', Path(__file__).parents[1] / 'patches/REDACTED.py')
    tts = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tts)


class ProviderGuardTests(unittest.IsolatedAsyncioTestCase):
    def provider(self):
        provider = tts.TTSProvider.__new__(tts.TTSProvider)
        provider.sent = []
        provider.conn = SimpleNamespace(websocket=SimpleNamespace(close=AsyncMock()))
        provider.close = AsyncMock()
        provider.ws_url = 'wss://fixture.invalid'
        return provider

    async def test_denied_stream_text_never_reaches_supplier(self):
        provider = self.provider()
        guard = SimpleNamespace(reserve=Mock(side_effect=CostLimitError('cap')))
        with patch.object(tts, 'ledger', return_value=guard):
            with self.assertRaises(CostLimitError):
                await provider.send_text('fixture', 'hello', 'session')
        self.assertEqual(provider.sent, [])
        provider.conn.websocket.close.assert_awaited_once()
        provider.close.assert_awaited_once()

    async def test_allowed_stream_reserves_actual_chunk_once(self):
        provider = self.provider()
        guard = SimpleNamespace(reserve=Mock())
        with patch.object(tts, 'ledger', return_value=guard):
            self.assertEqual(await provider.send_text('fixture', 'hello', 'session'), 'sent')
        guard.reserve.assert_called_once_with('tts_chars', 5)
        self.assertEqual(provider.sent, ['hello'])

    async def test_auth_denial_has_no_handshake_retry(self):
        provider = self.provider()
        error = RuntimeError('fixture refusal')
        error.response = SimpleNamespace(status_code=403)
        connect = AsyncMock(side_effect=error)
        with patch.object(tts, 'circuit_open', return_value=False), patch.object(tts, 'block_circuit') as block, patch.object(tts.websockets, 'connect', connect):
            with self.assertRaises(RuntimeError):
                await provider._aitoy_connect_with_retry({})
        connect.assert_awaited_once()
        block.assert_called_once_with('volc_tts')
        provider.conn.websocket.close.assert_awaited_once()

    async def test_nonstreaming_fallback_is_also_capped(self):
        provider = self.provider()
        guard = SimpleNamespace(reserve=Mock(side_effect=CostLimitError('cap')))
        with patch.object(tts, 'ledger', return_value=guard):
            with self.assertRaises(CostLimitError):
                provider.to_tts('hello')
        self.assertEqual(provider.sent, [])


if __name__ == '__main__':
    unittest.main()
