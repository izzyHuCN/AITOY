"""Verify per-connection vocabulary hints without contacting ASR or a board."""
import asyncio
import importlib.util
import json
from pathlib import Path
import sys
from types import ModuleType, SimpleNamespace
from unittest import IsolatedAsyncioTestCase, main


class Upstream:
    enable_multilingual = False
    def construct_request(self, reqid):
        return {"app": {"token": "fixture"}, "request": {"reqid": reqid, "corpus": {"correct_table_name": "keep-me"}}}
    async def receive_audio(self, conn, frame, have_voice):
        await asyncio.sleep(0)
        return self.construct_request("fixture")


fake = ModuleType("core.providers.asr.doubao_stream")
fake.ASRProvider = Upstream
sys.modules[fake.__name__] = fake
spec = importlib.util.spec_from_file_location("asr_patch", Path(__file__).parents[1] / "patches/REDACTED.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ContextTests(IsolatedAsyncioTestCase):
    async def test_only_capable_device_gets_hints_and_tasks_do_not_cross(self):
        provider = module.ASRProvider()
        ring = SimpleNamespace(mcp_client=SimpleNamespace(name_mapping={"ring": "self.light_ring.set"}))
        normal = SimpleNamespace(mcp_client=SimpleNamespace(name_mapping={}))
        first, second = await asyncio.gather(provider.receive_audio(ring, b"", True), provider.receive_audio(normal, b"", True))
        words = json.loads(first['request']['corpus']['context'])['hotwords']
        self.assertIn({"word": "blue light"}, words)
        self.assertNotIn('context', second['request']['corpus'])
        self.assertNotIn('context', provider.construct_request('outside')['request']['corpus'])
        self.assertEqual(first['request']['corpus']['correct_table_name'], 'keep-me')
        self.assertNotIn('app', first)

    async def test_existing_multilingual_request_is_not_changed(self):
        provider = module.ASRProvider()
        provider.enable_multilingual = True
        ring = SimpleNamespace(mcp_client=SimpleNamespace(name_mapping={"ring": "self.light_ring.set"}))
        request = await provider.receive_audio(ring, b"", True)
        self.assertNotIn('context', request['request']['corpus'])


if __name__ == '__main__':
    main()
