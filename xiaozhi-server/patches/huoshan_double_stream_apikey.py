"""豆包语音合成 2.0（双向流式）—— 火山引擎新版控制台的「单 Key」鉴权 + AITOY 同源后期。

本文件替换上游的 `REDACTED.py`，做两件事：

1) **鉴权头换成单 Key**（原因是上游只发旧版头 `X-Api-App-Key`+`X-Api-Access-Key`，
   而新版控制台签发的单 Key 授权挂在 Key 上，用旧头会 401 `load grant: requested grant not found`；
   换成 `X-Api-Key` 即 101 Switching Protocols，已实测）。

2) **同源后期处理**（AITOY 定制）：让"对话时的声音"与"娃娃本地语音包"一致。
   本地包由 `doll-voice\\make-pack-tts.ps1` 生成，滤镜链是
        fx（幽灵的 aecho） → rubberband 变调 → loudnorm −18
   这条腿的音频是**流式 PCM**（逐帧到达），为了不给首字延迟加缓冲：
        · 变调 → 火山**原生** `additions.post_process.pitch`（单位=**半音**，直接下发
          ai_agent.tts_pitch），数值由本地 rubberband 系数换算
          （`aitoy_tts_fx.factor_to_percent`，即 round(12*log2(系数))，服务端钳位 ±12）；
        · 回声 → `aitoy_tts_fx.EchoPCM` 在 PCM 上做**流式 FIR**，精确复刻 ffmpeg aecho 语义；
        · 响度 → 火山原生 `loudness_rate`（近似 −18 LUFS 的听感）。
   配方表仍是 `patches/voice_fx.json`，键 = (火山音色, 火山语速)。

⚠️ 已知残留差异（2026-09-26，需人耳复核）：火山的原生变调不做 formant 保持，
而本地的 rubberband 带 `formant=shifted`，同一系数下音色略有差别（怪物/幽灵这类
大幅变调最明显）。若听感不能接受，退路是给这条腿接 ffmpeg 整句过滤（代价：+0.5 s 首字延迟）。
"""

import asyncio
import json
import uuid
from pathlib import Path

import websockets
from patches.aitoy_cost_guard import ledger, circuit_open, block_circuit, close_client, CostLimitError

from config.logger import setup_logging
from core.providers.tts.huoshan_double_stream import (
    TTSProvider as _UpstreamProvider,
)

try:  # 同源后期（模块缺失不影响鉴权这条主逻辑）
    from core.providers.tts.aitoy_tts_fx import EchoPCM, make_echo_for_recipe, factor_to_percent
    _FX_OK = True
except Exception as _exc:  # pragma: no cover
    EchoPCM = None
    make_echo_for_recipe = None
    factor_to_percent = None
    _FX_OK = False
    _FX_IMPORT_ERROR = _exc

TAG = __name__
logger = setup_logging()

RECIPE_PATH = "/opt/xiaozhi-esp32-server/patches/voice_fx.json"

# 握手退避重试（2026-09-28）：现象是偶发
#   `建立连接失败: server rejected WebSocket connection: HTTP 403`
# → 这一段话没声音。同一时刻用同一把 Key / 同一 resource 直连（doll-voice\volc_tts.py）
# 却成功，DeepSeek 直连也 200，所以不是 Key 失效也不是欠费；是火山的
# `REDACTED` 资源在**并发/瞬时限流**下会拒新连接。上游在这里一次性放弃，
# 于是整句静音。这里按 0.6/1.5/3 s 退避重试（连首次共 4 次尝试）：
# 最坏等待 5.1 s，远小于 tts_timeout（本项目 15 s），不会把外层
# `future.result(timeout=tts_timeout)` 拖爆。
# 成功路径与上游**完全一致**：只把一次性的 connect 换成带重试的 connect。
AITOY_HANDSHAKE_RETRY_DELAYS = (0.6, 1.5, 3.0)


def _fmt_delay(value):
    """0.6 → '0.6'，3.0 → '3'（日志里不要出现 '3.0s' 这种别扭写法）。"""
    return "%g" % value


def _reject_reason(exc):
    """把握手异常压成一行短原因：403 / 401 / …（拿不到状态码就退回异常类名）。"""
    resp = getattr(exc, "response", None)
    code = getattr(resp, "status_code", None) or getattr(exc, "status_code", None)
    return str(code) if code else type(exc).__name__


