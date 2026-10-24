"""
豆包流式语音识别 —— 火山引擎新版控制台的「单 Key」鉴权。

为什么需要这个文件：
上游（xinnan-tech/xiaozhi-esp32-server 0.9.6）只发送旧版鉴权头
`X-Api-App-Key` + `X-Api-Access-Key`。而火山引擎新版控制台签发的是一把
**单 Key**（形如 uuid），并且这把 Key 只对已授权的资源 ID 生效：
  - 用旧版头 + 新版资源 ID → 服务器返回
    `{"error":"resourceId volc.seedasr.sauc.duration is not allowed"}`
  - 用单 Key 头 → 握手 101 Switching Protocols 成功

本文件只替换鉴权头与请求体里的旧版 app 块，其余流程（连接、二进制帧、
结果解析）完全沿用上游实现，因此升级上游时只需确认基类仍是 ASRProvider。

启用方式（data/.config.yaml）：
    selected_module:
      ASR: DoubaoStreamASRApiKey
    ASR:
      DoubaoStreamASRApiKey:
        type: REDACTED
        appid: ""                       # 单 Key 鉴权不需要 appid
        access_token: "REDACTED"
        resource_id: volc.seedasr.sauc.duration
"""

import uuid
import asyncio
import json
import time
from contextvars import ContextVar
from patches.aitoy_cost_guard import ledger, circuit_open, block_circuit, close_client, CostLimitError, RedactedHeaders
from patches.aitoy_lighting import session_hotwords

from core.providers.asr.doubao_stream import ASRProvider as _UpstreamProvider

# 存"本次会话该下的热词元组"（按语言取，单一真源 aitoy_lighting.hotwords_for）；
# 无灯圈设备（或语言取不到）时存 None —— 不发任何 corpus 上下文。
_lighting_context = ContextVar("aitoy_asr_lighting", default=None)


class ASRProvider(_UpstreamProvider):
    """把鉴权头换成火山新版的单 Key 形式。"""

    async def _send_stop_request(self):
        # 2026-10-13（万圣抽查定位的「口令回合无识别文本」根因）：
        # 上游 core/handle/textHandler/listenMessageHandler.py:154 对本 provider（STREAM）用
        # `asyncio.create_task(conn.asr._send_stop_request())` 派发本方法；而
        # core/providers/asr/doubao_stream.py:267-269 的 `_send_stop_request` **第一句**就是
        # `self._is_stopping = True`。当本回合会话早已结束（handle_voice_stop →
        # base.py:164 stop_ws_connection() 先把 asr_ws 置 None 并复位旗标），这个迟到任务仍会把
        # 旗标重新立起来，而唯一会清它的两处（doubao_stream.py:256 转发循环 finally、
        # 265 stop_ws_connection）都不会再执行 ⇒ **下一回合**新建会话后，
        # doubao_stream.py:149 的门 `if self.asr_ws and self.is_processing and not self._is_stopping:`
        # 恒为假，整回合音频被静默丢弃（实测该回合只有 9.3 KB 上行，正常回合 160 KB；
        # 用户只听到沉默，日志无任何报错）。
        # 修法：会话已不存在时，停止请求没有发送对象，直接保持旗标为「未停止」。
        if self.asr_ws is None:
            self._is_stopping = False
            return
        await super()._send_stop_request()

    def token_auth(self):
        # 新版控制台：单 Key + 资源 ID（连接追踪用随机 UUID）
        return RedactedHeaders({
            "X-Api-Key": self.access_token,
            "X-Api-Resource-Id": self.resource_id,
            "X-Api-Connect-Id": str(uuid.uuid4()),
        })

    async def receive_audio(self, conn, pcm_frame, audio_have_voice):
        opened = getattr(self, 'asr_ws', None) is not None
        if pcm_frame and (audio_have_voice or opened):
            if circuit_open('volc_asr'):
                await close_client(conn, 'ASR unavailable; retries paused')
                return
            started = getattr(self, '_cost_stream_started', None)
            if opened and started is not None and time.monotonic() - started >= 30:
                await close_client(conn, 'ASR utterance time cap')
                return
            needed = len(pcm_frame) * 1000 / 32000
            if not opened:
                cached = getattr(conn, 'asr_audio', [])[-10:]
                needed += (sum(len(frame) for frame in cached) + len(pcm_frame)) * 1000 / 32000
            credit = getattr(self, '_cost_audio_credit_ms', 0) if opened else 0
            try:
                if credit < needed:
                    await asyncio.to_thread(ledger().reserve, 'asr_ms', max(5000, int(needed + 1)))
                    credit += max(5000, int(needed + 1))
                self._cost_audio_credit_ms = credit - needed
            except CostLimitError:
                await close_client(conn, 'ASR development usage cap')
                return
        # 2026-10-13（验收轮 1b 丢音定位）：热词/能力判定从「逐帧」改为「每次会话开头算一次」。
        # receive_audio 每个音频帧都会被调用（10 路规模下每秒数百次），而热词只在本次会话
        # 的 construct_request（首个有声帧触发）里用一次；原实现每帧都扫
        # mcp_client.name_mapping 并重建热词元组。改为：缓存命中则沿用，仅在
        # ① 首次调用 ② 换了连接对象 ③ 新会话的首个有声帧（not opened and audio_have_voice）
        # 时重算 —— 与原来在 construct_request 之前一刻重算的语义一致。
        cache = getattr(self, "_aitoy_lighting_cache", None)
        if cache is None or cache[0] is not conn or (audio_have_voice and not opened):
            client = getattr(conn, "mcp_client", None)
            capable = client is not None and "self.light_ring.set" in client.name_mapping.values()
            cache = (conn, session_hotwords(conn) if capable else None)
            self._aitoy_lighting_cache = cache
        token = _lighting_context.set(cache[1])
        try:
            # 兜底（同上）：新会话即将建立时，清掉上一回合可能遗留的停止旗标。
            # 此处 asr_ws 为 None 且 is_processing 为假，正是上游连接分支（doubao_stream.py:74）
            # 的触发条件；此时任何 _is_stopping=True 都只可能是迟到任务留下的陈旧值。
            if audio_have_voice and not opened and not self.is_processing:
                self._is_stopping = False
            result = await super().receive_audio(conn, pcm_frame, audio_have_voice)
            if pcm_frame and audio_have_voice and not opened:
                if getattr(self, 'asr_ws', None) is None:
                    block_circuit('volc_asr')
                    await close_client(conn, 'ASR connection failed; retries paused')
                else:
                    self._cost_stream_started = time.monotonic()
            return result
        finally:
            _lighting_context.reset(token)

    def construct_request(self, reqid):
        # 上游请求体里的 app 块是给旧版鉴权用的，单 Key 模式下不需要
        # （官方示例的请求体只有 user / audio / request 三层）。
        req = super().construct_request(reqid)
        req.pop("app", None)
        # Per-connection vocabulary hints, using the provider's documented corpus
        # context JSON string. Ordinary devices retain the original request.
        hotwords = _lighting_context.get()
        if hotwords and not self.enable_multilingual:
            corpus = req.setdefault("request", {}).setdefault("corpus", {})
            corpus["context"] = json.dumps({"hotwords": [{"word": word} for word in hotwords]}, ensure_ascii=False)
        return req
