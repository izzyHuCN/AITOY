"""Finite development usage caps. Reservations are not a provider invoice.

AITOY 云端 v2（2026-10-11）：在 v1（tts_chars / asr_ms）之上补齐 LLM（Type=openai，
本部署即 DeepSeek）与 Qwen3Flash ASR（dashscope）两条付费路径的计量。
新增 kind：llm_requests（次数）/ llm_chars（提示词字符数）/ qwen_asr_ms（音频毫秒）。
v1 的调用方式完全兼容（老参数、老 env 名不变），只是 caps 字典多了三个键。
"""
import os
import re
import sqlite3
import time
import threading
from contextlib import closing
from datetime import datetime, timedelta, timezone


class CostLimitError(RuntimeError):
    pass


class UsageLedger:
    def __init__(self, path, tts_chars=20000, asr_ms=3600000,
                 llm_requests=300, llm_chars=3000000, qwen_asr_ms=3600000):
        self.path = path
        self.caps = {
            'tts_chars': int(tts_chars),
            'asr_ms': int(asr_ms),
            'llm_requests': int(llm_requests),
            'llm_chars': int(llm_chars),
            'qwen_asr_ms': int(qwen_asr_ms),
        }

    def reserve(self, kind, amount, day=None):
        if amount <= 0:
            return
        cap = self.caps[kind]
        if cap <= 0:
            raise CostLimitError('invalid finite usage cap')
        day = day or datetime.now(timezone(timedelta(hours=8))).date().isoformat()
        try:
            os.makedirs(os.path.dirname(os.path.abspath(self.path)), exist_ok=True)
            with closing(sqlite3.connect(self.path, timeout=5)) as db, db:
                db.execute('CREATE TABLE IF NOT EXISTS usage (day TEXT, kind TEXT, reserved INTEGER NOT NULL, PRIMARY KEY(day,kind))')
                db.execute('BEGIN IMMEDIATE')
                row = db.execute('SELECT reserved FROM usage WHERE day=? AND kind=?', (day, kind)).fetchone()
                used = row[0] if row else 0
                if used + amount > cap:
                    raise CostLimitError(f'{kind} daily cap reached ({used}/{cap})')
                db.execute('INSERT INTO usage VALUES (?,?,?) ON CONFLICT(day,kind) DO UPDATE SET reserved=excluded.reserved', (day, kind, used + amount))
        except CostLimitError:
            raise
        except Exception as error:
            raise CostLimitError('usage ledger unavailable; paid request blocked') from error


class RedactedHeaders(dict):
    def __repr__(self):
        return repr({k: '[REDACTED]' if any(word in k.lower() for word in ('key', 'token', 'authorization')) else v for k, v in self.items()})
    __str__ = __repr__


_REDACT_PATTERNS = (
    (re.compile(r'sk-[A-Za-z0-9_\-]{6,}'), 'sk-***'),
    (re.compile(r'(?i)(api[_-]?key|access[_-]?token|authorization|appid|bearer)(["\']?\s*[:=]\s*["\']?)([A-Za-z0-9_\-\.]{6,})'), r'\1\2***'),
    (re.compile(r'\b[0-9a-fA-F]{32,}\b'), '***'),
)


def redact(value):
    """把日志/异常文本里的凭据打码（只改日志文本，不影响传给供应商的值）。"""
    text = str(value)
    for pattern, replacement in _REDACT_PATTERNS:
        text = pattern.sub(replacement, text)
    return text


_ledger = None
_lock = threading.Lock()
_blocked = {}


def ledger():
    global _ledger
    with _lock:
        if _ledger is None:
            _ledger = UsageLedger(
                os.environ.get('AITOY_COST_LEDGER', '/opt/xiaozhi-esp32-server/data/cost-usage.sqlite3'),
                os.environ.get('AITOY_TTS_DAILY_CHAR_CAP', '20000'),
                os.environ.get('AITOY_ASR_DAILY_MS_CAP', '3600000'),
                os.environ.get('AITOY_LLM_DAILY_REQUEST_CAP', '300'),
                os.environ.get('AITOY_LLM_DAILY_CHAR_CAP', '3000000'),
                os.environ.get('AITOY_QWEN_ASR_DAILY_MS_CAP', '3600000'),
            )
    return _ledger


def circuit_open(kind):
    with _lock:
        return time.monotonic() < _blocked.get(kind, 0)


def block_circuit(kind, seconds=60):
    with _lock:
        _blocked[kind] = max(_blocked.get(kind, 0), time.monotonic() + seconds)


async def close_client(conn, reason):
    ws = getattr(conn, 'websocket', None)
    if ws is not None:
        try:
            await ws.close(code=1013, reason=reason[:100])
        except Exception:
            pass
