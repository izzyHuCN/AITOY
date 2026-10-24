"""Limit spoken/displayed assistant output per reply, never per day."""
from collections import OrderedDict
from copy import copy
from threading import Lock

# 2026-10-12 用户拍板：单次回复 500 → 150 字（降 TTS 成本约 60-70%；儿童展位口语 150 字已够）。
REPLY_CHARACTER_LIMIT = 150


class ReplyLimitedQueue:
    def __init__(self, queue, limit=REPLY_CHARACTER_LIMIT):
        self._queue = queue
        self.limit = limit
        self._spoken = OrderedDict()
        self._lock = Lock()

    def start_reply(self, sentence_id):
        with self._lock:
            self._spoken[sentence_id] = ""
            self._spoken.move_to_end(sentence_id)
            while len(self._spoken) > 64:
                self._spoken.popitem(last=False)

    def spoken(self, sentence_id):
        with self._lock:
            return self._spoken.get(sentence_id)

    def exhausted(self, sentence_id):
        text = self.spoken(sentence_id)
        return text is not None and len(text) >= self.limit

    def put(self, item, block=True, timeout=None):
        kind = getattr(getattr(item, "content_type", None), "value", None)
        if kind != "TEXT":
            self._queue.put(item, block=block, timeout=timeout)
            return None
        text = getattr(item, "content_detail", None) or ""
        sentence_id = getattr(item, "sentence_id", None)
        if not sentence_id:
            raise ValueError("Reply text must have a sentence_id")
        with self._lock:
            spoken = self._spoken.setdefault(sentence_id, "")
            accepted = text[:max(0, self.limit - len(spoken))]
            if len(accepted) < len(text):
                # 2026-10-12 按句对齐：发生截断时尽量停在句末（不把话切在半句），
                # 残余不足 10 字直接丢弃（避免"就播一个残字"的突兀感）。
                cut = max(accepted.rfind(ch) for ch in "。！？!?.")
                if cut >= 0:
                    accepted = accepted[:cut + 1]
                elif len(accepted) < 10:
                    accepted = ""
            if not accepted:
                return ""
            outgoing = copy(item)
            outgoing.content_detail = accepted
            self._queue.put(outgoing, block=block, timeout=timeout)
            self._spoken[sentence_id] = spoken + accepted
            return accepted

    def put_nowait(self, item):
        return self.put(item, block=False)

    def __getattr__(self, name):
        return getattr(self._queue, name)


def install_reply_limit(tts, sentence_id, new_reply):
    if not isinstance(tts.tts_text_queue, ReplyLimitedQueue):
        queue = ReplyLimitedQueue(tts.tts_text_queue)
        tts.tts_text_queue = queue
        original_store = tts.store_tts_text

        def store_spoken_text(sid, text):
            spoken = queue.spoken(sid)
            return original_store(sid, spoken if spoken is not None else text[:queue.limit])

        tts.store_tts_text = store_spoken_text
    if new_reply:
        tts.tts_text_queue.start_reply(sentence_id)
    return tts.tts_text_queue
