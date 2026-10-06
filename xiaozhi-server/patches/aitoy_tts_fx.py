"""AITOY 云端 TTS 后期处理 —— 让"对话的声音"与"娃娃本地语音包"同源。

两种腿，两种做法：
  1) **EdgeTTS 腿**（回滚用）：`edge_tts_postprocess.py` 在生成 mp3 后跑 ffmpeg 滤镜链。
  2) **火山（豆包）腿**（现役）：音频是**流式 PCM**，逐帧到达。为了不给首字延迟加缓冲，
     这里不用 ffmpeg，而是：
       - 变调 → 用火山**原生** `additions.post_process.pitch`（单位=**半音**，直接取
         ai_agent.tts_pitch，由本地 rubberband 系数按 12*log2 换算，服务端钳位 ±12）；
       - 回声（幽灵）→ 用下面的 `EchoPCM` 在 PCM 上做**流式 FIR**，精确复刻 ffmpeg 的 aecho 语义；
       - 响度 → 火山原生 `loudness_rate`（近似 −18 LUFS 的听感对齐）。
    本模块只做 PCM 数学，不碰网络与文件，便于单测。

ffmpeg aecho 语义（本模块按它复刻）：
    aecho=in_gain:out_gain:delays:decays
    out[n] = in_gain * x[n] + out_gain * Σ decay_i * x[n - delay_i]
本地包用的是 aecho=0.8:0.9:200|400|650:0.5|0.35|0.2（幽灵三语）。
"""

from __future__ import annotations

import array
import math

# 本地 rubberband 系数 → 半音（= 12*log2(factor)）。火山原生 pitch 用的就是这个单位。
def factor_to_semitones(factor: float) -> float:
    if factor <= 0:
        return 0.0
    return 12.0 * math.log2(factor)


# 火山原生 pitch 的**单位就是半音**（2026-09-27 实测确认：合成系数 = 2^(pitch/12)，
# 服务端钳位 ±12 半音；pitch=±12 之后不再变化。旧的"百分比"标度是错的，差 8.33 倍）。
def semitones_to_percent(semitones: float) -> int:
    return int(round(semitones))


def factor_to_percent(factor: float) -> int:
    return semitones_to_percent(factor_to_semitones(factor))


def parse_aecho(spec: str):
    """把 'aecho=0.8:0.9:200|400|650:0.5|0.35|0.2' 解析成 (in_gain, out_gain, [延迟ms], [衰减])。"""
    if not spec:
        return None
    if not spec.startswith("aecho="):
        return None
    body = spec[len("aecho="):]
    parts = body.split(":")
    if len(parts) < 4:
        return None
    try:
        in_gain = float(parts[0])
        out_gain = float(parts[1])
        delays = [float(d) for d in parts[2].split("|")]
        decays = [float(d) for d in parts[3].split("|")]
    except ValueError:
        return None
    if len(delays) != len(decays):
        return None
    return in_gain, out_gain, delays, decays


class EchoPCM:
    """流式 aecho：逐块处理 16-bit 单声道 PCM，块边界不会切断回声。

    尾巴说明：最后一块的余响要靠后续数据"顶出来"。云端对话是连续的，
    下一句会自然带走上一句的尾巴；整段回复的最后一句会损失 <0.7 s 的余响，听不出来。
    """

    def __init__(self, in_gain: float, out_gain: float, delays_ms, decays, sample_rate: int):
        self.in_gain = in_gain
        self.out_gain = out_gain
        self.sample_rate = sample_rate
        self.delays = [int(round(d * sample_rate / 1000.0)) for d in delays_ms]
        self.decays = list(decays)
        self.history_len = max(self.delays) + 1
        self._hist = array.array("h", [0] * self.history_len)  # 环形历史缓冲
        self._pos = 0
        self._n = self.history_len

    @classmethod
    def from_spec(cls, spec: str, sample_rate: int):
        parsed = parse_aecho(spec)
        if parsed is None:
            return None
        in_gain, out_gain, delays, decays = parsed
        return cls(in_gain, out_gain, delays, decays, sample_rate)

    def process(self, pcm_bytes: bytes) -> bytes:
        if not pcm_bytes:
            return pcm_bytes
        samples = array.array("h")
        samples.frombytes(pcm_bytes[: len(pcm_bytes) - (len(pcm_bytes) % 2)])
        out = array.array("h", [0] * len(samples))
        n = self._n
        hist = self._hist
        pos = self._pos
        for i, x in enumerate(samples):
            acc = 0.0
            for d, decay in zip(self.delays, self.decays):
                idx = pos - d
                if idx < 0:
                    idx += n
                acc += decay * hist[idx]
            y = self.in_gain * x + self.out_gain * acc
            if y > 32767.0:
                y = 32767.0
            elif y < -32768.0:
                y = -32768.0
            out[i] = int(y)
            hist[pos] = x
            pos += 1
            if pos >= n:
                pos = 0
        self._pos = pos
        return out.tobytes()


def make_echo_for_recipe(fx_spec: str, sample_rate: int):
    """工厂：配方里的 fx 串 → EchoPCM（没有 fx 或不是 aecho 就返回 None）。"""
    if not fx_spec:
        return None
    if "aecho" not in fx_spec:
        return None
    for token in fx_spec.split(","):
        token = token.strip()
        if token.startswith("aecho="):
            return EchoPCM.from_spec(token, sample_rate)
    return None