def _load_recipes():
    """读配方表；读不到就退化成"不做任何后期"（不影响语音主流程）。"""
    try:
        data = json.loads(Path(RECIPE_PATH).read_text(encoding="utf-8"))
        return data.get("recipes", [])
    except Exception as exc:
        logger.bind(tag=TAG).warning(f"[aitoy] 读取 {RECIPE_PATH} 失败，跳过后期处理：{exc}")
        return []


class TTSProvider(_UpstreamProvider):
    """单 Key 鉴权 + 与本地语音包同源的后期处理。"""

    async def send_text(self, speaker, text, session_id):
        try:
            await asyncio.to_thread(ledger().reserve, 'tts_chars', len(text))
        except CostLimitError:
            await close_client(getattr(self, 'conn', None), 'TTS development usage cap')
            await self.close()
            raise
        return await super().send_text(speaker, text, session_id)

    def to_tts(self, text):
        # Legacy non-streaming generation bypasses send_text; it needs the same cap.
        ledger().reserve('tts_chars', len(text))
        if circuit_open('volc_tts'):
            raise CostLimitError('TTS retry circuit open')
        return super().to_tts(text)

    def __init__(self, config, delete_audio_file):
        super().__init__(config, delete_audio_file)
        self._aitoy_echo = None
        self._aitoy_pitch_pct = 0
        self._aitoy_recipe = None
        if not _FX_OK:
            logger.bind(tag=TAG).warning(
                f"[aitoy] 后期模块 import 失败，跳过同源后期：{_FX_IMPORT_ERROR}"
            )
            return
        recipes = _load_recipes()
        # ⚠️ 语速标度：上游把智控台的 tts_rate 当 **edge 百分比**做非对称换算
        # （负数乘 0.5、正数乘 1.0，见 core/utils/tts.convert_percentage_to_range），
        # 而火山腿需要的是**它自己的原生 speech_rate**（我们的 voices.json 里就是这个值，
        # 本地合成腿也是直接用的它）。这里用原始的 ttsRate 覆盖掉那次换算，
        # 否则云端语速与本地包不一致、而且配方键（voice, rate）会匹配不上。
        raw_rate = config.get("ttsRate")
        if raw_rate is not None and str(raw_rate).strip() != "":
            try:
                self.audio_params["speech_rate"] = int(float(raw_rate))
                logger.bind(tag=TAG).info(f"[aitoy] 语速用火山原生标度：speech_rate={self.audio_params['speech_rate']}（覆盖上游换算值）")
            except (TypeError, ValueError):
                pass
        voice = self.voice
        rate = int(self.audio_params.get("speech_rate", 0))
        for r in recipes:
            if r.get("voice") == voice and int(r.get("rate", 0)) == rate:
                self._aitoy_recipe = r
                break
        if self._aitoy_recipe is None:
            logger.bind(tag=TAG).info(
                f"[aitoy] 无配方 voice={voice} rate={rate}（只做原生响度对齐）"
            )
            return
        pitch_factor = float(self._aitoy_recipe.get("pitch", 1.0) or 1.0)
        if abs(pitch_factor - 1.0) > 1e-9:
            self._aitoy_pitch_pct = factor_to_percent(pitch_factor)
            self.additions.setdefault("post_process", {})
            self.additions["post_process"]["pitch"] = self._aitoy_pitch_pct
        fx = self._aitoy_recipe.get("fx") or ""
        # 采样率要等 open_audio_channels 拿到 conn.sample_rate 之后才能定，这里先记下 fx
        self._aitoy_fx_spec = fx
        self._aitoy_echo_ready = False
        logger.bind(tag=TAG).info(
            "[aitoy] 同源后期已装配 voice=%s rate=%s pitch_factor=%s (原生 pitch=%s 半音) fx=%s"
            % (voice, rate, pitch_factor, self._aitoy_pitch_pct, fx or "(无)")
        )

    def _ensure_echo(self):
        if getattr(self, "_aitoy_echo_ready", False):
            return self._aitoy_echo
        self._aitoy_echo_ready = True
        try:
            rate_hz = int(self.audio_params.get("sample_rate") or 16000)
            self._aitoy_echo = make_echo_for_recipe(getattr(self, "_aitoy_fx_spec", ""), rate_hz)
            if self._aitoy_echo is not None:
                logger.bind(tag=TAG).info(f"[aitoy] 流式回声已启用（{rate_hz} Hz，复刻 ffmpeg aecho）")
        except Exception as exc:
            logger.bind(tag=TAG).warning(f"[aitoy] 回声初始化失败（保留原声）：{exc}")
            self._aitoy_echo = None
        return self._aitoy_echo

    def wav_to_opus_data_audio_raw_stream(self, raw_data_var, is_end=False, callback=None):
        """PCM 逐帧到达：先过流式回声，再交给上游的编码器。"""
        echo = self._ensure_echo()
        if echo is not None and raw_data_var:
            try:
                raw_data_var = echo.process(raw_data_var)
            except Exception as exc:
                logger.bind(tag=TAG).warning(f"[aitoy] 回声处理失败（保留原声）：{exc}")
                self._aitoy_echo = None
                self._aitoy_echo_ready = True
        return super().wav_to_opus_data_audio_raw_stream(raw_data_var, is_end, callback=callback)

    async def _aitoy_connect_with_retry(self, ws_header):
        """带退避重试的握手（唯一与上游不同的行为：失败时重试，而不是立刻放弃）。

        403（并发/瞬时限流）通常是**秒级**的，退避一两次就能接上；
        全部尝试都失败才把最后一个异常抛出去，走原来那条 ERROR 路径。
        """
        if circuit_open('volc_tts'):
            await close_client(getattr(self, 'conn', None), 'TTS unavailable; retries paused')
            raise CostLimitError('TTS retry circuit open')
        delays = tuple(AITOY_HANDSHAKE_RETRY_DELAYS or ())
        total = len(delays) + 1  # 首次 + len(delays) 次重试
        last_exc = None
        last_reason = "未知"
        for attempt in range(1, total + 1):
            if attempt > 1:
                delay = delays[attempt - 2]
                logger.bind(tag=TAG).warning(
                    f"[aitoy] 火山 TTS 握手被拒（{last_reason}），"
                    f"{_fmt_delay(delay)}s 后重试（第 {attempt}/{total} 次）"
                )
                await asyncio.sleep(delay)
            try:
                ws = await websockets.connect(
                    self.ws_url, additional_headers=ws_header, max_size=1000000000
                )
            except Exception as exc:  # 含 403 与其它握手/网络失败
                response = getattr(exc, 'response', None)
                status = getattr(response, 'status_code', None) or getattr(exc, 'status_code', None)
                if status in (401, 403):
                    block_circuit('volc_tts')
                    await close_client(getattr(self, 'conn', None), 'TTS authorization unavailable')
                    raise
                last_exc = exc
                last_reason = _reject_reason(exc)
                logger.bind(tag=TAG).warning(
                    f"[aitoy] 火山 TTS 握手失败（{last_reason}：{exc}）"
                    f"——第 {attempt}/{total} 次尝试"
                )
                continue
            if attempt > 1:
                waited = sum(delays[: attempt - 1])
                logger.bind(tag=TAG).info(
                    f"[aitoy] 火山 TTS 握手重试成功（第 {attempt}/{total} 次尝试，"
                    f"退避共 {_fmt_delay(waited)}s）—— 云端拒连已吞掉，本句不会静音"
                )
            return ws
        raise last_exc

    async def _ensure_connection(self):
        """建立新的 WebSocket 连接并启动监听任务（仅第一次）。"""
        try:
            if self.ws:
                if self.enable_ws_reuse:
                    logger.bind(tag=TAG).debug("使用已有链接...")
                    return self.ws
                else:
                    try:
                        await self.finish_connection()
                    except Exception:
                        pass
            logger.bind(tag=TAG).debug("开始建立新连接...")

            await self._cancel_monitor_task()

            # 与上游唯一的区别：新版控制台的单 Key 鉴权头
            ws_header = {
                "X-Api-Key": self.access_token,
                "X-Api-Resource-Id": self.resource_id,
                "X-Api-Connect-Id": str(uuid.uuid4()),
            }
            # AITOY：握手套退避重试（上游此处一次性放弃 → 403 会让那一句静音）
            self.ws = await self._aitoy_connect_with_retry(ws_header)
            logger.bind(tag=TAG).debug("WebSocket连接建立成功")

            if self._monitor_task is None or self._monitor_task.done():
                logger.bind(tag=TAG).debug("启动监听任务...")
                self._monitor_task = asyncio.create_task(self._start_monitor_tts_response())

            return self.ws
        except Exception as e:
            logger.bind(tag=TAG).error(f"建立连接失败: {str(e)}")
            self.ws = None
            raise
