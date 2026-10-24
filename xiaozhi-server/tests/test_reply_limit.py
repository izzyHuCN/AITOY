"""Offline checks for the shared per-reply TTS character budget."""
import importlib.util
from pathlib import Path
from queue import Queue
from types import SimpleNamespace
from concurrent.futures import ThreadPoolExecutor
import unittest

spec = importlib.util.spec_from_file_location(
    "aitoy_reply_limit", Path(__file__).parents[1] / "patches/aitoy_reply_limit.py"
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def message(sid, text, kind="TEXT"):
    return SimpleNamespace(sentence_id=sid, content_detail=text,
                           content_type=SimpleNamespace(value=kind))


class ReplyLimitTest(unittest.TestCase):
    def tts(self):
        saved = {}
        return SimpleNamespace(tts_text_queue=Queue(),
                               store_tts_text=lambda sid, text: saved.update({sid: text}),
                               saved=saved)

    def test_chunks_tools_and_next_reply(self):
        limit = module.REPLY_CHARACTER_LIMIT
        tts = self.tts()
        queue = module.install_reply_limit(tts, "first", new_reply=True)
        queue.put(message("first", "中" * (limit + 60)))
        # A tool continuation belongs to the same answer and cannot reset its budget.
        self.assertIs(module.install_reply_limit(tts, "first", False), queue)
        queue.put(message("first", "文" * 60))
        queue.put(message("first", "", "ACTION"))
        self.assertEqual(len(queue.spoken("first")), limit)
        self.assertTrue(queue.exhausted("first"))
        self.assertEqual(len(queue.get().content_detail), limit)
        self.assertEqual(queue.get().content_type.value, "ACTION")
        tts.store_tts_text("first", "untrimmed" * 200)
        self.assertEqual(len(tts.saved["first"]), limit)
        module.install_reply_limit(tts, "second", True)
        queue.put(message("second", "新" * (limit + 200)))
        self.assertEqual(len(queue.get().content_detail), limit)
        self.assertEqual(len(queue.spoken("second")), limit)

    def test_concurrent_producers_share_budget(self):
        limit = module.REPLY_CHARACTER_LIMIT
        tts = self.tts()
        queue = module.install_reply_limit(tts, "shared", new_reply=True)
        with ThreadPoolExecutor(max_workers=8) as pool:
            list(pool.map(lambda _: queue.put(message("shared", "字" * 90)), range(20)))
        count = 0
        while not queue.empty():
            count += len(queue.get_nowait().content_detail)
        self.assertEqual(count, limit)

    def test_cut_lands_on_sentence_boundary(self):
        limit = module.REPLY_CHARACTER_LIMIT
        tts = self.tts()
        queue = module.install_reply_limit(tts, "s", new_reply=True)
        queue.put(message("s", "起" * (limit - 30)))          # 全收，无截断
        queue.put(message("s", "好。" + "续" * 40))            # 空间仅 30 → 停在"好。"
        self.assertEqual(len(queue.get().content_detail), limit - 30)
        self.assertEqual(queue.get().content_detail, "好。")
        self.assertEqual(queue.spoken("s"), "起" * (limit - 30) + "好。")

    def test_tiny_tail_without_boundary_is_dropped(self):
        limit = module.REPLY_CHARACTER_LIMIT
        tts = self.tts()
        queue = module.install_reply_limit(tts, "t", new_reply=True)
        queue.put(message("t", "甲" * (limit - 3)))
        queue.put(message("t", "乙" * 30))                     # 空间仅 3 字且无句末 → 丢弃
        chunks = []
        while not queue.empty():
            chunks.append(queue.get_nowait().content_detail)
        self.assertEqual("".join(chunks), "甲" * (limit - 3))


if __name__ == "__main__":
    unittest.main()
